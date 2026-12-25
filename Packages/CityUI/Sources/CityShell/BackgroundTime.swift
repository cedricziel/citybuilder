#if canImport(UIKit)
import UIKit
#endif

/// Time the system grants an app that leaves the foreground, for work that has
/// to finish before it is suspended.
@MainActor
public enum BackgroundTime {
    /// Takes the time and returns the call that gives it back. `expired` runs
    /// when the system takes it back first.
    typealias Begin = (_ expired: @escaping @MainActor @Sendable () -> Void) -> @MainActor () -> Void

    #if canImport(UIKit)
    /// Runs `work`, keeping the app from being suspended while it does. The
    /// time is taken before this returns.
    public static func run(_ work: @escaping @Sendable () async -> Void) {
        run(work) { expired in
            let task = UIApplication.shared.beginBackgroundTask(expirationHandler: expired)
            return { UIApplication.shared.endBackgroundTask(task) }
        }
    }
    #endif

    @discardableResult
    static func run(_ work: @escaping @Sendable () async -> Void, begin: Begin) -> Task<Void, Never> {
        let time = Time()
        time.giveBack = begin { time.end() }
        return Task {
            await work()
            time.end()
        }
    }

    /// Given back once: after the work, or when the system wants it sooner.
    @MainActor
    private final class Time {
        var giveBack: (@MainActor () -> Void)?

        func end() {
            giveBack?()
            giveBack = nil
        }
    }
}
