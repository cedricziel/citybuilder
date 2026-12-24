import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence

private final class FakeClock: AutosaveClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_000_000)
    func now() -> Date {
        lock.withLock { current }
    }

    func advance(_ seconds: TimeInterval) {
        lock.withLock { current = current.addingTimeInterval(seconds) }
    }
}

/// A writer on the real disk that can fail writes to chosen files and
/// reports how many writes ran at once.
private final class ProbeWriter: FileWriter, @unchecked Sendable {
    private let lock = NSLock()
    private let disk = AtomicDiskWriter()
    private var failing = false
    private var writes = 0
    private var running = 0
    private(set) var maxConcurrent = 0
    var delay: TimeInterval = 0
    /// Holds the first write until another one finishes, or a second passes.
    var holdsFirstWrite = false
    private let laterWrite = DispatchSemaphore(value: 0)

    var writeCount: Int {
        lock.withLock { writes }
    }

    func failWrites(_ value: Bool) {
        lock.withLock { failing = value }
    }

    func write(_ data: Data, to url: URL) throws {
        // The probe watches saves, not the towns' details.
        if url.deletingLastPathComponent().lastPathComponent == "info" { return try disk.write(data, to: url) }
        let shouldFail: Bool = lock.withLock {
            writes += 1
            running += 1
            maxConcurrent = max(maxConcurrent, running)
            return failing
        }
        defer { lock.withLock { running -= 1 } }
        if delay > 0 { Thread.sleep(forTimeInterval: delay) }
        let isFirst = holdsFirstWrite && writeCount == 1
        if isFirst { _ = laterWrite.wait(timeout: .now() + 1) }
        if shouldFail { throw NSError(domain: "fault", code: 1) }
        try disk.write(data, to: url)
        if holdsFirstWrite, !isFirst { laterWrite.signal() }
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func remove(at url: URL) throws {
        try disk.remove(at: url)
    }

    /// Checkpoint copies don't count: these tests count saves.
    func copy(_ url: URL, to copy: URL) throws {
        try disk.copy(url, to: copy)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }
}

private func tempDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("autosave-tests-\(UUID().uuidString)")
}

private func playedWorld(ticks: Int) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
}

private func bankruptWorld() throws -> World {
    let data = try JSONEncoder().encode(playedWorld(ticks: 5))
    var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var economy = try #require(object["economy"] as? [String: Any])
    economy["gameOver"] = true
    object["economy"] = economy
    return try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
}

@MainActor
private final class AutosaveHarness {
    let clock = FakeClock()
    let writer = ProbeWriter()
    let store: SaveStore
    var gameID = UUID()
    var world: World?
    var results: [AutosaveResult] = []
    var coordinator: AutosaveCoordinator!

    init(world: World? = playedWorld(ticks: 5)) {
        store = SaveStore(baseDirectory: tempDirectory(), writer: writer)
        self.world = world
        coordinator = AutosaveCoordinator(
            store: store, clock: clock, interval: 300,
            gameProvider: { [unowned self] in self.world.map { (self.gameID, $0) } },
            onResult: { [unowned self] in results.append($0) }
        )
    }

    func play(_ ticks: Int) {
        guard var current = world else { return }
        for _ in 0 ..< ticks {
            _ = current.tick()
        }
        world = current
    }
}

@MainActor
@Suite("Autosave")
struct AutosaveTests {
    @Test("a season change saves the played town into the slot")
    func seasonChangeSaves() async throws {
        let harness = AutosaveHarness()
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.results.count == 1)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 5)
    }

    @Test("a season change within two minutes of the last save is skipped")
    func seasonGap() async {
        let harness = AutosaveHarness()
        harness.clock.advance(119)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 0)
        harness.clock.advance(1)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.results.count == 1)
        harness.play(5)
        harness.clock.advance(60)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.results.count == 1)
    }

    @Test("an older result never moves the autosave time back or reports a failure")
    func olderResultIgnored() async throws {
        let late = AutosaveHarness()
        late.clock.advance(120)
        late.coordinator.request(.seasonChange)
        late.play(5)
        late.clock.advance(10)
        late.coordinator.request(.leavingForeground)
        await late.coordinator.waitUntilIdle()
        #expect(late.results == [.saved(late.clock.now())])
        #expect(late.coordinator.lastSavedAt == late.clock.now())
        #expect(try late.store.load(gameID: late.gameID).tickCount == 10)

        let failing = AutosaveHarness()
        failing.writer.delay = 0.2
        failing.writer.failWrites(true)
        failing.clock.advance(120)
        failing.coordinator.request(.seasonChange)
        while failing.writer.writeCount == 0 {
            await Task.yield()
        }
        failing.writer.failWrites(false)
        failing.play(5)
        failing.coordinator.request(.leavingForeground)
        await failing.coordinator.waitUntilIdle()
        #expect(failing.results == [.saved(failing.clock.now())])
    }

    @Test("the coordinator saves to the ID the session has at snapshot time")
    func readsIDAtSnapshot() throws {
        let harness = AutosaveHarness()
        let attached = harness.gameID
        harness.gameID = UUID()
        harness.coordinator.request(.leavingForeground)
        #expect(!harness.store.exists(gameID: attached))
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 5)
    }

    @Test("save A, start B, autosave B twice: A still loads unchanged")
    func otherGameUntouched() throws {
        let harness = AutosaveHarness()
        let townA = harness.gameID
        let worldA = try #require(harness.world)
        harness.coordinator.request(.leavingForeground)
        harness.gameID = UUID()
        harness.world = World.newGame(layout: .singleIsland, seed: 7)
        harness.play(3)
        harness.coordinator.request(.leavingForeground)
        harness.play(3)
        harness.coordinator.request(.leavingForeground)
        #expect(try harness.store.load(gameID: townA) == worldA)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 6)
    }

    @Test("scenario: an older snapshot is dropped")
    func manualSaveOutlastsHeldAutosave() async throws {
        let harness = AutosaveHarness()
        harness.writer.holdsFirstWrite = true
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        while harness.writer.writeCount == 0 {
            await Task.yield()
        }
        harness.play(20)
        try harness.coordinator.save(#require(harness.world), gameID: harness.gameID)
        await harness.coordinator.waitUntilIdle()
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 25)
    }

    @Test("a manual save counts as the last save, so the next trigger on the same tick writes nothing")
    func manualSaveCounts() async throws {
        let harness = AutosaveHarness()
        harness.clock.advance(120)
        try harness.coordinator.save(#require(harness.world), gameID: harness.gameID)
        #expect(harness.coordinator.lastSavedAt == harness.clock.now())
        harness.coordinator.request(.leavingForeground)
        #expect(harness.writer.writeCount == 1)
        // The season gap counts from it too.
        harness.play(5)
        harness.clock.advance(119)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 1)
    }

    @Test("a manual save writes a town the policy would skip, and throws when it fails")
    func manualSaveAlwaysWrites() throws {
        let harness = AutosaveHarness(world: World.newGame())
        try harness.coordinator.save(#require(harness.world), gameID: harness.gameID)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 0)
        harness.writer.failWrites(true)
        #expect(throws: SaveError.self) {
            try harness.coordinator.save(World.newGame(), gameID: harness.gameID)
        }
        #expect(harness.results.isEmpty)
    }

    @Test("ending a game writes its last state")
    func endWrites() throws {
        let harness = AutosaveHarness()
        harness.coordinator.end()
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 5)
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 5)
    }

    @Test("ending a game just saved by hand writes nothing, so the backup stays")
    func endAfterManualSave() throws {
        let harness = AutosaveHarness()
        try harness.coordinator.save(#require(harness.world), gameID: harness.gameID)
        harness.coordinator.end()
        #expect(harness.writer.writeCount == 1)
    }

    @Test("the interval saves after five minutes and not before")
    func intervalTrigger() async {
        let harness = AutosaveHarness()
        harness.clock.advance(299)
        harness.coordinator.playStepped()
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 0)
        harness.clock.advance(1)
        harness.coordinator.playStepped()
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 1)
        // The next interval starts from that save.
        harness.play(3)
        harness.clock.advance(100)
        harness.coordinator.playStepped()
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 1)
    }

    @Test("triggers during a write coalesce into one more write, never concurrent")
    func coalescing() async throws {
        let harness = AutosaveHarness()
        harness.writer.delay = 0.05
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        harness.play(2)
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        harness.coordinator.request(.interval)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        // The first save writes the file; the one coalesced save writes the backup and the file.
        #expect(harness.writer.writeCount == 3)
        #expect(harness.results.count == 2)
        #expect(harness.writer.maxConcurrent == 1)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 7)
    }

    @Test("leaving the foreground has written before it returns")
    func leavingForegroundWritesNow() throws {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 5)
        #expect(harness.results.count == 1)
    }

    @Test("a town unchanged since the last save is not written again")
    func unchangedTownSkipped() async {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        harness.coordinator.request(.leavingForeground)
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 1)
    }

    @Test("no autosave for a town not yet played, a bankrupt town or a lost scenario")
    func finishedOrFreshGamesSkipped() async throws {
        let fresh = AutosaveHarness(world: World.newGame())
        fresh.coordinator.request(.leavingForeground)
        #expect(fresh.writer.writeCount == 0)

        let bankrupt = try bankruptWorld()
        #expect(!AutosavePolicy.allows(bankrupt))
        let broke = AutosaveHarness(world: bankrupt)
        broke.coordinator.request(.leavingForeground)
        broke.clock.advance(120)
        broke.coordinator.request(.seasonChange)
        await broke.coordinator.waitUntilIdle()
        #expect(broke.writer.writeCount == 0)
        #expect(!broke.store.exists(gameID: broke.gameID))

        var lost = playedWorld(ticks: 5)
        lost.scenarioLoss = .deadline
        let beaten = AutosaveHarness(world: lost)
        beaten.coordinator.request(.leavingForeground)
        #expect(!AutosavePolicy.allows(lost))
        #expect(beaten.writer.writeCount == 0)

        let none = AutosaveHarness(world: nil)
        none.coordinator.request(.leavingForeground)
        #expect(none.writer.writeCount == 0)
    }

    @Test("a clock set back holds off neither the interval nor the season save")
    func clockSetBack() async {
        let harness = AutosaveHarness()
        harness.clock.advance(-86400)
        harness.coordinator.playStepped()
        await harness.coordinator.waitUntilIdle()
        #expect(harness.results.count == 1)

        harness.play(1)
        harness.clock.advance(-86400)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.results.count == 2)
    }

    @Test("a quit without saving drops a save still waiting to be written")
    func stopDropsTheWaitingSave() async {
        let harness = AutosaveHarness()
        harness.writer.holdsFirstWrite = true
        harness.coordinator.request(.interval)
        harness.play(1)
        harness.coordinator.request(.interval)
        harness.play(1)

        harness.coordinator.stop()
        await harness.coordinator.waitUntilIdle()

        #expect(harness.writer.writeCount == 1)
    }

    @Test("a stopped coordinator saves nothing")
    func stopped() async {
        let harness = AutosaveHarness()
        harness.coordinator.stop()
        harness.clock.advance(120)
        harness.coordinator.request(.leavingForeground)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(harness.writer.writeCount == 0)
    }

    @Test("a failed save keeps the previous file and reports it")
    func failedSaveKeepsPreviousFile() async throws {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        let before = try harness.writer.read(from: harness.store.url(for: harness.gameID))
        harness.play(4)
        harness.writer.failWrites(true)
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        guard case .failed = harness.results.last else {
            Issue.record("expected a failure report")
            return
        }
        #expect(try harness.writer.read(from: harness.store.url(for: harness.gameID)) == before)
        // The next trigger tries again.
        harness.writer.failWrites(false)
        harness.clock.advance(120)
        harness.coordinator.request(.seasonChange)
        await harness.coordinator.waitUntilIdle()
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 9)
    }

    @Test("the previous autosave becomes the single backup")
    func backupKeepsPreviousAutosave() throws {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        let backup = try harness.store.decode(harness.writer.read(from: harness.store.backupURL(for: harness.gameID)))
        #expect(backup.tickCount == 10)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 15)
    }

    @Test("a corrupt main file loads from the backup")
    func corruptMainFallsBackToBackup() throws {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        try Data("not json".utf8).write(to: harness.store.url(for: harness.gameID))
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 5)
    }

    @Test("a corrupt main file never replaces a good backup")
    func corruptMainKeepsBackup() throws {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        try Data("not json".utf8).write(to: harness.store.url(for: harness.gameID))
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        #expect(try harness.store.decode(harness.writer.read(from: harness.store.backupURL(for: harness.gameID))).tickCount == 5)
        #expect(try harness.store.load(gameID: harness.gameID).tickCount == 15)
    }

    @Test("a corrupt main file without a backup still fails to load")
    func corruptWithoutBackupFails() throws {
        let harness = AutosaveHarness()
        try FileManager.default.createDirectory(at: harness.store.baseDirectory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: harness.store.url(for: harness.gameID))
        #expect(throws: SaveError.self) { try harness.store.load(gameID: harness.gameID) }
    }

    @Test("the disk writer leaves the old file when the write fails")
    func atomicWriteKeepsOldFile() throws {
        let dir = tempDirectory()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let target = dir.appendingPathComponent("slot.json")
        let writer = AtomicDiskWriter()
        try writer.write(Data("old".utf8), to: target)
        // A folder that takes no new file makes the write fail.
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: dir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path) }
        #expect(throws: (any Error).self) { try writer.write(Data("new".utf8), to: target) }
        #expect(try Data(contentsOf: target) == Data("old".utf8))
    }

    @Test("the disk writer replaces an existing file")
    func atomicWriteReplaces() throws {
        let dir = tempDirectory()
        let target = dir.appendingPathComponent("slot.json")
        let writer = AtomicDiskWriter()
        try writer.write(Data("old".utf8), to: target)
        try writer.write(Data("new".utf8), to: target)
        #expect(try Data(contentsOf: target) == Data("new".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path) == ["slot.json"])
    }

    @Test("the backup is not listed as a save")
    func backupNotListed() throws {
        let harness = AutosaveHarness()
        harness.coordinator.request(.leavingForeground)
        harness.play(5)
        harness.coordinator.request(.leavingForeground)
        #expect(try harness.store.listSaves().map(\.gameID) == [harness.gameID])
    }
}
