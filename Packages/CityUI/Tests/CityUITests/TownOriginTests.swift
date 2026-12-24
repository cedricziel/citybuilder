import CityCore
import Foundation
import Testing
@testable import CityUI

// Tasks 4.2 and 4.3 of openspec/changes/safe-town-saves: a new town takes its
// ID from the store, which keeps its name, and a scenario is noted with it.

private final class OriginShelf: SaveStoreFacade, @unchecked Sendable {
    let nextID = UUID()
    private(set) var noted: [UUID: Scenario] = [:]

    func newTownID() -> UUID {
        nextID
    }

    func noteScenario(_ scenario: Scenario, for gameID: UUID) {
        noted[gameID] = scenario
    }

    func mostRecentSave() throws -> SaveSummary? {
        nil
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }
}

@MainActor
private func title(_ saves: some SaveStoreFacade) -> TitleScreenViewModel {
    TitleScreenViewModel(saveStore: saves, sessionFactory: { GameSession(world: $0) })
}

@MainActor
@Test("a new town takes its ID from the store, and an opened one keeps its own")
func newTownsTakeTheStoresID() {
    let shelf = OriginShelf()
    let viewModel = title(shelf)

    viewModel.commit(world: World.newGame(), isNewGame: true)
    #expect(viewModel.committedSession?.gameID == shelf.nextID)
    #expect(shelf.noted.isEmpty)

    let opened = UUID()
    viewModel.commit(world: World.newGame(), gameID: opened)
    #expect(viewModel.committedSession?.gameID == opened)
}

@Test("the dialog reports a scenario only in scenario mode")
@MainActor
func dialogReportsItsScenario() {
    let dialog = NewGameDialogViewModel()
    dialog.scenario = .guildTown
    #expect(dialog.startedScenario == nil)

    dialog.mode = .scenario
    #expect(dialog.startedScenario == .guildTown)
}
