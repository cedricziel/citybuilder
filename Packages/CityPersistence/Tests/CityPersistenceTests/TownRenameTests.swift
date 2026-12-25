import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence

// Task 4.5 of openspec/changes/safe-town-saves: renaming writes the details alone.

private func tempStore() -> SaveStore {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-rename-\(UUID().uuidString)")
    return SaveStore(baseDirectory: folder)
}

private func savedTown(in store: SaveStore) throws -> UUID {
    let gameID = store.newTownID()
    try store.save(World.newGame(), gameID: gameID)
    return gameID
}

private func saveBytes(of gameID: UUID, in store: SaveStore) throws -> Data {
    try Data(contentsOf: store.url(for: gameID))
}

@Test("scenario: renaming leaves the save alone")
func renamingLeavesTheSaveAlone() throws {
    let store = tempStore()
    let older = try savedTown(in: store)
    let newest = try savedTown(in: store)
    let bytes = try saveBytes(of: older, in: store)

    try store.rename(gameID: older, to: "Home")

    #expect(try store.currentInfo(gameID: older)?.name == "Home")
    #expect(try saveBytes(of: older, in: store) == bytes)
    #expect(try store.mostRecentSave()?.gameID == newest)
}

@Test("taking the name away leaves the original one")
func clearingTheName() throws {
    let store = tempStore()
    let gameID = try savedTown(in: store)
    let original = try #require(store.storedInfo(gameID: gameID))
    try store.rename(gameID: gameID, to: "Home")

    try store.rename(gameID: gameID, to: nil)

    var cleared = try #require(store.currentInfo(gameID: gameID))
    // Taking a name away is a rename, which has to reach other devices.
    #expect(cleared.renamedAt != nil)
    cleared.renamedAt = nil
    #expect(cleared == original)
}

@Test("scenario: a town that cannot be opened is renamed", arguments: ["not a save", #"{"version": 9999}"#])
func closedTownsCanBeRenamed(save: String) throws {
    let store = tempStore()
    let gameID = try savedTown(in: store)
    let bytes = Data(save.utf8)
    try bytes.write(to: store.url(for: gameID))

    try store.rename(gameID: gameID, to: "Home")

    #expect(store.storedInfo(gameID: gameID)?.name == "Home")
    #expect(try saveBytes(of: gameID, in: store) == bytes)
}

@Test("renaming keeps what a newer version stored about the town")
func renamingKeepsUnknownFields() throws {
    let store = tempStore()
    let gameID = try savedTown(in: store)
    let url = store.infoURL(for: gameID)
    var fields = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    fields["motto"] = "Onward"
    try JSONSerialization.data(withJSONObject: fields).write(to: url)

    try store.rename(gameID: gameID, to: "Home")

    let after = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    #expect(after["motto"] as? String == "Onward")
    #expect(after["name"] as? String == "Home")
}

@Test("a town without stored details is not renamed")
func renameNeedsDetails() throws {
    let store = tempStore()
    let gameID = try savedTown(in: store)
    try FileManager.default.removeItem(at: store.infoURL(for: gameID))

    #expect(throws: (any Error).self) { try store.rename(gameID: gameID, to: "Home") }
    #expect(store.storedInfo(gameID: gameID) == nil)
}

@Test("a later save keeps the new name")
func savingKeepsTheName() throws {
    let store = tempStore()
    let gameID = try savedTown(in: store)
    try store.rename(gameID: gameID, to: "Home")

    try store.save(World.newGame(), gameID: gameID)

    #expect(store.storedInfo(gameID: gameID)?.name == "Home")
}
