import Foundation
@testable import CityPersistence

final class FakeClock: AutosaveClock, @unchecked Sendable {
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
final class ProbeWriter: FileWriter, @unchecked Sendable {
    private let lock = NSLock()
    private let disk = AtomicDiskWriter()
    private var failing = false
    private var writes = 0
    private var running = 0
    private(set) var maxConcurrent = 0
    var delay: TimeInterval = 0
    /// Holds the first write until the test signals it.
    var gate: DispatchSemaphore?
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
        if writeCount == 1 { gate?.wait() }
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
