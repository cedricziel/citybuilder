import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Task 7.2 of openspec/changes/safe-town-saves: sync writes through the store
// and knows by their contents which copy changed since the last sync.

/// Dies after `remaining` changes to the disk, as a stopped app does.
private final class StoppingWriter: FileWriter, @unchecked Sendable {
    private let disk = AtomicDiskWriter()
    private var remaining: Int

    init(after remaining: Int) {
        self.remaining = remaining
    }

    private func step() throws {
        guard remaining > 0 else { throw CocoaError(.fileWriteUnknown) }
        remaining -= 1
    }

    func write(_ data: Data, to url: URL) throws {
        try step()
        try disk.write(data, to: url)
    }

    func copy(_ url: URL, to copy: URL) throws {
        try step()
        try disk.copy(url, to: copy)
    }

    func remove(at url: URL) throws {
        try step()
        try disk.remove(at: url)
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }
}

/// Writes nothing that needs room; a clone needs none.
private final class FullDiskWriter: FileWriter {
    private let disk = AtomicDiskWriter()

    func write(_: Data, to _: URL) throws {
        throw CocoaError(.fileWriteOutOfSpace)
    }

    func copy(_ url: URL, to copy: URL) throws {
        try disk.copy(url, to: copy)
    }

    func remove(at url: URL) throws {
        try disk.remove(at: url)
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }
}

private extension Harness {
    /// A town this Apple TV has synced, which another device then played.
    func townPlayedElsewhere() async throws -> UUID {
        let id = UUID()
        try store.save(world(seed: 1), gameID: id)
        await launchSync().didSave(gameID: id)
        _ = try await client.upload(gameID: id, body: saveBytes(world(seed: 2)), deviceID: "iPad")
        return id
    }

    func sync(writingWith writer: FileWriter) -> TVSaveSync {
        TVSaveSync(
            store: SaveStore(baseDirectory: store.baseDirectory, writer: writer),
            client: client, deviceID: "Apple TV", defaultsSuite: defaultsSuite
        )
    }

    func backup(of gameID: UUID) -> World? {
        (try? store.writer.read(from: store.backupURL(for: gameID))).flatMap { try? store.decode($0) }
    }
}

@Test("scenario: an unchanged local copy follows iCloud")
func anUnchangedLocalCopyFollowsICloud() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()

    let result = await harness.launchSync().launch()

    #expect(result.conflicts.isEmpty)
    #expect(try harness.store.load(gameID: id) == world(seed: 2))
    #expect(harness.backup(of: id) == world(seed: 1))
}

@Test("A town changed on both sides is a conflict whichever copy is dated later", arguments: [-3600.0, 3600.0])
func changedOnBothSidesIsAConflict(offset: TimeInterval) async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()
    try harness.store.save(world(seed: 3), gameID: id)
    try await setLocalWriteDate(harness, gameID: id, offset: offset)

    let sync = harness.launchSync()
    let result = await sync.launch()
    await sync.settle()

    #expect(result.conflicts == [id])
    #expect(try harness.store.load(gameID: id) == world(seed: 3))
    #expect(try await harness.store.decode(#require(harness.client.records[id]).body) == world(seed: 2))
}

@Test("A save whose date changed, and nothing else, is not uploaded again")
func aRedatedSaveIsNotAChange() async throws {
    let harness = Harness()
    let id = UUID()
    try harness.store.save(world(), gameID: id)
    await harness.launchSync().didSave(gameID: id)
    let synced = await harness.client.records[id]
    try await setLocalWriteDate(harness, gameID: id, offset: 3600)

    let sync = harness.launchSync()
    _ = await sync.launch()
    await sync.settle()

    #expect(await harness.client.records[id] == synced)
}

@Test("Stopping at any step of a download loses neither copy", arguments: 0 ... 3)
func stoppingADownloadLosesNothing(changesBeforeStopping: Int) async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()

    _ = await harness.sync(writingWith: StoppingWriter(after: changesBeforeStopping)).launch()

    let kept = [try? harness.store.load(gameID: id), harness.backup(of: id)]
    #expect(kept.contains(world(seed: 1)))
    #expect(try await harness.store.decode(#require(harness.client.records[id]).body) == world(seed: 2))

    let result = await harness.launchSync().launch()

    #expect(result.conflicts.isEmpty)
    #expect(try harness.store.load(gameID: id) == world(seed: 2))
    #expect(harness.backup(of: id) == world(seed: 1))
}

@Test("A download applied but not yet recorded asks nothing at the next launch")
func stoppedBeforeTheSyncWasRecorded() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()
    // What a stop right after the write leaves behind.
    try harness.store.writer.write(#require(await harness.client.records[id]).body, to: harness.store.url(for: id))

    let result = await harness.launchSync().launch()

    #expect(result == TVLaunchSyncResult())
    #expect(try harness.store.load(gameID: id) == world(seed: 2))
}

@Test("A full disk keeps the local save, and the download follows later")
func aFullDiskKeepsTheLocalSave() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()

    let full = await harness.sync(writingWith: FullDiskWriter()).launch()

    #expect(full.restored.isEmpty)
    #expect(try harness.store.load(gameID: id) == world(seed: 1))
    #expect(try await harness.store.decode(#require(harness.client.records[id]).body) == world(seed: 2))

    _ = await harness.launchSync().launch()

    #expect(try harness.store.load(gameID: id) == world(seed: 2))
    #expect(harness.backup(of: id) == world(seed: 1))
}

@Test("A save that lands while its town downloads is kept")
func aSaveDuringTheDownloadIsKept() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()
    let client = ScriptedClient(inner: harness.client)
    let store = harness.store
    await client.configure(beforeFetch: { try? store.save(world(seed: 3), gameID: id) })

    let sync = harness.launchSync(client: client)
    _ = await sync.launch()
    await sync.settle()

    #expect(try harness.store.load(gameID: id) == world(seed: 3))
    #expect(try await harness.store.decode(#require(harness.client.records[id]).body) == world(seed: 2))
}

@Test("A snapshot taken before a download doesn't replace it")
func anOlderSnapshotDoesNotReplaceADownload() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()
    let ticket = harness.store.takeTicket()

    _ = await harness.launchSync().launch()
    let written = try harness.store.save(world(seed: 3), gameID: id, ticket: ticket)

    #expect(!written)
    #expect(try harness.store.load(gameID: id) == world(seed: 2))
}

@Test("Sync never brings back a town deleted on this Apple TV")
func aDeletedTownIsNotWrittenBack() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()
    try harness.store.delete(gameID: id)

    let resolved = await harness.launchSync().resolveConflict(gameID: id, keepICloud: true)

    #expect(resolved == .unreachable)
    #expect(!harness.store.exists(gameID: id))
}

@Test("Keeping the iCloud copy keeps this save as the backup")
func keepingICloudBacksUpTheLocalSave() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedElsewhere()
    try harness.store.save(world(seed: 3), gameID: id)

    let resolved = await harness.launchSync().resolveConflict(gameID: id, keepICloud: true)

    #expect(resolved == .resolved)
    #expect(harness.backup(of: id) == world(seed: 3))
}
