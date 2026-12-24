import CityCore
import CityPersistence
import Foundation
import Testing
@testable import CityShell
@testable import CityUI

// Task 4.3 of openspec/changes/safe-town-saves: the shells' store keeps a new
// town's scenario with its first save.

@MainActor
@Test("a scenario town records its scenario with its first save")
func scenarioTownsRecordTheirScenario() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-origin-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let hub = AutosaveHub(store: store, isEnabled: true)
    let viewModel = TitleScreenViewModel(
        saveStore: hub.titleStore,
        sessionFactory: hub.sessionFactory { GameSession(world: $0) }
    )

    viewModel.commit(world: World.newGame(), isNewGame: true, scenario: .guildTown)
    let session = try #require(viewModel.committedSession)
    try hub.save(session)

    #expect(store.storedInfo(gameID: session.gameID)?.origin == .scenario("guild-town"))
}
