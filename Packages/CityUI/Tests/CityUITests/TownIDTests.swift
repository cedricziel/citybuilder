import CityCore
import Foundation
import Testing
@testable import CityUI

// Scenarios from openspec/changes/safe-town-saves (release slice, A1 to A4):
// every game has its own save.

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

    func mostRecentSave() throws -> SaveSummary? {
        order.first.map(summary)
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
@Test("Continue saves back to the town it opened")
func continueSavesBackToTheTownItOpened() {
    let shelf = TownShelf()
    let gameID = UUID()
    shelf.save(World.newGame(), gameID: gameID)
    let viewModel = title(shelf)

    viewModel.continueRequested()

    #expect(viewModel.committedSession?.gameID == gameID)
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
