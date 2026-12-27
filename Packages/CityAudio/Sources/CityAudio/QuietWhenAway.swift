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

    private var gain: Float = 1
    private var target: Float = 1
    private var task: Task<Void, Never>?
    /// The gain's change per second, over the whole range.
    private let rate: Float
    private let apply: (Float) -> Void

    init(seconds: Double, apply: @escaping (Float) -> Void) {
        rate = Float(1 / seconds)
        self.apply = apply
    }

    func jump(to value: Float) {
        task?.cancel()
        task = nil
        gain = value
        target = value
        apply(value)
    }

    func glide(to value: Float) {
        target = value
        guard task == nil, gain != target else { return }
        task = Task { [weak self] in
            while !Task.isCancelled, let self, gain != target {
                try? await Task.sleep(for: .seconds(Self.step))
                tick(dt: Self.step)
            }
            self?.task = nil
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
    static let pauseSeconds = 0.5

    let returnFade: GainGlide
    let workFade: GainGlide
    private let engine: AudioEngine
    private var observers: [NSObjectProtocol] = []

    init(engine: AudioEngine) {
        self.engine = engine
        returnFade = GainGlide(seconds: Self.returnSeconds) { [weak engine] in engine?.outputGain = $0 }
        workFade = GainGlide(seconds: Self.pauseSeconds) { [weak engine] in engine?.workGain = $0 }
    }

    /// Stops the engine when the app goes out of sight; fades it back in on return, if it was on.
    func setInSight(_ inSight: Bool) {
        guard inSight == engine.isSuspended else { return }
        if !inSight {
            engine.suspend()
            return
        }
        returnFade.jump(to: 0)
        engine.resume()
        returnFade.glide(to: 1)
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
