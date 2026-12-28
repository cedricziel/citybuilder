import CityCore
import CityRender2D
import Foundation
import SwiftUI

/// Where the title camera looks and what time of day it shows, as a pure
/// function of the seconds since the title appeared. Spec:
/// `platform-shells` / Title screen shows the island.
struct TitleBackdropMotion: Sendable {
    /// One slow day (morning to evening) and one quick night, in seconds.
    static let dayDuration = 150.0
    static let nightDuration = 10.0
    static let lightCycle = dayDuration + nightDuration
    static let morning = 0.30
    static let evening = 0.82
    /// The time of day held under Reduce Motion: mid-morning.
    static let stillFraction = 0.45

    let center: Camera
    let reduceMotion: Bool

    /// A slow Lissajous drift, at most 3.9 tiles from the town center,
    /// with a faint zoom breath. Coprime periods keep it from looping soon.
    func camera(at elapsed: Double) -> Camera {
        guard !reduceMotion else { return center }
        let turn = 2 * Double.pi * elapsed
        return Camera(
            centerX: center.centerX + 3.0 * sin(turn / 97),
            centerY: center.centerY + 2.5 * sin(turn / 131),
            zoom: center.zoom * (1 + 0.04 * sin(turn / 157))
        )
    }

    /// A tick whose `TimeOfDay` follows the time-lapse. It only grows, so
    /// residents keep walking forward.
    func tickCount(at elapsed: Double) -> UInt64 {
        let ticksPerDay = Double(TimeOfDay.ticksPerDay)
        guard !reduceMotion else {
            return UInt64(((Self.stillFraction - TimeOfDay.startFraction) * ticksPerDay).rounded())
        }
        let time = max(elapsed, 0)
        let cycles = (time / Self.lightCycle).rounded(.down)
        let within = time.truncatingRemainder(dividingBy: Self.lightCycle)
        let daylight = Self.evening - Self.morning
        let progress = within < Self.dayDuration
            ? daylight * within / Self.dayDuration
            : daylight + (1 - daylight) * (within - Self.dayDuration) / Self.nightDuration
        // Tick 0 reads `TimeOfDay.startFraction`; shift so cycle 0 starts at morning.
        let morningTick = (Self.morning - TimeOfDay.startFraction + 1) * ticksPerDay
        return UInt64((morningTick + (cycles + progress) * ticksPerDay).rounded())
    }
}

/// How long the title's picture has run. It stands still while covered, so its camera and sky go on
/// from where they were.
@MainActor
final class TitleClock {
    private var origin: Date
    private var stopped: Date?

    init(now: Date = .now) {
        origin = now
    }

    func elapsed(at now: Date = .now) -> TimeInterval {
        (stopped ?? now).timeIntervalSince(origin)
    }

    func run(_ isRunning: Bool, at now: Date = .now) {
        if !isRunning {
            stopped = stopped ?? now
        } else if let stopped {
            origin += now.timeIntervalSince(stopped)
            self.stopped = nil
        }
    }
}

/// The starting island behind the title menu, drawn by the registered
/// world renderer with a drifting camera and a time-lapse sky. Without a
/// renderer (tests, previews) it is a warm gradient. `active` false pauses
/// the scene, so it stops drawing while a sheet covers the title and is
/// still there when the sheet closes into a game that is opening: loading
/// one keeps the main thread too busy to draw it anew.
struct TitleBackdrop: View {
    var active = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var snapshot: WorldSnapshot?
    @State private var clock = TitleClock()
    /// Set on the first chance to draw: a view that starts paused has no frame to show.
    @State private var isMounted = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.13, green: 0.19, blue: 0.27), Color(red: 0.52, green: 0.39, blue: 0.25)],
                startPoint: .top,
                endPoint: .bottom
            )
            if isMounted, let snapshot, let factory = SnapshotRendererRegistry.shared.factory {
                world(snapshot, factory: factory)
                    .environment(\.isMapPaused, !active)
                    .id(reduceMotion)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 1.2), value: isMounted)
        .onChange(of: active, initial: true) { _, active in clock.run(active) }
        .onChange(of: active && snapshot != nil, initial: true) { _, canDraw in
            if canDraw { isMounted = true }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard snapshot == nil, SnapshotRendererRegistry.shared.factory != nil else { return }
            snapshot = await Task.detached(priority: .utility) { Self.makeSnapshot() }.value
        }
    }

    private func world(_ snapshot: WorldSnapshot, factory: SnapshotRendererRegistry.Factory) -> some View {
        let motion = TitleBackdropMotion(center: snapshot.camera, reduceMotion: reduceMotion)
        return factory(
            {
                let elapsed = clock.elapsed()
                var frame = snapshot
                frame.camera = motion.camera(at: elapsed)
                frame.tickCount = motion.tickCount(at: elapsed)
                return frame
            },
            { _ in }, { _ in }, { _ in }, { _ in }, { nil }, { nil }, { false }, { nil }, { nil }, { false }, { nil }, { nil }
        )
        // The drifting camera must not move what the game's sound hears.
        .environment(\.reportsMapCamera, false)
    }

    // The default island with finished houses, under the new-game camera
    // (on the town center), zoomed in a little, without warning markers.
    // It reuses the art-review town from `UITestSeed`, so a change to that
    // seed changes the title too; the seed's test stock never shows, since
    // the title never ticks the world. Generating it ticks the sim, so
    // callers keep it off the main thread.
    // Apple TV fills a 1920-point screen, so it zooms closer to keep the town legible.
    #if os(tvOS)
    static let titleZoom = 2.0
    #else
    static let titleZoom = 1.2
    #endif

    nonisolated static func makeSnapshot() -> WorldSnapshot {
        var world = UITestSeed.townWorld(houses: 6)
        world.camera.setZoom(titleZoom)
        // A title card shows no road-access warnings.
        var snapshot = world.snapshot()
        snapshot.roadDisconnectedBuildings = []
        return snapshot
    }
}
