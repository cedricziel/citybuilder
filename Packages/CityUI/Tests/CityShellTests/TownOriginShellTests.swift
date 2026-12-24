import CityCore
import Foundation
import Testing
@testable import CityPersistence
@testable import CityShell
@testable import CityUI

// Tasks 4.3 and 4.4 of openspec/changes/safe-town-saves: what the shells' store
// keeps about a town, and what it hands the screens.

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

@MainActor
@Test("a town saved by a newer version asks for an update and keeps its name")
func newerSavesAskForAnUpdate() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-newer-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let titleStore = AutosaveHub(store: store, isEnabled: true).titleStore
    let gameID = titleStore.newTownID()
    titleStore.noteScenario(.guildTown, for: gameID)
    try store.save(World.newGame(), gameID: gameID)
    let saved = try #require(titleStore.cachedDetails(gameID: gameID))
    #expect(saved.origin == .scenario(.guildTown))
    #expect(titleStore.readTown(gameID: gameID) == .ready(saved))

    try Data("{\"version\": 9999}".utf8).write(to: store.url(for: gameID))

    #expect(titleStore.cachedDetails(gameID: gameID) == nil)
    #expect(titleStore.readTown(gameID: gameID) == .needsUpdate(saved))
}

@MainActor
@Test("renaming reaches the stored details and leaves the save alone")
func renamingGoesToTheStore() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-named-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let titleStore = AutosaveHub(store: store, isEnabled: true).titleStore
    let gameID = titleStore.newTownID()
    try store.save(World.newGame(), gameID: gameID)
    let save = try Data(contentsOf: store.url(for: gameID))

    try titleStore.renameTown(gameID: gameID, to: "Home")

    #expect(titleStore.cachedDetails(gameID: gameID)?.name == "Home")
    #expect(try Data(contentsOf: store.url(for: gameID)) == save)
}

@MainActor
@Test("opening a town from the title keeps what the session starts from")
func openingKeepsTheSessionStart() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-start-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let hub = AutosaveHub(store: store, terminationNotification: nil)
    let viewModel = TitleScreenViewModel(
        saveStore: hub.titleStore,
        sessionFactory: hub.sessionFactory { GameSession(world: $0) }
    )
    let gameID = store.newTownID()
    try store.save(World.newGame(), gameID: gameID)
    viewModel.refreshMostRecentSave()

    viewModel.continueRequested()

    store.finishUpkeep()
    #expect(store.earlierSaves(gameID: gameID).contains { $0.kind == .sessionStart })
}
