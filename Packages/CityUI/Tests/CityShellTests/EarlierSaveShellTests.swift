import CityCore
import CityPersistence
import Foundation
import Testing
@testable import CityShell
@testable import CityUI

// Task 6.5 of openspec/changes/safe-town-saves: the list's way to the store.

@MainActor
@Test("a town's history reaches the list, and an earlier save opens as a town of its own")
func historyAndOpeningThroughTheShell() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-past-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let titleStore = AutosaveHub(store: store, terminationNotification: nil).titleStore
    var world = World.newGame()
    let gameID = store.newTownID()
    try store.save(world, gameID: gameID, at: Date(timeIntervalSince1970: 1_700_000_000))
    _ = world.tick()
    try store.save(world, gameID: gameID, at: Date(timeIntervalSince1970: 1_700_000_060))

    let history = titleStore.townHistory(gameID: gameID)
    #expect(history.now?.kind == .now)
    #expect(history.now?.date == world.date)
    let previous = try #require(history.earlier.first { $0.kind == .previous })
    let current = try Data(contentsOf: store.url(for: gameID))

    let copy = try titleStore.openEarlierSave(previous, of: gameID, named: "Saltmere (earlier)")

    #expect(try Data(contentsOf: store.url(for: gameID)) == current)
    #expect(try store.load(gameID: copy).tickCount == 0)
    #expect(titleStore.cachedDetails(gameID: copy)?.name == "Saltmere (earlier)")
}
