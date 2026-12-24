import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Scenarios from openspec/changes/safe-town-saves (release slice, A5): the
// one legacy save slot becomes a town with its own ID.

private func tempStore() -> SaveStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("citybuilder-legacy-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return SaveStore(baseDirectory: url)
}

private func town(seed: UInt64) -> World {
    World.fixtureWithTerrain(width: 2, height: 2, fill: .grass, seed: seed)
}

private func fileNames(in store: SaveStore) throws -> Set<String> {
    // `info` holds the towns' details and `earlier` their past, not towns.
    try Set(FileManager.default.contentsOfDirectory(atPath: store.baseDirectory.path)).subtracting(["info", "earlier"])
}

private let oldDate = Date(timeIntervalSinceReferenceDate: 1000)

private func backdate(_ url: URL) throws {
    try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: url.path)
}

@Test("scenario: the old save is moved unchanged")
func legacySaveMovesUnchanged() throws {
    let store = tempStore()
    let legacy = store.url(for: SaveStore.legacyGameID)
    try store.save(town(seed: 1), gameID: SaveStore.legacyGameID)
    let backup = legacy.appendingPathExtension("bak")
    try Data("backup".utf8).write(to: backup)
    try backdate(legacy)
    let bytes = try Data(contentsOf: legacy)

    let id = try #require(store.adoptLegacySave())

    #expect(id != SaveStore.legacyGameID)
    #expect(try Data(contentsOf: store.url(for: id)) == bytes)
    #expect(try Data(contentsOf: store.url(for: id).appendingPathExtension("bak")) == Data("backup".utf8))
    #expect(store.writeDate(gameID: id) == oldDate)
    #expect(try fileNames(in: store) == ["\(id.uuidString).json", "\(id.uuidString).json.bak"])
}

@Test("adopting twice, or with no legacy save, changes nothing")
func adoptingAgainChangesNothing() throws {
    let store = tempStore()
    #expect(store.adoptLegacySave() == nil)
    #expect(try fileNames(in: store).isEmpty)

    try store.save(town(seed: 1), gameID: SaveStore.legacyGameID)
    let id = try #require(store.adoptLegacySave())
    #expect(store.adoptLegacySave() == nil)
    #expect(try fileNames(in: store) == ["\(id.uuidString).json"])
}

@Test("a damaged or newer-version legacy save is moved, not dropped", arguments: [
    "not json",
    #"{"version":99,"world":{}}"#
])
func unreadableLegacySaveIsMoved(contents: String) throws {
    let store = tempStore()
    try Data(contents.utf8).write(to: store.url(for: SaveStore.legacyGameID))

    let id = try #require(store.adoptLegacySave())

    #expect(try Data(contentsOf: store.url(for: id)) == Data(contents.utf8))
    #expect(try store.listSaves().map(\.gameID) == [id])
}

@Test("a legacy save that can't be renamed stays loadable")
func legacySaveThatCannotBeRenamedStays() throws {
    let store = tempStore()
    let world = town(seed: 1)
    try store.save(world, gameID: SaveStore.legacyGameID)
    let folder = store.baseDirectory.path
    // A read-only folder refuses the rename and still allows the read.
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder) }

    #expect(store.adoptLegacySave() == nil)

    #expect(try store.listSaves().map(\.gameID) == [SaveStore.legacyGameID])
    #expect(try store.load(gameID: SaveStore.legacyGameID) == world)
}

@Test("scenario: returning to an older build loses nothing")
func bothTownsSurviveADowngrade() throws {
    let store = tempStore()
    let first = town(seed: 1), second = town(seed: 2)
    try store.save(first, gameID: SaveStore.legacyGameID)
    let firstID = try #require(store.adoptLegacySave())

    // An older build always writes the legacy slot.
    try store.save(second, gameID: SaveStore.legacyGameID)
    let secondID = try #require(store.adoptLegacySave())

    #expect(try Set(store.listSaves().map(\.gameID)) == [firstID, secondID])
    #expect(try store.load(gameID: firstID) == first)
    #expect(try store.load(gameID: secondID) == second)
}

@Test("a legacy save and its backup move together or not at all", arguments: ["json", "json.bak"])
func legacySaveAndBackupStayTogether(immovable: String) throws {
    let store = tempStore()
    let legacy = store.url(for: SaveStore.legacyGameID)
    try store.save(town(seed: 1), gameID: SaveStore.legacyGameID)
    try Data("backup".utf8).write(to: legacy.appendingPathExtension("bak"))
    let names = try fileNames(in: store)
    // An immutable file refuses a rename while its neighbours can still move.
    let locked = legacy.deletingPathExtension().appendingPathExtension(immovable).path
    try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked)
    defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked) }

    #expect(store.adoptLegacySave() == nil)

    #expect(try fileNames(in: store) == names)
}

@Test("a kill between the two renames is finished under the backup's ID")
func interruptedAdoptionIsFinished() throws {
    let store = tempStore()
    let id = UUID()
    let world = town(seed: 1)
    try store.save(world, gameID: SaveStore.legacyGameID)
    try Data("backup".utf8).write(to: store.url(for: id).appendingPathExtension("bak"))

    #expect(store.adoptLegacySave() == id)

    #expect(try store.load(gameID: id) == world)
    #expect(try fileNames(in: store) == ["\(id.uuidString).json", "\(id.uuidString).json.bak"])
}

@Test("a backup that belongs to a town or to the legacy slot lends no ID", arguments: [true, false])
func ownedBackupLendsNoID(legacyHasBackup: Bool) throws {
    let store = tempStore()
    let other = UUID()
    try Data("other".utf8).write(to: store.url(for: other).appendingPathExtension("bak"))
    if legacyHasBackup {
        // The legacy slot's own backup wins over a stray one.
        let backup = store.url(for: SaveStore.legacyGameID).appendingPathExtension("bak")
        try Data("legacy".utf8).write(to: backup)
    } else {
        try store.save(town(seed: 2), gameID: other)
    }
    try store.save(town(seed: 1), gameID: SaveStore.legacyGameID)

    let id = try #require(store.adoptLegacySave())

    #expect(id != other)
    #expect(try Data(contentsOf: store.url(for: other).appendingPathExtension("bak")) == Data("other".utf8))
}
