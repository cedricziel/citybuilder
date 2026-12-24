import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Builds up to 0.2.13 removed a save before renaming `<id>.json.tmp` over it,
// so a process killed in between left only the temporary file.

private func tempStore() -> SaveStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("citybuilder-interrupted-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return SaveStore(baseDirectory: url)
}

private func town(seed: UInt64) -> World {
    World.fixtureWithTerrain(width: 2, height: 2, fill: .grass, seed: seed)
}

/// Saves `world` and leaves it as the interrupted writer did.
@discardableResult
private func interruptSave(_ world: World, gameID: UUID, in store: SaveStore) throws -> URL {
    let save = store.url(for: gameID)
    let temporary = save.appendingPathExtension("tmp")
    try store.save(world, gameID: gameID)
    try FileManager.default.moveItem(at: save, to: temporary)
    return temporary
}

private func fileNames(in store: SaveStore) throws -> Set<String> {
    // `info` holds the towns' details and `earlier` their past, not saves.
    try Set(FileManager.default.contentsOfDirectory(atPath: store.baseDirectory.path)).subtracting(["info", "earlier"])
}

@Test("a save left only as its temporary file is restored with its date")
func orphanedTemporaryFileIsRestored() throws {
    let store = tempStore()
    let id = UUID()
    let temporary = try interruptSave(town(seed: 1), gameID: id, in: store)
    let date = Date(timeIntervalSinceReferenceDate: 1000)
    try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: temporary.path)
    let bytes = try Data(contentsOf: temporary)

    store.recoverInterruptedSaves()

    #expect(try store.listSaves().map(\.gameID) == [id])
    #expect(try Data(contentsOf: store.url(for: id)) == bytes)
    #expect(store.writeDate(gameID: id) == date)
    #expect(try fileNames(in: store) == ["\(id.uuidString).json"])
}

@Test("a temporary file never replaces an existing save", arguments: ["not json", nil])
func temporaryFileDoesNotReplaceASave(damaged: String?) throws {
    let store = tempStore()
    let id = UUID()
    let temporary = try interruptSave(town(seed: 1), gameID: id, in: store)
    if let damaged {
        try Data(damaged.utf8).write(to: store.url(for: id))
    } else {
        try store.save(town(seed: 2), gameID: id)
    }
    let bytes = try Data(contentsOf: store.url(for: id))

    store.recoverInterruptedSaves()

    #expect(try Data(contentsOf: store.url(for: id)) == bytes)
    #expect(FileManager.default.fileExists(atPath: temporary.path))
}

@Test("a temporary file that doesn't decode is left alone")
func undecodableTemporaryFileStays() throws {
    let store = tempStore()
    let id = UUID()
    let temporary = store.url(for: id).appendingPathExtension("tmp")
    try Data(#"{"version":12,"world":"#.utf8).write(to: temporary)

    store.recoverInterruptedSaves()

    #expect(try fileNames(in: store) == ["\(id.uuidString).json.tmp"])
}

@Test("a legacy save left as its temporary file is restored, then adopted")
func interruptedLegacySaveIsRestoredAndAdopted() throws {
    let store = tempStore()
    let world = town(seed: 1)
    try interruptSave(world, gameID: SaveStore.legacyGameID, in: store)

    store.recoverInterruptedSaves()
    let id = try #require(store.adoptLegacySave())

    #expect(try store.load(gameID: id) == world)
    #expect(try fileNames(in: store) == ["\(id.uuidString).json"])
}
