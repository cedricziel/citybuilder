import CityCore
import CityPersistence
import CityUI
import Foundation
import Testing
@testable import CityShell

// Task 7.2 of openspec/changes/safe-town-saves: sync moves the town in play,
// also on Apple TV, where autosave is off (design D10).

@MainActor
@Test("sync moves only the town being played", arguments: [false, true])
func syncMovesTheTownBeingPlayed(autosaves: Bool) throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-move-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let hub = AutosaveHub(store: store, isEnabled: autosaves, terminationNotification: nil)
    let title = TitleScreenViewModel(
        saveStore: hub.titleStore, sessionFactory: hub.sessionFactory { GameSession(world: $0) }
    )
    let gameID = store.newTownID()
    try store.save(World.newGame(), gameID: gameID)
    #expect(hub.moveTownInPlay(from: gameID, seen: { _ in }) == nil)

    title.titleAppeared()
    title.continueRequested()
    let session = try #require(title.committedSession)
    #expect(hub.moveTownInPlay(from: UUID(), seen: { _ in }) == nil)
    let moved = hub.moveTownInPlay(from: gameID, seen: { _ in })
    let copy = try #require(moved)

    #expect(copy != gameID)
    #expect(session.gameID == copy)
    #expect(store.exists(gameID: copy))

    title.returnToTitle()
    #expect(hub.moveTownInPlay(from: copy, seen: { _ in }) == nil)
}
