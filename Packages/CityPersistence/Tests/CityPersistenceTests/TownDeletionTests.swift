import Foundation
import os
import Testing
@testable import CityCore
@testable import CityPersistence

// Tasks 5.1 and 5.2 of openspec/changes/safe-town-saves: a deletion removes a
// town completely, and only that town.

/// Real files, except that removing a file whose name ends in `failing` fails.
private final class StubbornWriter: FileWriter {
    let failing = OSAllocatedUnfairLock<String?>(initialState: nil)
    let sparing = OSAllocatedUnfairLock<String?>(initialState: nil)
    private let disk = AtomicDiskWriter()

    func write(_ data: Data, to url: URL) throws {
        try disk.write(data, to: url)
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func remove(at url: URL) throws {
        let spared = sparing.withLock { $0 }.map(url.path.hasSuffix) ?? false
        if let suffix = failing.withLock({ $0 }), url.path.hasSuffix(suffix), !spared {
            throw CocoaError(.fileWriteNoPermission)
        }
        try disk.remove(at: url)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }
}

private func tempStore(writer: FileWriter = AtomicDiskWriter()) -> SaveStore {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-delete-\(UUID().uuidString)")
    return SaveStore(baseDirectory: folder, writer: writer)
}

private func playedTown(atTick ticks: Int = 0) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
}

/// A town with every file a town can have: save, backup, damaged copy, details.
private func fullTown(in store: SaveStore) throws -> UUID {
    let gameID = store.newTownID()
    try store.save(playedTown(), gameID: gameID)
    try Data("not a save".utf8).write(to: store.url(for: gameID))
    try store.save(playedTown(atTick: 1), gameID: gameID)
    try store.autosave(playedTown(atTick: 2), gameID: gameID)
    try store.keepSessionStart(gameID: gameID, loaded: store.loadReportingSource(gameID: gameID))
    store.finishUpkeep()
    return gameID
}

/// Every file of the town, wherever it is below the saves folder.
private func files(of gameID: UUID, in store: SaveStore) throws -> [String: Data] {
    let paths = try FileManager.default.subpathsOfDirectory(atPath: store.baseDirectory.path)
        // Files only, not the town's folder of earlier saves.
        .filter { $0.contains(gameID.uuidString) && !$0.hasSuffix(gameID.uuidString) }
    return try Dictionary(uniqueKeysWithValues: paths.map { path in
        try (path, Data(contentsOf: store.baseDirectory.appendingPathComponent(path)))
    })
}

@Test("scenario: a confirmed deletion removes one town")
func deletionRemovesOneTown() throws {
    let store = tempStore()
    let doomed = try fullTown(in: store)
    let other = try fullTown(in: store)
    let kept = try files(of: other, in: store)
    // Save, backup, damaged copy, details, a checkpoint and the session's start.
    #expect(try files(of: doomed, in: store).count == 6)

    try store.delete(gameID: doomed)

    #expect(try files(of: doomed, in: store).isEmpty)
    #expect(try files(of: other, in: store) == kept)
    #expect(try store.listSaves().map(\.gameID) == [other])
}

@Test("scenario: a late autosave does not restore a deleted town")
func lateWritesDoNotRestoreATown() throws {
    let store = tempStore()
    let gameID = try fullTown(in: store)
    let ticket = store.takeTicket()

    try store.delete(gameID: gameID)

    #expect(try !store.autosave(playedTown(atTick: 3), gameID: gameID, ticket: ticket))
    #expect(try !store.save(playedTown(atTick: 3), gameID: gameID, ticket: ticket))
    #expect(try files(of: gameID, in: store).isEmpty)
}

@Test(
    "scenario: an interrupted deletion can be repeated",
    arguments: ["start.json", ".json.bak", ".json.damaged", "info", ".json"]
)
func interruptedDeletionCanBeRepeated(step: String) throws {
    let writer = StubbornWriter()
    let store = tempStore(writer: writer)
    let gameID = try fullTown(in: store)
    let suffix = switch step {
    case "start.json": "earlier/\(gameID.uuidString)/start.json"
    case "info": "info/\(gameID.uuidString).json"
    default: "\(gameID.uuidString)\(step)"
    }
    writer.failing.withLock { $0 = suffix }

    #expect(throws: (any Error).self) { try store.delete(gameID: gameID) }
    #expect(try store.listSaves().map(\.gameID) == [gameID])

    writer.failing.withLock { $0 = nil }
    try store.delete(gameID: gameID)
    #expect(try files(of: gameID, in: store).isEmpty)
}

@Test("a write made after the deletion does nothing")
func laterWritesDoNotRestoreATown() throws {
    let store = tempStore()
    let gameID = try fullTown(in: store)

    try store.delete(gameID: gameID)

    #expect(try !store.save(playedTown(atTick: 3), gameID: gameID))
    #expect(try !store.autosave(playedTown(atTick: 4), gameID: gameID))
    #expect(try files(of: gameID, in: store).isEmpty)
}

@Test("a town that stays after a failed deletion keeps its name and saves on")
func failedDeletionKeepsTheDetails() throws {
    let writer = StubbornWriter()
    let store = tempStore(writer: writer)
    let gameID = try fullTown(in: store)
    try store.rename(gameID: gameID, to: "Home")
    writer.failing.withLock { $0 = "\(gameID.uuidString).json" }
    // The info file ends the same way: only the save itself fails.
    writer.sparing.withLock { $0 = "info/\(gameID.uuidString).json" }

    #expect(throws: (any Error).self) { try store.delete(gameID: gameID) }

    #expect(store.storedInfo(gameID: gameID)?.name == "Home")
    #expect(try store.save(playedTown(atTick: 3), gameID: gameID))
}

@Test("details read after a deletion are not written back")
func detailsDoNotOutliveTheTown() throws {
    let store = tempStore()
    let gameID = try fullTown(in: store)

    try store.delete(gameID: gameID)

    #expect(throws: (any Error).self) { try store.townInfo(gameID: gameID) }
    #expect(store.townInfo(gameID: gameID, loaded: playedTown()) == nil)
    #expect(try files(of: gameID, in: store).isEmpty)
}
