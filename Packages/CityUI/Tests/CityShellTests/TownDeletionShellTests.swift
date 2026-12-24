import CityCore
import CityPersistence
import Foundation
import Testing
@testable import CityShell
@testable import CityUI

// Task 5.1 of openspec/changes/safe-town-saves: deleting through the shells'
// store, with the game the hub may still hold.

@MainActor
private struct App {
    let store: SaveStore
    let hub: AutosaveHub
    let title: TitleScreenViewModel

    init() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-gone-\(UUID().uuidString)")
        let store = SaveStore(baseDirectory: folder)
        let hub = AutosaveHub(store: store, terminationNotification: nil)
        self.store = store
        self.hub = hub
        title = TitleScreenViewModel(
            saveStore: hub.titleStore,
            sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
    }

    /// A town that is being played and has been saved once.
    func playedTown() throws -> GameSession {
        title.commit(world: World.newGame(), isNewGame: true)
        let session = try #require(title.committedSession)
        session.step()
        try hub.save(session)
        return session
    }
}

@MainActor
@Test("a game still held from before cannot bring its deleted town back")
func heldGameDoesNotRestoreADeletedTown() throws {
    let app = App()
    let session = try app.playedTown()

    try app.hub.titleStore.deleteTown(gameID: session.gameID)
    // Every way the hub can still write it, each with a ticket of its own.
    session.step()
    app.hub.appLeftForeground()
    try app.hub.save(session)
    app.hub.endGame()

    #expect(!app.store.exists(gameID: session.gameID))
    #expect(try app.store.listSaves().isEmpty)
}

@MainActor
@Test("a town saved by a newer version can be deleted")
func newerTownCanBeDeleted() throws {
    let app = App()
    let session = try app.playedTown()
    app.hub.endGame()
    try Data("{\"version\": 9999}".utf8).write(to: app.store.url(for: session.gameID))

    try app.hub.titleStore.deleteTown(gameID: session.gameID)

    #expect(try app.store.listSaves().isEmpty)
}
