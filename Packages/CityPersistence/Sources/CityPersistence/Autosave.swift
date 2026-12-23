import CityCore
import Foundation

/// What asked for an autosave.
public enum AutosaveTrigger: Sendable, Equatable {
    /// The app is leaving the foreground or is about to terminate. Written
    /// before returning, because the system may suspend the process.
    case leavingForeground
    case seasonChange
    case interval
}

public enum AutosaveResult: Sendable, Equatable {
    case saved(Date)
    case failed(String)
}

/// The wall clock, injectable so tests never wait. The simulation never reads it.
public protocol AutosaveClock: Sendable {
    func now() -> Date
}

public struct SystemAutosaveClock: AutosaveClock {
    public init() {}
    public func now() -> Date {
        Date()
    }
}

/// Which worlds an autosave may replace the slot with.
public enum AutosavePolicy {
    /// False for a town not yet played, a bankrupt one and a lost scenario:
    /// none of them may replace a live town in the slot.
    public static func allows(_ world: World) -> Bool {
        world.tickCount > 0 && !world.isBankrupt && !world.economy.gameOver && world.scenarioLoss == nil
    }
}

/// Autosaves one game into its slot. Takes the snapshot on the main actor,
/// then encodes and writes on a serial queue, so the game never waits for the
/// disk. Triggers that arrive while a write runs coalesce into one more write
/// with a fresh snapshot afterwards. Leaving the foreground writes before it
/// returns.
@MainActor
public final class AutosaveCoordinator {
    public static let defaultInterval: TimeInterval = 300
    /// A season lasts a minute at normal speed; saving at every second one
    /// keeps the backup old enough to be worth going back to.
    public static let seasonGap: TimeInterval = 120

    public let gameID: UUID
    public private(set) var lastSavedAt: Date?

    private let store: SaveStore
    private let clock: any AutosaveClock
    private let interval: TimeInterval
    private let worldProvider: @MainActor () -> World?
    private let onResult: @MainActor (AutosaveResult) -> Void
    private let queue = DispatchQueue(label: "citybuilder.autosave", qos: .utility)

    private var lastAttempt: Date
    private var lastSavedTick: UInt64?
    /// The newest snapshot whose outcome was recorded.
    private var lastRecorded: SaveTicket?
    private var inFlight: Task<Void, Never>?
    private var hasPending = false
    private var isStopped = false

    /// `worldProvider` returns the world as it stands now, or nil when there
    /// is nothing to save (the game ended or is not a real game).
    public init(
        store: SaveStore,
        gameID: UUID,
        clock: any AutosaveClock = SystemAutosaveClock(),
        interval: TimeInterval = AutosaveCoordinator.defaultInterval,
        worldProvider: @escaping @MainActor () -> World?,
        onResult: @escaping @MainActor (AutosaveResult) -> Void = { _ in }
    ) {
        self.store = store
        self.gameID = gameID
        self.clock = clock
        self.interval = interval
        self.worldProvider = worldProvider
        self.onResult = onResult
        lastAttempt = clock.now()
    }

    /// Called every simulation step; asks for a save once the interval has passed.
    public func playStepped() {
        guard !isStopped, clock.now().timeIntervalSince(lastAttempt) >= interval else { return }
        request(.interval)
    }

    public func request(_ trigger: AutosaveTrigger) {
        guard !isStopped else { return }
        if trigger == .seasonChange, clock.now().timeIntervalSince(lastAttempt) < Self.seasonGap { return }
        if trigger == .leavingForeground {
            writeNow()
        } else if inFlight != nil {
            hasPending = true
        } else {
            startWrite()
        }
    }

    /// The game is over for this coordinator; later triggers do nothing.
    public func stop() {
        isStopped = true
    }

    /// Resolves once no write is running or waiting. For tests.
    public func waitUntilIdle() async {
        while let task = inFlight {
            await task.value
        }
    }

    private struct Snapshot: Sendable {
        let world: World
        let date: Date
        let ticket: SaveTicket
    }

    private func snapshot() -> Snapshot? {
        guard let world = worldProvider(), AutosavePolicy.allows(world), world.tickCount != lastSavedTick else { return nil }
        lastAttempt = clock.now()
        return Snapshot(world: world, date: lastAttempt, ticket: store.takeTicket())
    }

    /// Writes `snapshot`; false when a newer one is already on disk.
    private nonisolated static func write(_ snapshot: Snapshot, to store: SaveStore, gameID: UUID) -> Result<Bool, Error> {
        Result { try store.autosave(snapshot.world, gameID: gameID, at: snapshot.date, ticket: snapshot.ticket) }
    }

    private func startWrite() {
        guard let snapshot = snapshot() else { return }
        let store = store, gameID = gameID, queue = queue
        inFlight = Task { [weak self] in
            let outcome: Result<Bool, Error> = await withCheckedContinuation { continuation in
                queue.async {
                    continuation.resume(returning: Self.write(snapshot, to: store, gameID: gameID))
                }
            }
            self?.finish(outcome, of: snapshot)
        }
    }

    private func writeNow() {
        guard let snapshot = snapshot() else { return }
        let store = store, gameID = gameID
        let outcome = queue.sync { Self.write(snapshot, to: store, gameID: gameID) }
        hasPending = false
        record(outcome, of: snapshot)
    }

    private func finish(_ outcome: Result<Bool, Error>, of snapshot: Snapshot) {
        inFlight = nil
        record(outcome, of: snapshot)
        if hasPending {
            hasPending = false
            startWrite()
        }
    }

    /// Results arrive out of order when a write made while leaving the
    /// foreground overtakes a running one, so an older one says nothing.
    private func record(_ outcome: Result<Bool, Error>, of snapshot: Snapshot) {
        if let lastRecorded, snapshot.ticket < lastRecorded { return }
        switch outcome {
        case .success(false):
            return
        case .success(true):
            lastSavedTick = snapshot.world.tickCount
            lastSavedAt = snapshot.date
            onResult(.saved(snapshot.date))
        case let .failure(error):
            onResult(.failed("\(error)"))
        }
        lastRecorded = snapshot.ticket
    }
}
