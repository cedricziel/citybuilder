import CityCore
import Foundation
import Testing
@testable import CityUI

// Scenarios from openspec/changes/safe-town-saves (release slice, A1 to A4
// and A6): every game has its own save, and Your Towns lists them.

/// Saves in memory. `save` is what the shells' Save Game does.
final class TownShelf: SaveStoreFacade, @unchecked Sendable {
    var worlds: [UUID: World] = [:]
    /// Game IDs, the most recently saved first.
    private(set) var order: [UUID] = []

    @MainActor
    func save(_ session: GameSession) {
        save(session.world, gameID: session.gameID)
    }

    func save(_ world: World, gameID: UUID) {
        worlds[gameID] = world
        order.removeAll { $0 == gameID }
        order.insert(gameID, at: 0)
    }

    /// A file the store lists and can't load, older than every save so far.
    func addUnreadable(_ gameID: UUID) {
        order.append(gameID)
    }

    func mostRecentSave() throws -> SaveSummary? {
        order.first.map(summary)
    }

    /// Oldest first, so the list has to sort.
    func listSaves() throws -> [SaveSummary] {
        order.reversed().map(summary)
    }

    func summary(_ gameID: UUID) -> SaveSummary {
        let age = order.firstIndex(of: gameID) ?? order.count
        return SaveSummary(
            gameID: gameID,
            writeDate: Date(timeIntervalSinceReferenceDate: Double(-age)),
            displayName: "town \(age)"
        )
    }

    func load(gameID: UUID) throws -> World {
        guard let world = worlds[gameID] else { throw NSError(domain: "shelf", code: 1) }
        return world
    }
}

@MainActor
private func title(_ shelf: TownShelf, progress: CampaignProgressModel = CampaignProgressModel()) -> TitleScreenViewModel {
    TitleScreenViewModel(saveStore: shelf, sessionFactory: { GameSession(world: $0) }, campaignProgress: progress)
}

@MainActor
@Test("a new game never saves over an existing town")
func aNewGameNeverSavesOverATown() throws {
    let shelf = TownShelf()
    let viewModel = title(shelf)
    let townA = World.newGame(layout: .singleIsland, seed: 1)
    viewModel.commit(world: townA, isNewGame: true)
    try shelf.save(#require(viewModel.committedSession))
    let idA = try #require(viewModel.committedSession?.gameID)
    viewModel.returnToTitle()

    viewModel.commit(world: World.newGame(layout: .singleIsland, seed: 2), isNewGame: true)
    let townB = try #require(viewModel.committedSession)
    shelf.save(townB)
    townB.step()
    shelf.save(townB)

    #expect(shelf.order == [townB.gameID, idA])
    #expect(try shelf.load(gameID: idA) == townA)
}

@MainActor
@Test("Continue and Your Towns save back to the town they opened")
func continueAndYourTownsSaveBackToTheTownTheyOpened() throws {
    let shelf = TownShelf()
    let older = UUID(), newer = UUID()
    shelf.save(World.newGame(), gameID: older)
    shelf.save(World.newGame(), gameID: newer)
    let viewModel = title(shelf)

    viewModel.continueRequested()
    #expect(viewModel.committedSession?.gameID == newer)
    viewModel.returnToTitle()

    viewModel.savedTownsRequested()
    let list = try #require(viewModel.savedTowns)
    list.open(list.towns[1])
    #expect(viewModel.committedSession?.gameID == older)
    #expect(viewModel.savedTowns == nil)
}

@MainActor
@Test("Your Towns lists every save, newest first")
func yourTownsListsEverySaveNewestFirst() async throws {
    let shelf = TownShelf()
    let ids = [UUID(), UUID(), UUID()]
    for (seed, id) in ids.enumerated() {
        shelf.save(World.newGame(layout: .singleIsland, seed: UInt64(seed)), gameID: id)
    }
    let viewModel = title(shelf)
    viewModel.savedTownsRequested()
    let list = try #require(viewModel.savedTowns)

    #expect(list.towns.map(\.id) == ids.reversed())
    #expect(list.towns.allSatisfy { $0.state == .loading })
    await list.loadDetails()
    #expect(list.towns.allSatisfy { if case .ready = $0.state { true } else { false } })
}

@MainActor
@Test("a save that can't be loaded stays listed and disabled")
func aSaveThatCantBeLoadedStaysListedAndDisabled() async throws {
    let shelf = TownShelf()
    let good = UUID(), broken = UUID()
    shelf.save(World.newGame(), gameID: good)
    shelf.addUnreadable(broken)
    let viewModel = title(shelf)
    viewModel.savedTownsRequested()
    let list = try #require(viewModel.savedTowns)

    // A tap before the row has loaded reports on the sheet, not on the title.
    list.open(list.towns[1])
    #expect(list.openFailure?.gameID == broken)
    #expect(viewModel.loadFailure == nil)
    #expect(viewModel.committedSession == nil)

    await list.loadDetails()
    #expect(list.towns.map(\.id) == [good, broken])
    #expect(list.towns.map(\.canOpen) == [true, false])
}

@MainActor
@Test("closing Your Towns stops loading")
func closingYourTownsStopsLoading() async throws {
    let shelf = TownShelf()
    shelf.save(World.newGame(), gameID: UUID())
    shelf.save(World.newGame(), gameID: UUID())
    let viewModel = title(shelf)
    viewModel.savedTownsRequested()
    let list = try #require(viewModel.savedTowns)

    let loading = Task { await list.loadDetails() }
    loading.cancel()
    await loading.value

    #expect(list.towns.allSatisfy { $0.state == .loading })
}

@MainActor
@Test("Your Towns shows only with two or more saves")
func yourTownsShowsOnlyWithTwoOrMoreSaves() {
    let shelf = TownShelf()
    let viewModel = title(shelf)
    #expect(!viewModel.offersSavedTowns)

    viewModel.commit(world: World.newGame(), isNewGame: true)
    viewModel.committedSession.map(shelf.save)
    viewModel.returnToTitle()
    #expect(!viewModel.offersSavedTowns)

    viewModel.commit(world: World.newGame(), isNewGame: true)
    viewModel.committedSession.map(shelf.save)
    viewModel.returnToTitle()
    #expect(viewModel.offersSavedTowns)
}

@MainActor
@Test("a town is named by its age and year, a chapter town by its chapter")
func aTownIsNamedByItsAgeOrChapter() throws {
    let list = SavedTownsModel(saves: [], saveStore: TownShelf(), progress: testProgress(won: ["c1"])) { _ in nil }
    let town = TownDetails(age: .medieval, year: 1206, residents: 184, chapterID: nil)
    #expect(list.heading(of: town) == "Medieval · 1206")
    #expect(list.summaryLine(of: town) == "184 residents")

    let chapter = try #require(list.progress.chapter("c2"))
    let played = TownDetails(age: .medieval, year: 1208, residents: 96, chapterID: chapter.id)
    #expect(list.heading(of: played) == chapter.displayTitle)
    #expect(list.summaryLine(of: played) == "1208 · 96 residents")
}

@Test("a town says when it was last played")
func aTownSaysWhenItWasLastPlayed() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
    let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 12)))
    func played(_ secondsAgo: TimeInterval, _ language: Language) -> String {
        SavedTownsModel.playedText(now.addingTimeInterval(-secondsAgo), now: now, in: language, calendar: calendar)
    }

    #expect(played(2 * 3600, .en) == "Played 2 hours ago")
    #expect(played(86400, .en) == "Played yesterday")
    #expect(played(30 * 86400, .en) == "Played November 24")
    #expect(played(400 * 86400, .en) == "Played November 19, 2025")
    #expect(played(2 * 3600, .de) == "Gespielt: vor 2 Stunden")
}

@MainActor
@Test("Retry and Next chapter start new towns")
func retryAndNextChapterStartNewTowns() throws {
    let viewModel = title(TownShelf(), progress: testProgress(won: ["c1"]))
    let chapter = try #require(viewModel.campaignProgress.chapter("c2"))
    viewModel.startChapter(chapter, world: World.newGame(chapter: chapter, difficulty: .normal, culture: .mediterranean))
    var seen = try [#require(viewModel.committedSession?.gameID)]

    viewModel.committedSession?.perform(.retry)
    try seen.append(#require(viewModel.committedSession?.gameID))
    let next = try #require(viewModel.campaignProgress.chapter("c3"))
    viewModel.committedSession?.perform(.start(next))
    try seen.append(#require(viewModel.committedSession?.gameID))

    #expect(Set(seen).count == 3)
}

@Test("each age of the base game keeps its drawn picture")
func baseAgesKeepTheirPicture() {
    let ages: [Age] = [.antiquity, .medieval, .renaissance, .industrial, .modern]
    #expect(ages.map(SavedTownsModel.picture(for:)) == [.vineyard, .house, .guildHall, .smelter, .monument])
}

@MainActor
@Test("an unreadable newest save points Continue to Your Towns")
func unreadableNewestSavePointsToSavedTowns() {
    let shelf = TownShelf()
    shelf.save(World.newGame(), gameID: UUID())
    let newest = UUID()
    shelf.save(World.newGame(), gameID: newest)
    shelf.worlds[newest] = nil
    let viewModel = title(shelf)

    viewModel.continueRequested()

    #expect(viewModel.loadFailure != nil && viewModel.offersSavedTowns)
    #expect(viewModel.loadFailureMessage == GameText.string("title.loadFailedOtherTowns"))
}

@MainActor
@Test("with no other town, a failed Continue points to a new game")
func unreadableOnlySaveDoesNotPointToSavedTowns() {
    let shelf = TownShelf()
    let only = UUID()
    shelf.save(World.newGame(), gameID: only)
    shelf.worlds[only] = nil
    let viewModel = title(shelf)

    viewModel.continueRequested()

    #expect(viewModel.loadFailure != nil && !viewModel.offersSavedTowns)
    #expect(viewModel.loadFailureMessage == GameText.string("title.loadFailed"))
}
