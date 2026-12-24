import CityCore
import Foundation
import Testing
@testable import CityUI

// Tasks 6.4 and 6.5 of openspec/changes/safe-town-saves: a town's earlier
// saves in Your Towns.

private let noon = Date(timeIntervalSince1970: 1_700_000_000)

private func save(_ kind: TownSave.Kind, minutesAgo: Int, residents: Int = 90) -> TownSave {
    TownSave(
        kind: kind, writtenAt: noon.addingTimeInterval(TimeInterval(-60 * minutesAgo)),
        date: GameDate(year: 1206, season: .autumn), residents: residents,
        file: URL(fileURLWithPath: "/towns/\(kind)-\(minutesAgo)")
    )
}

private struct Opened {
    let file: URL
    let of: UUID
    let name: String
}

private final class Archive: SaveStoreFacade, @unchecked Sendable {
    var ids: [UUID] = []
    var details: [UUID: TownDetails] = [:]
    var histories: [UUID: TownHistory] = [:]
    var damaged: Set<UUID> = []
    var openingFails = false
    private(set) var opened: [Opened] = []

    /// Newest first: each town added is older than the ones before it.
    @discardableResult
    func add(_ name: String = "Saltmere", history: TownHistory = TownHistory(), isDamaged: Bool = false) -> UUID {
        let id = UUID()
        ids.append(id)
        details[id] = TownDetails(defaultName: name, age: .medieval, year: 1206, residents: 96)
        histories[id] = history
        if isDamaged { damaged.insert(id) }
        return id
    }

    func mostRecentSave() throws -> SaveSummary? {
        ids.first.map(summary)
    }

    func listSaves() throws -> [SaveSummary] {
        ids.map(summary)
    }

    private func summary(_ id: UUID) -> SaveSummary {
        let age = ids.firstIndex(of: id) ?? 0
        return SaveSummary(gameID: id, writeDate: noon.addingTimeInterval(Double(-age)), displayName: "date \(age)")
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }

    func cachedDetails(gameID: UUID) -> TownDetails? {
        damaged.contains(gameID) ? nil : details[gameID]
    }

    func storedDetails(gameID: UUID) -> TownDetails? {
        details[gameID]
    }

    func readTown(gameID: UUID) -> TownReading {
        damaged.contains(gameID) ? .unreadable(details[gameID]) : details[gameID].map(TownReading.ready) ?? .unreadable(nil)
    }

    func townHistory(gameID: UUID) -> TownHistory {
        histories[gameID] ?? TownHistory()
    }

    func openEarlierSave(_ save: TownSave, of gameID: UUID, named name: String) throws -> UUID {
        if openingFails { throw CocoaError(.fileWriteOutOfSpace) }
        opened.append(Opened(file: save.file, of: gameID, name: name))
        let id = UUID()
        ids.insert(id, at: 0)
        details[id] = TownDetails(name: name, age: .medieval, year: 1206, residents: save.residents)
        return id
    }
}

@MainActor
private func sheet(_ archive: Archive) throws -> (title: TitleScreenViewModel, list: SavedTownsModel) {
    let title = TitleScreenViewModel(saveStore: archive, sessionFactory: { GameSession(world: $0) })
    title.savedTownsRequested()
    return try (title, #require(title.savedTowns))
}

@MainActor
private func town(_ list: SavedTownsModel, _ id: UUID) throws -> SavedTownsModel.Town {
    try #require(list.towns.first { $0.id == id })
}

@MainActor
private func page(_ list: SavedTownsModel, _ id: UUID) async throws -> SavedTownsModel.EarlierPage {
    try list.showEarlier(town(list, id))
    await list.loadEarlier()
    return try #require(list.earlierPage)
}

private let history = TownHistory(
    now: save(.now, minutesAgo: 0),
    earlier: [
        save(.checkpoint, minutesAgo: 0),
        save(.previous, minutesAgo: 2, residents: 88),
        save(.checkpoint, minutesAgo: 20, residents: 70),
        save(.sessionStart, minutesAgo: 20, residents: 70),
        save(.sessionStart, minutesAgo: 900, residents: 40)
    ]
)

@MainActor
@Test("scenario: each save is listed once")
func eachSaveIsListedOnce() async throws {
    let archive = Archive()
    let id = archive.add(history: history)
    let (_, list) = try sheet(archive)

    let shown = try await page(list, id)

    #expect(shown.townName == "Saltmere")
    #expect(shown.history?.now?.residents == 90)
    #expect(shown.rows.map(\.kind) == [.previous, .checkpoint, .sessionStart])
    #expect(shown.rows.map(\.residents) == [88, 70, 40])
    #expect(!shown.isDamaged)
}

@MainActor
@Test("opening an earlier save adds a new town and leaves the current one")
func openingAddsATown() async throws {
    let archive = Archive()
    let id = archive.add(history: history)
    let (title, list) = try sheet(archive)
    let row = try await page(list, id).rows[1]

    list.choose(row)
    #expect(list.isConfirmingEarlier)
    #expect(list.copyName == "Saltmere (earlier)")
    #expect(archive.opened.isEmpty)
    await list.openChosen()

    #expect(archive.opened.map(\.file) == [row.file])
    #expect(archive.opened.map(\.of) == [id])
    #expect(archive.opened.map(\.name) == ["Saltmere (earlier)"])
    #expect(list.towns.map { list.title(of: $0) } == ["Saltmere (earlier)", "Saltmere"])
    #expect(list.earlierPage == nil)
    #expect(list.focusedTown == list.towns.first?.id)
    #expect(title.continueTown?.hasPrefix("Saltmere (earlier)") == true)
}

@MainActor
@Test("a save that can't be opened adds nothing and says so")
func failedOpeningSaysSo() async throws {
    let archive = Archive()
    let id = archive.add(history: history)
    archive.openingFails = true
    let (_, list) = try sheet(archive)
    let row = try await page(list, id).rows[0]

    list.choose(row)
    await list.openChosen()

    #expect(list.earlierFailed)
    #expect(list.towns.count == 1)
    #expect(list.earlierPage != nil)
}

@MainActor
@Test("scenario: a damaged town offers its earlier saves")
func damagedTownOffersItsSaves() async throws {
    let archive = Archive()
    let offered = archive.add(history: TownHistory(earlier: [save(.checkpoint, minutesAgo: 9)]), isDamaged: true)
    let nothing = archive.add("Greenhold", isDamaged: true)
    let healthy = archive.add("Fennelby")
    let (_, list) = try sheet(archive)
    await list.loadDetails()

    #expect(try list.offersEarlierLink(town(list, offered)))
    #expect(try list.canShowEarlier(town(list, offered)))
    #expect(try await page(list, offered).isDamaged)
    #expect(try !list.offersEarlierLink(town(list, healthy)))
    #expect(try list.canShowEarlier(town(list, healthy)))
    // Nothing would open: no offer at all.
    #expect(try !list.offersEarlierLink(town(list, nothing)))
    #expect(try !list.canShowEarlier(town(list, nothing)))
}

@MainActor
@Test("scenario: a second copy is numbered")
func secondCopyIsNumbered() {
    #expect(TownName.copy(of: "Greenhold", taken: ["Greenhold"], in: .en) == "Greenhold (earlier)")
    #expect(TownName.copy(of: "Greenhold", taken: ["Greenhold (earlier)"], in: .en) == "Greenhold (earlier 2)")
    // A copy of a copy doesn't say it twice.
    #expect(
        TownName.copy(of: "Greenhold (earlier)", taken: ["Greenhold (earlier)"], in: .en) == "Greenhold (earlier 2)"
    )
    #expect(TownName.copy(of: "Greenhold (früher 2)", taken: [], in: .de) == "Greenhold (früher)")
}

@MainActor
@Test("scenario: a long name keeps the suffix")
func longNameKeepsTheSuffix() {
    let long = "Oberschwarzbach-am-Stein"
    #expect(TownName.copy(of: long, taken: [], in: .de) == "Oberschwarzbach (früher)")
    #expect(TownName.copy(of: long, taken: [], in: .en) == "Oberschwarzbac (earlier)")
    // The space before the cut goes too.
    #expect(TownName.copy(of: "Saltmere Cove Landing", taken: [], in: .en) == "Saltmere Cove (earlier)")
    // Whole characters: a flag is one.
    #expect(TownName.copy(of: String(repeating: "🇨🇭", count: 24), taken: [], in: .en).count == 24)
}

@Test("a save's time names the day when it isn't today")
func saveTimesNameTheDay() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    func time(_ date: Date, _ language: Language = .en) -> String {
        // `noon` is 22:13 on 14 November 2023 in this calendar.
        SavedTownsModel.rowTime(date, now: noon, in: language, calendar: calendar)
            .replacingOccurrences(of: "\u{202F}", with: " ")
    }

    #expect(time(noon.addingTimeInterval(-3600)) == "9:13 PM")
    #expect(time(noon.addingTimeInterval(-86400)) == "Yesterday, 10:13 PM")
    #expect(time(noon.addingTimeInterval(-86400 * 3)).contains("November 11"))
    #expect(time(noon.addingTimeInterval(-86400), .de) == "Gestern, 22:13")
    #expect(time(noon.addingTimeInterval(-86400 * 400)).contains("2022"))
}
