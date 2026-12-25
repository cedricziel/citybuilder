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

/// Which towns may be autosaved.
public enum AutosavePolicy {
    /// False for a town not yet played, a bankrupt one and a lost scenario:
    /// none of them may replace the town's last live state.
    public static func allows(_ world: World) -> Bool {
        world.tickCount > 0 && !world.isBankrupt && !world.economy.gameOver && world.scenarioLoss == nil
    }
}

/// Autosaves the session's game into its own save. Takes the snapshot on the
/// main actor, then encodes and writes on a serial queue, so the game never
/// waits for the disk. Triggers that arrive while a write runs coalesce into
/// one more write with a fresh snapshot afterwards. Leaving the foreground
/// writes before it returns.
@MainActor
public final class AutosaveCoordinator {
    public static let defaultInterval: TimeInterval = 300
    /// A season lasts a minute at normal speed; saving at every second one
    /// keeps the backup old enough to be worth going back to.
    public static let seasonGap: TimeInterval = 120

    public typealias Game = (gameID: UUID, world: World)

    public private(set) var lastSavedAt: Date?

    private let store: SaveStore
    private let clock: any AutosaveClock
    private let interval: TimeInterval
    private let gameProvider: @MainActor () -> Game?
    private let onResult: @MainActor (AutosaveResult) -> Void
    private let queue = DispatchQueue(label: "citybuilder.autosave", qos: .utility)

    private var lastAttempt: Date
    private var lastSaved: (gameID: UUID, tick: UInt64)?
    /// The newest snapshot whose outcome was recorded.
    private var lastRecorded: SaveTicket?
    private var inFlight: Task<Void, Never>?
    private var hasPending = false
    private var isStopped = false

    /// `gameProvider` returns the game as it stands now, or nil when there is
    /// nothing to save. Its ID is read with each snapshot, because a loaded
    /// session gets its ID only after the coordinator is attached.
    public init(
        store: SaveStore,
        clock: any AutosaveClock = SystemAutosaveClock(),
        interval: TimeInterval = AutosaveCoordinator.defaultInterval,
        gameProvider: @escaping @MainActor () -> Game?,
        onResult: @escaping @MainActor (AutosaveResult) -> Void = { _ in }
    ) {
        self.store = store
        self.clock = clock
        self.interval = interval
        self.gameProvider = gameProvider
        self.onResult = onResult
        lastAttempt = clock.now()
    }

    /// Called every simulation step; asks for a save once the interval has passed.
    public func playStepped() {
        guard !isStopped, !attempted(within: interval) else { return }
        request(.interval)
    }

    public func request(_ trigger: AutosaveTrigger) {
        guard !isStopped else { return }
        if trigger == .seasonChange, attempted(within: Self.seasonGap) { return }
        if trigger == .leavingForeground {
            writeNow()
        } else if inFlight != nil {
            hasPending = true
        } else {
            startWrite()
        }
    }

    /// The player saves by hand: written before returning, whatever the
    /// town's state, and counted as the last save. The caller reports the
    /// outcome, so `onResult` is not called.
    public func save(_ world: World, gameID: UUID) throws {
        let snapshot = take((gameID, world))
        try store.save(world, gameID: gameID, at: snapshot.date, ticket: snapshot.ticket)
        note(snapshot)
    }

    /// The player leaves the game: writes its last state, then stops.
    public func end() {
        request(.leavingForeground)
        stop()
    }

    /// Blocks until a running write is on disk; its result still comes
    /// later, or not at all if a newer write overtakes it. True when there
    /// was one.
    public func finishRunningWrite() -> Bool {
        guard inFlight != nil else { return false }
        queue.sync {}
        return true
    }

    /// Later triggers do nothing, and a save still waiting is dropped.
    public func stop() {
        isStopped = true
        hasPending = false
    }

    /// Resolves once no write is running or waiting. For tests.
    public func waitUntilIdle() async {
        while let task = inFlight {
            await task.value
        }
    }

    private struct Snapshot: Sendable {
        let gameID: UUID
        let world: World
        let date: Date
        let ticket: SaveTicket
    }

    /// The game to autosave now, or nil when it may not or need not be saved.
    private func snapshot() -> Snapshot? {
        guard let game = gameProvider(), AutosavePolicy.allows(game.world) else { return nil }
        if let lastSaved, lastSaved == (game.gameID, game.world.tickCount) { return nil }
        return take(game)
    }

    /// Whether the last attempt is less than `gap` old. A clock set back makes
    /// it look like the future, which counts as due.
    private func attempted(within gap: TimeInterval) -> Bool {
        let elapsed = clock.now().timeIntervalSince(lastAttempt)
        return elapsed >= 0 && elapsed < gap
    }

    private func take(_ game: Game) -> Snapshot {
        lastAttempt = clock.now()
        return Snapshot(gameID: game.gameID, world: game.world, date: lastAttempt, ticket: store.takeTicket())
    }

    /// Writes `snapshot`; false when a newer one is already on disk.
    private nonisolated static func write(_ snapshot: Snapshot, to store: SaveStore) -> Result<Bool, Error> {
        Result { try store.autosave(snapshot.world, gameID: snapshot.gameID, at: snapshot.date, ticket: snapshot.ticket) }
    }

    private func startWrite() {
        guard let snapshot = snapshot() else { return }
        let store = store
        let (outcomes, written) = AsyncStream.makeStream(of: Result<Bool, Error>.self)
        // On the queue before this returns, so `finishRunningWrite` can wait for it.
        queue.async {
            written.yield(Self.write(snapshot, to: store))
            written.finish()
        }
        inFlight = Task { [weak self] in
            for await outcome in outcomes {
                self?.finish(outcome, of: snapshot)
            }
        }
    }

    private func writeNow() {
        guard let snapshot = snapshot() else { return }
        let store = store
        let outcome = queue.sync { Self.write(snapshot, to: store) }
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
            note(snapshot)
            onResult(.saved(snapshot.date))
        case let .failure(error):
            lastRecorded = snapshot.ticket
            onResult(.failed("\(error)"))
        }
    }

    private func note(_ snapshot: Snapshot) {
        lastSaved = (snapshot.gameID, snapshot.world.tickCount)
        lastSavedAt = snapshot.date
        lastRecorded = snapshot.ticket
    }
}
