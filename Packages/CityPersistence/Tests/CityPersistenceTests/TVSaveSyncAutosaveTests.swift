import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Task 8.1 of openspec/changes/safe-town-saves: Apple TV limits autosave
// uploads (design D12).

/// An Apple TV that has launched, with a clock the test moves.
private struct LaunchedTV {
    let harness = Harness()
    let clock = FakeClock()
    let sync: TVSaveSync
    let id = UUID()

    init(client: (any CloudKitClient)? = nil, callTimeout: Duration = .seconds(30)) async {
        sync = harness.launchSync(client: client, callTimeout: callTimeout, clock: clock)
        _ = await sync.launch()
        await sync.settle()
    }

    func autosave(seed: UInt64, of gameID: UUID? = nil) async throws {
        try harness.store.save(world(seed: seed), gameID: gameID ?? id)
        await sync.didAutosave(gameID: gameID ?? id)
    }

    /// Whether iCloud holds the save of `world(seed:)`.
    func uploaded(seed: UInt64, of gameID: UUID? = nil) async throws -> Bool {
        guard let record = await harness.client.records[gameID ?? id] else { return false }
        return try JSONDecoder().decode(SaveFile.self, from: record.body).world == world(seed: seed)
    }
}

@Test("scenario: frequent autosaves upload once")
func frequentAutosavesUploadOnce() async throws {
    let tv = await LaunchedTV()

    for seed: UInt64 in 1 ... 4 {
        try await tv.autosave(seed: seed)
        tv.clock.advance(70)
    }

    #expect(try await tv.uploaded(seed: 1))
    #expect(await tv.sync.pendingUploads == [tv.id])
}

@Test("an autosave uploads again once five minutes have passed")
func anAutosaveUploadsAfterTheInterval() async throws {
    let tv = await LaunchedTV()
    try await tv.autosave(seed: 1)

    tv.clock.advance(300)
    try await tv.autosave(seed: 2)

    #expect(try await tv.uploaded(seed: 2))
    #expect(await tv.sync.pendingUploads.isEmpty)
}

@Test("scenario: leaving the foreground uploads at once")
func leavingUploadsAtOnce() async throws {
    let tv = await LaunchedTV()
    try await tv.autosave(seed: 1)
    tv.clock.advance(60)
    try await tv.autosave(seed: 2)

    // Nothing new was written since, as with a paused game.
    await tv.sync.didSave(gameID: tv.id)

    #expect(try await tv.uploaded(seed: 2))
    #expect(await tv.sync.pendingUploads.isEmpty)
}

@Test("the limit counts for each town by itself")
func theLimitIsPerTown() async throws {
    let tv = await LaunchedTV()
    let other = UUID()
    try await tv.autosave(seed: 1)

    try await tv.autosave(seed: 2, of: other)

    #expect(try await tv.uploaded(seed: 2, of: other))
}

@Test("scenario: an unfinished upload is retried")
func anUnfinishedUploadIsRetried() async throws {
    let tv = await LaunchedTV()
    try await tv.autosave(seed: 1)
    tv.clock.advance(60)
    try await tv.autosave(seed: 2)

    // The app is gone before the interval ends.
    let relaunched = tv.harness.launchSync(clock: tv.clock)
    _ = await relaunched.launch()
    await relaunched.settle()

    #expect(try await tv.uploaded(seed: 2))
}

@Test("an upload that failed doesn't start the five minutes")
func aFailedUploadDoesNotCount() async throws {
    let harness = Harness()
    let client = ScriptedClient(inner: harness.client)
    let clock = FakeClock()
    let sync = harness.launchSync(client: client, callTimeout: .milliseconds(100), clock: clock)
    _ = await sync.launch()
    let id = UUID()
    await client.configure(hangsUploads: true)
    try harness.store.save(world(seed: 1), gameID: id)
    await sync.didAutosave(gameID: id)

    await client.configure()
    await sync.didAutosave(gameID: id)

    #expect(await harness.client.records[id] != nil)
}

@Test("a save made while its town uploads is not held by that upload")
func aSaveDuringAnUploadGoesUp() async throws {
    let harness = Harness()
    let client = HeldUploadClient(inner: harness.client)
    let sync = harness.launchSync(client: client, clock: FakeClock())
    _ = await sync.launch()
    let id = UUID()
    try harness.store.save(world(seed: 1), gameID: id)
    let autosave = Task { await sync.didAutosave(gameID: id) }
    await client.waitForHeldUpload()

    try harness.store.save(world(seed: 2), gameID: id)
    let left = Task { await sync.didSave(gameID: id) }
    // Both are waiting on the held upload before it is let go.
    while await !sync.urgent.contains(id) {
        await Task.yield()
    }
    await client.release()
    await autosave.value
    await left.value

    let body = try #require(await harness.client.records[id]).body
    #expect(try body == harness.bytes(of: id))
}
