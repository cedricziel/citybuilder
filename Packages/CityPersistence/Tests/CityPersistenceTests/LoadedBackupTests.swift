import CityCore
import Foundation
import Testing
@testable import CityPersistence

private func tempStore() -> SaveStore {
    SaveStore(baseDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("loaded-backup-\(UUID().uuidString)"))
}

private func world(atTick ticks: Int) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
}

private let firstSave = Date(timeIntervalSince1970: 1_700_000_000)
private let damage = Data("not json".utf8)

/// A town saved twice, so the first save is its backup, then damaged.
private func damagedTown(in store: SaveStore) throws -> UUID {
    let gameID = UUID()
    try store.autosave(world(atTick: 1), gameID: gameID, at: firstSave)
    try store.autosave(world(atTick: 5), gameID: gameID)
    try damage.write(to: store.url(for: gameID))
    return gameID
}

@Test("loading a good save says it is the save")
func goodSaveIsReportedAsSave() throws {
    let store = tempStore()
    let gameID = UUID()
    try store.save(world(atTick: 3), gameID: gameID)

    let loaded = try store.loadReportingSource(gameID: gameID)

    #expect(loaded.source == .save)
    #expect(loaded.world.tickCount == 3)
}

@Test("loading a damaged save says it is the backup, with the backup's date")
func backupIsReportedWithItsDate() throws {
    let store = tempStore()
    let gameID = try damagedTown(in: store)

    let loaded = try store.loadReportingSource(gameID: gameID)

    #expect(loaded.source == .backup(writtenAt: firstSave))
    #expect(loaded.world.tickCount == 1)
}

@Test("scenario: the damaged file is kept", arguments: [true, false])
func damagedFileIsKept(autosaving: Bool) throws {
    let store = tempStore()
    let gameID = try damagedTown(in: store)

    if autosaving {
        try store.autosave(world(atTick: 9), gameID: gameID)
    } else {
        try store.save(world(atTick: 9), gameID: gameID)
    }

    #expect(try store.load(gameID: gameID).tickCount == 9)
    #expect(try Data(contentsOf: store.damagedURL(for: gameID)) == damage)
}

/// A disk that refuses one file, as when it fills up.
final class RefusingWriter: FileWriter, @unchecked Sendable {
    var refused: URL?
    private let disk = AtomicDiskWriter()

    func write(_ data: Data, to url: URL) throws {
        if url == refused { throw CocoaError(.fileWriteOutOfSpace) }
        try disk.write(data, to: url)
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func remove(at url: URL) throws {
        try disk.remove(at: url)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }
}

@Test("the first save after loading a backup keeps that backup until the new save is on disk")
func firstSaveKeepsTheBackup() throws {
    let writer = RefusingWriter()
    let store = SaveStore(
        baseDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("loaded-backup-\(UUID().uuidString)"),
        writer: writer
    )
    let gameID = try damagedTown(in: store)
    let backup = try Data(contentsOf: store.backupURL(for: gameID))
    #expect(try store.load(gameID: gameID).tickCount == 1)

    writer.refused = store.url(for: gameID)
    #expect(throws: SaveError.self) { try store.autosave(world(atTick: 9), gameID: gameID) }
    #expect(try Data(contentsOf: store.backupURL(for: gameID)) == backup)
    #expect(try store.load(gameID: gameID).tickCount == 1)

    writer.refused = nil
    try store.autosave(world(atTick: 9), gameID: gameID)
    #expect(try Data(contentsOf: store.backupURL(for: gameID)) == backup)
    #expect(try Data(contentsOf: store.damagedURL(for: gameID)) == damage)

    // From the next save on, the town saved after loading is the backup.
    try store.autosave(world(atTick: 12), gameID: gameID)
    #expect(try store.decode(Data(contentsOf: store.backupURL(for: gameID))).tickCount == 9)
}

@Test("an iCloud copy written over a damaged save keeps the damaged file")
func replaceKeepsTheDamagedFile() throws {
    let store = tempStore()
    let gameID = try damagedTown(in: store)

    let replaced = try store.replace(
        gameID: gameID, with: Data(contentsOf: store.backupURL(for: gameID)),
        expecting: store.digest(gameID: gameID), dated: Date()
    )

    #expect(replaced)

    #expect(try Data(contentsOf: store.damagedURL(for: gameID)) == damage)
}

@Test("only the newest damaged file is kept, and saving a good town leaves it")
func newestDamagedFileWins() throws {
    let store = tempStore()
    let gameID = try damagedTown(in: store)
    try store.save(world(atTick: 9), gameID: gameID)
    let newer = Data("{}".utf8)
    try newer.write(to: store.url(for: gameID))

    try store.save(world(atTick: 12), gameID: gameID)
    try store.save(world(atTick: 15), gameID: gameID)

    #expect(try Data(contentsOf: store.damagedURL(for: gameID)) == newer)
}

@Test("a damaged file is not a town, and deleting the town removes it")
func damagedFileIsNotListedAndIsDeleted() throws {
    let store = tempStore()
    let gameID = try damagedTown(in: store)
    try store.save(world(atTick: 9), gameID: gameID)
    #expect(try store.listSaves().map(\.gameID) == [gameID])

    try store.delete(gameID: gameID)

    #expect(!FileManager.default.fileExists(atPath: store.damagedURL(for: gameID).path))
}
