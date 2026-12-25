import CityCore
import CityPersistence
import CityUI
import Foundation
import Testing
@testable import CityShell

// Task 7.4 of openspec/changes/safe-town-saves: a rename writes no save, so it
// is reported like one, for Apple TV to sync it (design D11).

@MainActor
@Test("a rename is reported for syncing")
func aRenameIsReported() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-rename-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    var reported: [UUID] = []
    let hub = AutosaveHub(store: store, isEnabled: false, terminationNotification: nil, didSave: { reported.append($0) })
    let gameID = store.newTownID()
    try store.save(World.newGame(), gameID: gameID)

    #expect(throws: (any Error).self) { try hub.titleStore.renameTown(gameID: UUID(), to: "Nowhere") }
    try hub.titleStore.renameTown(gameID: gameID, to: "Saltmere")

    #expect(reported == [gameID])
}
