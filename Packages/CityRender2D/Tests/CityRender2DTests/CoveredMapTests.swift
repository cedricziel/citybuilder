#if os(macOS)
import AppKit
import CityCore
import SpriteKit
import SwiftUI
import Testing
@testable import CityRender2D

/// What a hosted map was asked and told.
@MainActor
private final class MapCalls {
    /// Snapshot requests: one for every update the map runs.
    var updates = 0
    var isDrawn = false
}

@MainActor
@Observable
private final class Cover {
    var isOn: Bool

    init(isOn: Bool) {
        self.isOn = isOn
    }
}

private struct CoveredMap: View {
    let cover: Cover
    let calls: MapCalls
    let map: IsoWorldView

    var body: some View {
        let report: @MainActor () -> Void = { calls.isDrawn = true }
        return map
            .environment(\.isMapPaused, cover.isOn)
            .environment(\.onMapDrawn, report)
    }
}

/// A real map in a real window, so SpriteKit runs its frame loop.
@MainActor
private struct HostedMap {
    let calls: MapCalls
    let cover: Cover
    let window: NSWindow

    init(covered: Bool) {
        _ = NSApplication.shared
        let snapshot = World.newGame(layout: .singleIsland, seed: 0).snapshot()
        let calls = MapCalls()
        self.calls = calls
        cover = Cover(isOn: covered)
        let map = IsoWorldView(snapshotProvider: {
            calls.updates += 1
            return snapshot
        })
        window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 320, height: 240), styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: CoveredMap(cover: cover, calls: calls, map: map))
        window.orderFrontRegardless()
    }

    func close() {
        window.contentView = nil
        window.close()
    }

    /// SwiftUI adds the view some time after the window has its content.
    func spriteView() async throws -> SKView {
        var found: SKView?
        try await waitUntil {
            found = window.contentView.flatMap { Self.spriteView(in: $0) }
            return found?.scene != nil
        }
        return try #require(found)
    }

    private static func spriteView(in view: NSView) -> SKView? {
        if let found = view as? SKView { return found }
        for child in view.subviews {
            if let found = spriteView(in: child) { return found }
        }
        return nil
    }

    /// How many updates the map runs in one second.
    func updatesInASecond() async throws -> Int {
        let before = calls.updates
        try await Task.sleep(for: .seconds(1))
        return calls.updates - before
    }

    /// Returns when `condition` holds, or after a minute, for the caller's `#expect` to report.
    func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = Date.now.addingTimeInterval(60)
        while !condition(), Date.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}

@MainActor
private func state(of view: SKView) -> Comment {
    "view paused: \(view.isPaused), scene paused: \(view.scene?.isPaused == true)"
}

/// Read ahead of `#expect`, which would otherwise print the whole scene when it fails.
@MainActor
private func isStopped(_ view: SKView) -> Bool {
    view.isPaused
}

@MainActor
@Suite(.serialized)
struct CoveredMapTests {
    @Test("scenario: a covered map stops updating and drawing, and goes on afterwards")
    func coveredMapStops() async throws {
        let hosted = HostedMap(covered: false)
        defer { hosted.close() }
        let view = try await hosted.spriteView()
        try await hosted.waitUntil { hosted.calls.updates > 5 }
        #expect(hosted.calls.updates > 5, "the map runs: \(state(of: view))")

        hosted.cover.isOn = true
        try await hosted.waitUntil { view.isPaused }
        let stopped = isStopped(view)
        #expect(stopped, state(of: view))
        let covered = try await hosted.updatesInASecond()
        #expect(covered == 0, state(of: view))

        // As SpriteKit does when the app comes back to the front.
        view.isPaused = false
        try await hosted.waitUntil { view.isPaused }
        let stoppedAgain = isStopped(view)
        #expect(stoppedAgain, "stops again: \(state(of: view))")

        hosted.cover.isOn = false
        let before = hosted.calls.updates
        try await hosted.waitUntil { hosted.calls.updates > before + 5 }
        #expect(hosted.calls.updates > before + 5, "goes on: \(state(of: view))")
    }

    /// Without that frame the map keeps its old size in the middle of the larger window (#900).
    @Test("scenario: a covered map draws one frame at a new size, and stops again")
    func coveredMapFollowsTheWindow() async throws {
        let hosted = HostedMap(covered: true)
        defer { hosted.close() }
        let view = try await hosted.spriteView()
        try await hosted.waitUntil { hosted.calls.isDrawn && view.isPaused }

        for size in [CGSize(width: 640, height: 480), CGSize(width: 400, height: 300)] {
            let before = hosted.calls.updates
            hosted.window.setContentSize(size)
            try await hosted.waitUntil { hosted.calls.updates > before && view.isPaused }
            #expect(hosted.calls.updates > before, "draws at \(size): \(state(of: view))")
            let sceneSize = view.scene?.size
            #expect(sceneSize == size)

            let after = try await hosted.updatesInASecond()
            #expect(after == 0, "stops again: \(state(of: view))")
            #expect(hosted.calls.updates - before <= 2, "one frame for a new size, not a run of them")
        }
    }

    @Test("scenario: a map covered from the start is drawn before it stops")
    func coveredFromTheStartIsDrawn() async throws {
        let hosted = HostedMap(covered: true)
        defer { hosted.close() }
        let view = try await hosted.spriteView()

        try await hosted.waitUntil { hosted.calls.isDrawn && view.isPaused }
        let drawn = hosted.calls.isDrawn
        let stopped = isStopped(view)
        #expect(drawn, state(of: view))
        #expect(stopped, state(of: view))
        let covered = try await hosted.updatesInASecond()
        #expect(covered == 0, state(of: view))
    }
}
#endif
