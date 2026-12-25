import CityCore
import Foundation
import Testing
@testable import CityUI

// Tasks 4.4 and 4.5 of openspec/changes/safe-town-saves: names, sections and
// results in Your Towns, under Continue and on the backup card, and renaming.

/// Saves whose details the test sets. The most recently saved is first.
private final class NamedShelf: SaveStoreFacade, @unchecked Sendable {
    var ids: [UUID] = []
    var details: [UUID: TownDetails] = [:]
    /// Towns whose details need a read first.
    var uncached: Set<UUID> = []
    /// Towns with nothing stored: only a read tells what they are.
    var unstored: Set<UUID> = []
    private(set) var reads: [UUID] = []
    var readings: [UUID: TownReading] = [:]
    var backup: LoadedBackup?
    private(set) var renames: [String?] = []
    var renameFails = false
    /// Runs while a read is under way, after it has taken the town's details.
    var whileReading: ((UUID) -> Void)?

    /// Also called by a test while the list reads off the main actor.
    nonisolated func renameTown(gameID: UUID, to name: String?) throws {
        if renameFails { throw CocoaError(.fileWriteOutOfSpace) }
        renames.append(name)
        details[gameID]?.name = name
    }

    @discardableResult
    func add(_ town: TownDetails) -> UUID {
        let id = UUID()
        ids.append(id)
        details[id] = town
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
        return SaveSummary(gameID: id, writeDate: Date(timeIntervalSinceReferenceDate: Double(-age)), displayName: "date \(age)")
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }

    func loadReportingBackup(gameID _: UUID) throws -> LoadedTown {
        LoadedTown(world: World.newGame(), backup: backup)
    }

    func cachedDetails(gameID: UUID) -> TownDetails? {
        uncached.contains(gameID) ? nil : storedDetails(gameID: gameID)
    }

    func storedDetails(gameID: UUID) -> TownDetails? {
        unstored.contains(gameID) ? nil : details[gameID]
    }

    func readTown(gameID: UUID) -> TownReading {
        reads.append(gameID)
        let reading = readings[gameID] ?? details[gameID].map(TownReading.ready) ?? .unreadable(nil)
        whileReading?(gameID)
        return reading
    }

    func loadedDetails(gameID: UUID, world _: World) -> TownDetails? {
        details[gameID]
    }
}

private func town(
    name: String? = nil,
    defaultName: String = "Saltmere",
    origin: TownDetails.Origin = .freePlay,
    created: TimeInterval = 0,
    outcome: TownDetails.Outcome = .running,
    goals: (Int, Int) = (0, 0)
) -> TownDetails {
    TownDetails(
        name: name, defaultName: defaultName, origin: origin, created: Date(timeIntervalSinceReferenceDate: created),
        age: .medieval, year: 1206, residents: 96, outcome: outcome, goalsMet: goals.0, goalsTotal: goals.1
    )
}

@MainActor
private func list(_ shelf: NamedShelf) -> SavedTownsModel {
    SavedTownsModel(
        saves: (try? shelf.listSaves()) ?? [], saveStore: shelf, progress: testProgress(won: [])
    ) { _ in nil }
}

@MainActor
private func title(_ shelf: NamedShelf) -> TitleScreenViewModel {
    TitleScreenViewModel(saveStore: shelf, sessionFactory: { GameSession(world: $0) })
}

@MainActor
@Test("scenario: a scenario town shows its scenario")
func scenarioTownShowsItsScenario() throws {
    let shelf = NamedShelf()
    shelf.add(town())
    shelf.add(town(origin: .scenario(.guildTown)))
    let model = list(shelf)

    #expect(model.sections.map(\.id) == [.freePlay, .campaigns])
    let row = try #require(model.sections.last?.towns.first)
    #expect(model.title(of: row) == "The Guild Town")
    #expect(model.subtitle(of: row) == "Scenario")
    #expect(model.detailLine(of: row) == "1206 · 96 residents")
}

@MainActor
@Test("a chapter town names its campaign, chapter and goals while it runs")
func chapterTownShowsItsChapter() throws {
    let shelf = NamedShelf()
    let progress = testProgress(won: [])
    let campaign = try #require(progress.campaigns.first)
    let chapter = try #require(progress.chapter(campaign.chapters[1]))
    shelf.add(town(origin: .chapter(chapter.id), goals: (2, 4)))
    let model = list(shelf)
    let row = try #require(model.sections.first?.towns.first)

    #expect(model.title(of: row) == chapter.displayTitle)
    #expect(model.subtitle(of: row) == "\(campaign.displayTitle) · Chapter 2")
    #expect(model.detailLine(of: row) == "1206 · 96 residents · 2 of 4 goals")
}

@MainActor
@Test("scenario: a lost chapter is marked")
func lostChapterIsMarked() throws {
    let shelf = NamedShelf()
    shelf.add(town(origin: .chapter("c1"), outcome: .lost, goals: (2, 4)))
    let model = list(shelf)
    let row = try #require(model.sections.first?.towns.first)

    #expect(model.result(of: row) == .lost)
    #expect(row.canOpen)
    #expect(model.detailLine(of: row) == "1206 · 96 residents")
}

@MainActor
@Test("scenario: a town from before origins existed")
func townWithoutAnOriginIsFreePlay() throws {
    let shelf = NamedShelf()
    shelf.add(town())
    let model = list(shelf)
    let row = try #require(model.sections.first?.towns.first)

    #expect(model.sections.map(\.id) == [.freePlay])
    #expect(model.title(of: row) == "Saltmere")
    #expect(model.subtitle(of: row) == nil)
    #expect(model.result(of: row) == nil)
    #expect(model.detailLine(of: row) == "Medieval · 1206 · 96 residents")
}

@MainActor
@Test("replayed towns are numbered by age, not counting renamed ones")
func replayedTownsAreNumbered() {
    let shelf = NamedShelf()
    let third = shelf.add(town(origin: .scenario(.guildTown), created: 30))
    let renamed = shelf.add(town(name: "Home", origin: .scenario(.guildTown), created: 20))
    let first = shelf.add(town(origin: .scenario(.guildTown), created: 10))
    let model = list(shelf)
    let titles = Dictionary(uniqueKeysWithValues: model.towns.map { ($0.id, model.title(of: $0)) })

    #expect(titles[first] == "The Guild Town")
    #expect(titles[renamed] == "Home")
    #expect(titles[third] == "The Guild Town 2")
}

@MainActor
@Test("scenario: a newer save asks for an update")
func newerSaveIsClosedAndKeepsItsName() async throws {
    let shelf = NamedShelf()
    let id = shelf.add(town())
    shelf.uncached = [id]
    shelf.readings[id] = .needsUpdate(town(name: "Home"))
    let model = list(shelf)

    await model.loadDetails()
    let row = try #require(model.towns.first)

    #expect(!row.canOpen)
    #expect(model.title(of: row) == "Home")
    #expect(SavedTownsModel.warning(for: row) == "Update the game to open this town")
}

@MainActor
@Test("towns with details show at once, the others after they are read")
func cachedTownsShowAtOnce() async {
    let shelf = NamedShelf()
    shelf.add(town())
    let unread = shelf.add(town(defaultName: "Fennelby"))
    shelf.uncached = [unread]
    let model = list(shelf)
    #expect(model.towns.map(\.details?.defaultName) == ["Saltmere", nil])

    await model.loadDetails()

    #expect(model.towns.map(\.details?.defaultName) == ["Saltmere", "Fennelby"])
}

@MainActor
@Test("Continue numbers a town as the list does, beside one that needs an update")
func continueCountsATownThatNeedsAnUpdate() {
    let shelf = NamedShelf()
    shelf.add(town(origin: .scenario(.guildTown), created: 20))
    let older = shelf.add(town(origin: .scenario(.guildTown), created: 10))
    shelf.uncached = [older]

    #expect(title(shelf).continueTown == "The Guild Town 2 · 1206")
}

@MainActor
@Test("Continue names the town and its year")
func continueNamesTheTown() {
    let shelf = NamedShelf()
    shelf.add(town(origin: .scenario(.guildTown), created: 20))
    shelf.add(town(origin: .scenario(.guildTown), created: 10))

    #expect(title(shelf).continueTown == "The Guild Town 2 · 1206")
}

@MainActor
@Test("Continue and Your Towns give a town the same number")
func continueAndListNumberAlike() async throws {
    let shelf = NamedShelf()
    let newest = shelf.add(town(origin: .scenario(.guildTown), created: 30))
    let needsUpdate = shelf.add(town(origin: .scenario(.guildTown), created: 20))
    let unknown = shelf.add(town(origin: .scenario(.guildTown), created: 10))
    shelf.uncached = [needsUpdate]
    shelf.readings[needsUpdate] = .needsUpdate(shelf.details[needsUpdate])
    shelf.unstored = [unknown]
    let viewModel = title(shelf)
    #expect(viewModel.continueTown == "The Guild Town 2 · 1206")

    await viewModel.loadContinueTown()

    let model = list(shelf)
    await model.loadDetails()
    let row = try #require(model.towns.first { $0.id == newest })
    #expect(model.title(of: row) == "The Guild Town 3")
    #expect(viewModel.continueTown == "The Guild Town 3 · 1206")
}

@MainActor
@Test("a town that needs no number reads no other save for Continue")
func unnumberedContinueReadsNothingElse() async {
    let shelf = NamedShelf()
    shelf.add(town())
    shelf.unstored = [shelf.add(town(defaultName: "Fennelby"))]
    let viewModel = title(shelf)

    await viewModel.loadContinueTown()

    #expect(shelf.reads.isEmpty)
    #expect(viewModel.continueTown == "Saltmere · 1206")
}

@MainActor
@Test("Continue reads a town without details after the title is up")
func continueReadsAnUnknownTownLater() async {
    let shelf = NamedShelf()
    let id = shelf.add(town())
    shelf.uncached = [id]
    let viewModel = title(shelf)
    #expect(viewModel.continueTown == nil)

    await viewModel.loadContinueTown()

    #expect(viewModel.continueTown == "Saltmere · 1206")
}

@MainActor
@Test("Continue keeps a name given while the town itself is read")
func continueKeepsANameGivenDuringItsOwnRead() async {
    let shelf = NamedShelf()
    let id = shelf.add(town())
    shelf.uncached = [id]
    shelf.whileReading = { _ in try? shelf.renameTown(gameID: id, to: "Home") }
    let viewModel = title(shelf)

    await viewModel.loadContinueTown()

    #expect(viewModel.continueTown == "Home · 1206")
}

@MainActor
@Test("Continue keeps a name given while the other towns are read")
func continueKeepsANameGivenDuringTheOthersRead() async {
    let shelf = NamedShelf()
    let newest = shelf.add(town(origin: .scenario(.guildTown), created: 20))
    shelf.unstored = [shelf.add(town(origin: .scenario(.guildTown), created: 10))]
    shelf.whileReading = { _ in try? shelf.renameTown(gameID: newest, to: "Home") }
    let viewModel = title(shelf)

    await viewModel.loadContinueTown()

    #expect(viewModel.continueTown == "Home · 1206")
}

@MainActor
@Test("Continue takes what was read when the stored details are behind", arguments: [false, true])
func continueTakesWhatWasRead(numbered: Bool) async {
    let shelf = NamedShelf()
    let origin: TownDetails.Origin = numbered ? .scenario(.guildTown) : .freePlay
    let id = shelf.add(town(origin: origin, created: 20))
    let other = shelf.add(town(origin: origin, created: 10))
    (shelf.uncached, shelf.unstored) = ([id], [other])
    var newer = town(origin: origin, created: 20)
    newer.year = 1207
    shelf.readings[id] = .ready(newer)
    // Renamed during the last read: the other town's when a number is needed.
    shelf.whileReading = { if $0 == (numbered ? other : id) { try? shelf.renameTown(gameID: id, to: "Home") } }
    let viewModel = title(shelf)

    await viewModel.loadContinueTown()

    #expect(viewModel.continueTown == "Home · 1207")
}

@MainActor
@Test("the backup card names the town")
func backupCardNamesTheTown() throws {
    let shelf = NamedShelf()
    shelf.add(town(name: "Home"))
    shelf.backup = LoadedBackup(writtenAt: nil)
    let viewModel = title(shelf)

    viewModel.continueRequested()

    let card = try #require(viewModel.committedSession?.backupCard)
    #expect(card.description.contains("Home"))
}

@MainActor
@Test("the backup card names a town without details without reading its save again")
func backupCardReadsTheSaveOnce() throws {
    let shelf = NamedShelf()
    shelf.unstored = [shelf.add(town())]
    shelf.backup = LoadedBackup(writtenAt: nil)
    let viewModel = title(shelf)

    viewModel.continueRequested()

    let card = try #require(viewModel.committedSession?.backupCard)
    #expect(card.description.contains("Saltmere"))
    #expect(shelf.reads.isEmpty)
}

@MainActor
private func rename(_ model: SavedTownsModel, to draft: String, town index: Int = 0) {
    model.startRename(model.towns[index])
    model.draft = draft
    model.commitRename()
}

@MainActor
@Test("scenario: renaming leaves the save alone")
func renamedTownShowsItsNewName() {
    let shelf = NamedShelf()
    shelf.add(town())
    shelf.add(town(defaultName: "Fennelby"))
    let model = list(shelf)
    let order = model.towns.map(\.id)

    rename(model, to: "Home", town: 1)

    #expect(model.title(of: model.towns[1]) == "Home")
    #expect(model.towns.map(\.id) == order)
    #expect(shelf.renames == ["Home"])
}

@MainActor
@Test("scenario: a name is trimmed and limited")
func nameIsTrimmedAndLimited() {
    let shelf = NamedShelf()
    shelf.add(town())
    let model = list(shelf)

    rename(model, to: "  Oberschwarzbach-am-Stein und mehr ")

    #expect(shelf.renames == ["Oberschwarzbach-am-Stein"])
}

@MainActor
@Test("the field takes no more than a name can hold")
func draftIsLimited() {
    let shelf = NamedShelf()
    shelf.add(town())
    let model = list(shelf)
    model.startRename(model.towns[0])

    model.draft = String(repeating: "a", count: 30)

    #expect(model.draft.count == 24)
}

@MainActor
@Test("scenario: an empty name brings the original name back", arguments: ["", "   ", "Saltmere"])
func emptyNameBringsTheOriginalBack(draft: String) {
    let shelf = NamedShelf()
    shelf.add(town(name: "Home"))
    let model = list(shelf)
    model.startRename(model.towns[0])
    #expect(model.draft == "Home")
    #expect(model.originalName == "Saltmere")

    model.draft = draft
    model.commitRename()

    #expect(shelf.renames == [String?.none])
    #expect(model.title(of: model.towns[0]) == "Saltmere")
}

@MainActor
@Test("an untouched name is not made the player's own")
func untouchedNameIsNotStored() {
    let shelf = NamedShelf()
    shelf.add(town(origin: .scenario(.guildTown), created: 20))
    shelf.add(town(origin: .scenario(.guildTown), created: 10))
    let model = list(shelf)

    model.startRename(model.towns[0])
    #expect(model.draft == "The Guild Town 2")
    model.commitRename()

    #expect(shelf.renames.isEmpty)
}

@MainActor
@Test("scenario: a town that cannot be opened is renamed")
func closedTownIsRenamed() async {
    let shelf = NamedShelf()
    let id = shelf.add(town())
    shelf.uncached = [id]
    shelf.readings[id] = .unreadable(town())
    let model = list(shelf)
    await model.loadDetails()
    #expect(model.canRename(model.towns[0]))

    rename(model, to: "Home")

    #expect(model.title(of: model.towns[0]) == "Home")
    #expect(!model.towns[0].canOpen)
}

@MainActor
@Test("a town nothing is known of offers no rename")
func unknownTownOffersNoRename() async {
    let shelf = NamedShelf()
    let id = shelf.add(town())
    shelf.uncached = [id]
    shelf.readings[id] = .unreadable(nil)
    let model = list(shelf)
    #expect(!model.canRename(model.towns[0]))

    await model.loadDetails()

    #expect(!model.canRename(model.towns[0]))
}

@MainActor
@Test("a name that could not be written is not shown, and the player is told")
func failedRenameIsSaid() {
    let shelf = NamedShelf()
    shelf.add(town())
    shelf.renameFails = true
    let model = list(shelf)

    rename(model, to: "Home")

    #expect(model.title(of: model.towns[0]) == "Saltmere")
    #expect(model.renameFailed)
}

@MainActor
@Test("renaming the newest town renames it under Continue")
func continueFollowsARename() throws {
    let shelf = NamedShelf()
    shelf.add(town())
    let viewModel = title(shelf)
    viewModel.savedTownsRequested()
    let model = try #require(viewModel.savedTowns)

    rename(model, to: "Home")

    #expect(viewModel.continueTown == "Home · 1206")
}
