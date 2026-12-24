import CityCore
import Foundation
import Testing
@testable import CityPersistence

/// The disk writer, with the first write held until a second one finishes. A
/// store that lets two writes run at once finishes the second one first.
private final class HoldingWriter: FileWriter, @unchecked Sendable {
    private let lock = NSLock()
    private let disk = AtomicDiskWriter()
    private var writes = 0
    private let secondWrite = DispatchSemaphore(value: 0)
    let firstWriteStarted = DispatchSemaphore(value: 0)

    func write(_ data: Data, to url: URL) throws {
        let isFirst: Bool = lock.withLock {
            writes += 1
            return writes == 1
        }
        if isFirst {
            firstWriteStarted.signal()
            _ = secondWrite.wait(timeout: .now() + 1)
        }
        try disk.write(data, to: url)
        if !isFirst { secondWrite.signal() }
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

/// The disk writer, which can fail every write to one file, as a full disk does.
private final class FailingWriter: FileWriter, @unchecked Sendable {
    private let lock = NSLock()
    private let disk = AtomicDiskWriter()
    private var failing: URL?

    func failWrites(to url: URL?) {
        lock.withLock { failing = url }
    }

    func write(_ data: Data, to url: URL) throws {
        if lock.withLock({ failing == url }) { throw NSError(domain: "full disk", code: 28) }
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

private func tempStore(writer: FileWriter = AtomicDiskWriter()) -> SaveStore {
    SaveStore(
        baseDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("store-tests-\(UUID().uuidString)"),
        writer: writer
    )
}

private func world(atTick ticks: Int) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
}

/// `data` rewritten as a save from the next app version.
private func fromNewerVersion(_ data: Data) throws -> Data {
    var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    object["version"] = SaveFile.currentVersion + 1
    return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
}

@Suite("Save store: one writer")
struct SaveStoreWriterTests {
    @Test("parallel saves of one game never fail or leave a damaged file")
    func parallelSaves() async throws {
        let store = tempStore()
        let gameID = UUID()
        let town = world(atTick: 5)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for writer in 0 ..< 2 {
                group.addTask {
                    for _ in 0 ..< 50 {
                        if writer == 0 {
                            try store.save(town, gameID: gameID)
                        } else {
                            try store.autosave(town, gameID: gameID)
                        }
                    }
                }
            }
            try await group.waitForAll()
        }
        #expect(try store.load(gameID: gameID) == town)
        store.finishUpkeep()
        let left = try FileManager.default.contentsOfDirectory(atPath: store.baseDirectory.path)
        // The town never changed, so there is no backup.
        #expect(left.sorted() == ["\(gameID.uuidString).json", "earlier", "info"])
        let details = try FileManager.default.contentsOfDirectory(atPath: store.infoURL(for: gameID).deletingLastPathComponent().path)
        #expect(details == ["\(gameID.uuidString).json"])
    }

    @Test("a failed autosave leaves the save and the older backup as they were")
    func failedWriteKeepsTheBackup() throws {
        let writer = FailingWriter()
        let store = tempStore(writer: writer)
        let gameID = UUID()
        try store.autosave(world(atTick: 5), gameID: gameID)
        try store.autosave(world(atTick: 10), gameID: gameID)
        let save = try Data(contentsOf: store.url(for: gameID))
        let backup = try Data(contentsOf: store.backupURL(for: gameID))
        writer.failWrites(to: store.url(for: gameID))

        #expect(throws: SaveError.self) { try store.autosave(world(atTick: 15), gameID: gameID) }
        #expect(try Data(contentsOf: store.url(for: gameID)) == save)
        #expect(try Data(contentsOf: store.backupURL(for: gameID)) == backup)
    }

    @Test("autosaving an unchanged tick again keeps the backup of the earlier one")
    func duplicateWriteKeepsTheBackup() throws {
        let store = tempStore()
        let gameID = UUID()
        let town = world(atTick: 10)
        try store.autosave(world(atTick: 5), gameID: gameID)
        try store.autosave(town, gameID: gameID)
        try store.autosave(town, gameID: gameID)

        #expect(try store.decode(Data(contentsOf: store.backupURL(for: gameID))).tickCount == 5)
        #expect(try store.load(gameID: gameID) == town)
    }

    @Test("a snapshot taken earlier never replaces a later one of the same game, whichever is written first")
    func olderTicketIsDropped() throws {
        let store = tempStore()
        let gameID = UUID(), other = UUID()
        let earlier = store.takeTicket()
        let later = store.takeTicket()
        #expect(try store.save(world(atTick: 25), gameID: gameID, ticket: later))
        #expect(try !store.autosave(world(atTick: 5), gameID: gameID, ticket: earlier))
        #expect(try !store.save(world(atTick: 5), gameID: gameID, ticket: earlier))
        #expect(try store.load(gameID: gameID).tickCount == 25)
        #expect(!FileManager.default.fileExists(atPath: store.backupURL(for: gameID).path))
        // Each game keeps its own order.
        #expect(try store.save(world(atTick: 5), gameID: other, ticket: earlier))
    }

    @Test("scenario: a newer version is never replaced")
    func newerVersionIsKept() throws {
        let store = tempStore()
        let gameID = UUID()
        try store.autosave(world(atTick: 5), gameID: gameID)
        try store.autosave(world(atTick: 10), gameID: gameID)
        let newer = try fromNewerVersion(Data(contentsOf: store.url(for: gameID)))
        try newer.write(to: store.url(for: gameID))
        let backup = try Data(contentsOf: store.backupURL(for: gameID))
        let refusal = SaveError.unknownVersion(SaveFile.currentVersion + 1)

        #expect(throws: refusal) { try store.load(gameID: gameID) }
        #expect(throws: refusal) { try store.save(world(atTick: 20), gameID: gameID) }
        #expect(throws: refusal) { try store.autosave(world(atTick: 20), gameID: gameID) }
        #expect(try Data(contentsOf: store.url(for: gameID)) == newer)
        #expect(try Data(contentsOf: store.backupURL(for: gameID)) == backup)
        #expect(try store.listSaves().map(\.gameID) == [gameID])
    }
}

private func setPermissions(_ permissions: Int, at url: URL) throws {
    try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
}

@Test("a save that exists but can't be read fails to load, and nothing overwrites it")
func unreadableSaveIsKept() throws {
    let store = tempStore()
    let gameID = UUID()
    try store.autosave(world(atTick: 1), gameID: gameID)
    try store.autosave(world(atTick: 5), gameID: gameID)
    let target = store.url(for: gameID)
    let bytes = try Data(contentsOf: target)
    let backup = try Data(contentsOf: store.backupURL(for: gameID))
    try setPermissions(0, at: target)

    #expect(throws: SaveError.self) { try store.load(gameID: gameID) }
    #expect(throws: SaveError.self) { try store.save(world(atTick: 9), gameID: gameID) }
    #expect(throws: SaveError.self) { try store.autosave(world(atTick: 9), gameID: gameID) }

    try setPermissions(0o644, at: target)
    #expect(try Data(contentsOf: target) == bytes)
    #expect(try Data(contentsOf: store.backupURL(for: gameID)) == backup)
}

@Test("deleting a town removes its save and its backup")
func deleteRemovesTheBackup() throws {
    let store = tempStore()
    let gameID = UUID()
    try store.autosave(world(atTick: 1), gameID: gameID)
    try store.autosave(world(atTick: 5), gameID: gameID)

    try store.delete(gameID: gameID)

    #expect(!FileManager.default.fileExists(atPath: store.url(for: gameID).path))
    #expect(!FileManager.default.fileExists(atPath: store.backupURL(for: gameID).path))
}
