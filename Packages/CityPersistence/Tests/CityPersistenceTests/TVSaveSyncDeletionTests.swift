import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Task 7.4 of openspec/changes/safe-town-saves: a deletion syncs as a marker on
// the record (design D11).

/// Two Apple TVs on one iCloud account, both holding the same town.
private struct TwoTVs {
    let one: Harness
    let two: Harness
    let id = UUID()

    init() async throws {
        one = Harness()
        two = Harness(client: one.client)
        try one.store.save(world(seed: 1), gameID: id)
        await one.launched()
        await two.launched()
    }

    func record() async -> CloudRecord? {
        await one.client.records[id]
    }

    func isMarkedDeleted() async -> Bool {
        await record()?.deletedAt != nil
    }
}

private extension Harness {
    @discardableResult
    func launched(_ sync: TVSaveSync? = nil) async -> TVLaunchSyncResult {
        let sync = sync ?? launchSync()
        let result = await sync.launch()
        await sync.settle()
        return result
    }

    /// Deletes as the title screen does: the files, then word to sync.
    @discardableResult
    func delete(_ gameID: UUID, sync: TVSaveSync? = nil) async throws -> TVSaveSync {
        try store.delete(gameID: gameID)
        let sync = sync ?? launchSync()
        await sync.didDelete(gameID: gameID)
        await sync.settle()
        return sync
    }

    func saved(_ gameID: UUID, seed: UInt64, _ sync: TVSaveSync) async throws {
        try store.save(world(seed: seed), gameID: gameID)
        await sync.didSave(gameID: gameID)
        await sync.settle()
    }

    func holds(_ gameID: UUID, seed: UInt64) throws -> Bool {
        try store.exists(gameID: gameID) && store.load(gameID: gameID) == world(seed: seed)
    }
}

@Test("scenario: a deleted town goes away on the other device")
func aDeletedTownGoesAway() async throws {
    let tvs = try await TwoTVs()

    try await tvs.one.delete(tvs.id)
    #expect(await tvs.isMarkedDeleted())
    #expect(await tvs.record()?.body.isEmpty == true)
    await tvs.two.launched()
    await tvs.one.launched()

    #expect(!tvs.one.store.exists(gameID: tvs.id))
    #expect(!tvs.two.store.exists(gameID: tvs.id))
    #expect(!tvs.two.store.writer.exists(at: tvs.two.store.backupURL(for: tvs.id)))
    #expect(await tvs.isMarkedDeleted())
}

@Test("scenario: newer play wins over a deletion", arguments: [false, true])
func newerPlayWins(deletedOffline: Bool) async throws {
    let tvs = try await TwoTVs()
    let sync = tvs.two.launchSync()
    await tvs.two.launched(sync)
    if deletedOffline { await tvs.one.client.setAccountAvailable(false) }
    let deleting = deletedOffline ? try await tvs.one.delete(tvs.id) : nil
    await tvs.one.client.setAccountAvailable(true)

    try await tvs.two.saved(tvs.id, seed: 2, sync)
    if deleting == nil { try await tvs.one.delete(tvs.id) }
    await tvs.one.launched()

    #expect(await !tvs.isMarkedDeleted())
    #expect(try tvs.one.holds(tvs.id, seed: 2))
    #expect(try tvs.two.holds(tvs.id, seed: 2))
}

@Test("scenario: an offline deletion waits")
func anOfflineDeletionWaits() async throws {
    let tvs = try await TwoTVs()
    await tvs.one.client.setAccountAvailable(false)
    try await tvs.one.delete(tvs.id)

    await tvs.one.client.setAccountAvailable(true)
    let result = await tvs.one.launched()

    #expect(result.restored.isEmpty)
    #expect(!tvs.one.store.exists(gameID: tvs.id))
    #expect(await tvs.isMarkedDeleted())
}

@Test("scenario: purged files are downloaded again")
func purgedFilesComeBack() async throws {
    let tvs = try await TwoTVs()

    try FileManager.default.removeItem(at: tvs.one.store.baseDirectory)
    await tvs.one.launched()

    #expect(try tvs.one.holds(tvs.id, seed: 1))
    #expect(await !tvs.isMarkedDeleted())
}

@Test("play the deleting Apple TV never saw brings the town back")
func unsyncedPlayBringsItBack() async throws {
    let tvs = try await TwoTVs()
    try tvs.two.store.save(world(seed: 2), gameID: tvs.id)
    try await tvs.one.delete(tvs.id)

    let result = await tvs.two.launched()
    await tvs.one.launched()

    #expect(result.keptTwice.isEmpty)
    #expect(try tvs.two.store.listSaves().count == 1)
    #expect(await !tvs.isMarkedDeleted())
    #expect(try tvs.one.holds(tvs.id, seed: 2))
}

/// A server on which an upload doesn't clear a deletion's marker.
private actor StickyMarkerClient: CloudKitClient {
    let inner: InMemoryCloudKitClient

    init(inner: InMemoryCloudKitClient) {
        self.inner = inner
    }

    func upload(
        gameID: UUID, body: Data, label: TownLabel?, deviceID: String, expecting: UploadExpectation
    ) async throws -> CloudRecord {
        let wasMarked = await inner.records[gameID]?.deletedAt != nil
        let record = try await inner.upload(
            gameID: gameID, body: body, label: label, deviceID: deviceID, expecting: expecting
        )
        guard wasMarked else { return record }
        try await inner.markDeleted(gameID: gameID, deviceID: deviceID, expecting: .anyRecord)
        let marker = await inner.records[gameID]
        return CloudRecord(
            gameID: gameID, body: body, modificationDate: record.modificationDate, currentDevice: deviceID,
            changeTag: marker?.changeTag, label: record.label, deletedAt: marker?.deletedAt
        )
    }

    func markDeleted(gameID: UUID, deviceID: String, expecting: UploadExpectation) async throws {
        try await inner.markDeleted(gameID: gameID, deviceID: deviceID, expecting: expecting)
    }

    func fetchLatest(gameID: UUID) async throws -> CloudRecord? {
        try await inner.fetchLatest(gameID: gameID)
    }

    func listGames() async throws -> [CloudRecordSummary] {
        try await inner.listGames()
    }

    func isAccountAvailable() async -> Bool {
        await inner.isAccountAvailable()
    }
}

@Test("a town whose marker an upload didn't clear is never deleted")
func anUnclearedMarkerDeletesNothing() async throws {
    let tvs = try await TwoTVs()
    try tvs.two.store.save(world(seed: 2), gameID: tvs.id)
    try await tvs.one.delete(tvs.id)
    let client = StickyMarkerClient(inner: tvs.one.client)

    await tvs.two.launched(tvs.two.launchSync(client: client))
    await tvs.two.launched(tvs.two.launchSync(client: client))

    #expect(try tvs.two.holds(tvs.id, seed: 2))
    #expect(await tvs.two.launchSync().pendingUploads == [tvs.id])
}

@Test("scenario: a deletion during play")
@MainActor
func aTownInPlayStays() async throws {
    let tvs = try await TwoTVs()
    let sync = tvs.two.launchSync()
    await tvs.two.launched(sync)
    var moved = false
    await sync.onConflictInPlay { _ in
        moved = true
        return nil
    }
    try await tvs.one.delete(tvs.id)

    // The app becomes active again before the player has saved.
    await sync.didSave(gameID: tvs.id)
    await sync.settle()
    #expect(tvs.two.store.exists(gameID: tvs.id))
    #expect(await tvs.isMarkedDeleted())
    try await tvs.two.saved(tvs.id, seed: 2, sync)

    #expect(!moved)
    #expect(await !tvs.isMarkedDeleted())
    #expect(try tvs.two.holds(tvs.id, seed: 2))
    #expect(try tvs.two.store.listSaves().count == 1)
}

@Test("a rename elsewhere doesn't keep a deleted town")
func aRenameDoesNotOutweighADeletion() async throws {
    let tvs = try await TwoTVs()
    try tvs.two.store.rename(gameID: tvs.id, to: "Saltmere")
    await tvs.two.launched()

    try await tvs.one.delete(tvs.id)
    await tvs.two.launched()

    #expect(await tvs.isMarkedDeleted())
    #expect(!tvs.two.store.exists(gameID: tvs.id))
}

@Test("a deletion that left the town here doesn't mark it in iCloud")
func aTownStillHereIsNotMarked() async throws {
    let tvs = try await TwoTVs()
    let sync = tvs.one.launchSync()

    await sync.didDelete(gameID: tvs.id)
    await sync.settle()
    try FileManager.default.removeItem(at: tvs.one.store.baseDirectory)
    await tvs.one.launched()

    #expect(await !tvs.isMarkedDeleted())
    #expect(try tvs.one.holds(tvs.id, seed: 1))
}

@Test("a town that comes back is downloaded by the Apple TV that deleted it, without a relaunch")
func aRevivedTownDownloads() async throws {
    let tvs = try await TwoTVs()
    let sync = try await tvs.one.delete(tvs.id)
    let other = tvs.two.launchSync()
    try tvs.two.store.save(world(seed: 2), gameID: tvs.id)
    await tvs.two.launched(other)

    // The same app, back on the title screen.
    await tvs.one.launched(sync)

    #expect(try tvs.one.holds(tvs.id, seed: 2))
}
