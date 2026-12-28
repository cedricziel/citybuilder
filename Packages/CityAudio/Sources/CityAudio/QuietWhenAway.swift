import Foundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// A gain that moves to its target over wall-clock time, so a change in what is heard never clicks.
@MainActor
final class GainGlide {
    private static let step = 0.025

    /// The most one late step may move, so a stall can't turn a fade into a jump.
    private static let longestStep = 0.1

    private(set) var gain: Float = 1
    private var target: Float = 1
    private var task: Task<Void, Never>?
    /// The gain's change per second, over the whole range.
    private var rate: Float
    private let seconds: Double
    private let now: () -> ContinuousClock.Instant
    private let apply: (Float) -> Void

    init(
        seconds: Double, now: @escaping () -> ContinuousClock.Instant = { .now },
        apply: @escaping (Float) -> Void
    ) {
        rate = Float(1 / seconds)
        self.seconds = seconds
        self.now = now
        self.apply = apply
    }

    func jump(to value: Float) {
        task?.cancel()
        task = nil
        gain = value
        target = value
        apply(value)
    }

    var isSettled: Bool {
        gain == target
    }

    /// Moves to `value` at the pace of `duration` for the whole range, by the clock: steps run late
    /// under load.
    func glide(to value: Float, over duration: Double? = nil) {
        rate = Float(1 / (duration ?? seconds))
        target = value
        guard task == nil, gain != target else { return }
        var last = now()
        task = Task { [weak self] in
            while !Task.isCancelled, let self, gain != target {
                try? await Task.sleep(for: .seconds(Self.step))
                guard !Task.isCancelled else { return }
                let time = now()
                let elapsed = (time - last) / .seconds(1)
                last = time
                tick(dt: min(elapsed, Self.longestStep))
            }
            // A cancelled fade may already have a successor.
            if !Task.isCancelled { self?.task = nil }
        }
    }

    func tick(dt: Double) {
        guard gain != target else { return }
        let step = rate * Float(dt)
        // Snap within a step, plus rounding slack, so whole steps land on the target.
        gain = abs(target - gain) <= step * 1.001 ? target : gain + (target > gain ? step : -step)
        apply(gain)
    }
}

/// What the game keeps quiet: everything while the app is out of sight, and the workshops while the
/// game is paused. Both sit on top of the player's volumes and mute.
/// Spec: `audio-playback` / Silent while the app is out of sight; A paused game quietens its work.
@MainActor
final class QuietWhenAway {
    /// What of a Mac window decides whether the game is on screen.
    struct Window {
        let isVisible: Bool
        let isMiniaturized: Bool
    }

    static let returnSeconds = 0.5
    /// Short, so it ends before the system suspends the app.
    static let leaveSeconds = 0.1
    /// How long silence renders before the engine pauses: several output buffers.
    static let silenceSeconds = 0.05
    static let pauseSeconds = 0.5

    let returnFade: GainGlide
    let workFade: GainGlide
    private let engine: AudioEngine
    private var observers: [NSObjectProtocol] = []
    private var isInSight = true
    /// The fade out and pause, while they run.
    private var leaving: Task<Void, Never>?

    init(engine: AudioEngine) {
        self.engine = engine
        returnFade = GainGlide(seconds: Self.returnSeconds) { [weak engine] in engine?.outputGain = $0 }
        workFade = GainGlide(seconds: Self.pauseSeconds) { [weak engine] in engine?.workGain = $0 }
    }

    /// Fades out and pauses the engine when the app goes out of sight; fades it back in on return.
    ///
    /// The mixer must have rendered silence before the pause. A volume set while the engine is
    /// paused only takes hold after its first buffer, which would click at the old volume.
    func setInSight(_ inSight: Bool) {
        guard inSight != isInSight else { return }
        isInSight = inSight
        leaving?.cancel()
        leaving = nil
        guard inSight else {
            leave()
            return
        }
        if engine.isSuspended {
            returnFade.jump(to: 0)
            engine.resume()
        }
        returnFade.glide(to: 1)
    }

    private func leave() {
        guard engine.isRunning else {
            engine.suspend()
            return
        }
        returnFade.glide(to: 0, over: Self.leaveSeconds)
        let finishLeaving = keepRunning()
        leaving = Task { [weak self] in
            defer { finishLeaving() }
            while !Task.isCancelled, let self, !returnFade.isSettled {
                try? await Task.sleep(for: .seconds(0.01))
            }
            try? await Task.sleep(for: .seconds(Self.silenceSeconds))
            guard !Task.isCancelled else { return }
            self?.engine.suspend()
            // The pause waits its turn on the node queue; the app stays awake until it has run.
            await self?.engine.nodes.settled()
        }
    }

    /// Asks iOS and tvOS not to suspend the app until the returned closure runs.
    private func keepRunning() -> @MainActor () -> Void {
        #if os(macOS)
        return {}
        #else
        let task = UIApplication.shared.beginBackgroundTask()
        return { UIApplication.shared.endBackgroundTask(task) }
        #endif
    }

    func setGamePaused(_ paused: Bool) {
        workFade.glide(to: paused ? 0 : 1)
    }

    /// Whether a Mac app is on screen. A window behind others, or not in front, still is.
    nonisolated static func isInSight(appHidden: Bool, windows: [Window]) -> Bool {
        !appHidden && windows.contains { $0.isVisible && !$0.isMiniaturized }
    }

    /// Follows the app in and out of sight. Calls, Siri and other apps' audio stay with
    /// `PlatformAudioSession`.
    func observe() {
        #if os(macOS)
        let names = [
            NSApplication.didHideNotification, NSApplication.didUnhideNotification,
            NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
            NSWindow.willCloseNotification, NSWindow.didBecomeMainNotification
        ]
        for name in names {
            on(name) { [weak self] in
                // A closing window is still visible while this posts.
                Task { @MainActor in self?.lookAtWindows() }
            }
        }
        #else
        on(UIApplication.didEnterBackgroundNotification) { [weak self] in self?.setInSight(false) }
        on(UIApplication.didBecomeActiveNotification) { [weak self] in self?.setInSight(true) }
        #endif
    }

    private func on(_ name: Notification.Name, _ body: @escaping @MainActor () -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated(body)
        })
    }

    #if os(macOS)
    private func lookAtWindows() {
        let windows = NSApp.windows.filter(\.canBecomeMain).map {
            Window(isVisible: $0.isVisible, isMiniaturized: $0.isMiniaturized)
        }
        setInSight(Self.isInSight(appHidden: NSApp.isHidden, windows: windows))
    }
    #endif
}
