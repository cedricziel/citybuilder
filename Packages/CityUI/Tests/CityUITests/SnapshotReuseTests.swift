import CoreGraphics
import Observation
import Testing
@testable import CityCore
@testable import CityUI

/// One snapshot per change of the world, not one per frame and tick.
private let tile = TileCoordinate(x: 3, y: 3)

@MainActor
private func town(events: AudioEventConsumer? = nil, snapshots: AudioSnapshotConsumer? = nil) -> GameSession {
    GameSession(
        world: World.fixtureWithTerrain(width: 16, height: 16, fill: .grass, seed: 1),
        audioEventConsumer: events,
        audioSnapshotConsumer: snapshots
    )
}

@MainActor
@Test("Frames share one snapshot until the world changes")
func framesShareASnapshot() {
    let session = town()
    _ = session.frameSnapshot(at: 0)
    let taken = session.snapshotsTaken
    for frame in 1 ... 5 {
        _ = session.frameSnapshot(at: Double(frame) / 60)
    }
    #expect(session.snapshotsTaken == taken)
}

struct WorldChange: CustomTestStringConvertible, Sendable {
    let testDescription: String
    /// Snapshots the change costs: none when only the camera moved.
    let snapshots: Int
    let apply: @MainActor @Sendable (GameSession) -> Void

    init(_ description: String, snapshots: Int = 1, _ apply: @escaping @MainActor @Sendable (GameSession) -> Void) {
        testDescription = description
        self.snapshots = snapshots
        self.apply = apply
    }

    static let all = [
        WorldChange("a pan", snapshots: 0) { $0.handlePanDelta(deltaX: 40, deltaY: 10) },
        WorldChange("a pan past the map's edge", snapshots: 0) { $0.handlePanDelta(deltaX: 9000, deltaY: 0) },
        WorldChange("a Mac scroll zoom", snapshots: 0) { $0.zoom(by: 1.5, aroundScreenOffset: CGSize(width: 50, height: 20)) },
        WorldChange("a remote step", snapshots: 0) { $0.stepCamera(.right) },
        WorldChange("a remote zoom", snapshots: 0) { $0.zoomIn() },
        WorldChange("a zoom level step", snapshots: 0) { $0.cycleZoomLevel() },
        WorldChange("a minimap jump", snapshots: 0) { $0.centerCamera(onX: 2, y: 2, animated: false) },
        WorldChange("a camera written directly") { $0.world.camera.multiplyZoom(by: 1.5) },
        WorldChange("a road tap") { session in
            session.selectTool(.place(.road))
            session.handleTap(at: tile)
        },
        WorldChange("a queued command") { $0.enqueue(.place(.road, at: tile)) },
        WorldChange("another town") { $0.world = World.fixtureWithTerrain(width: 8, height: 8, fill: .water, seed: 2) }
    ]
}

@MainActor
@Test("A change shows on the next frame, also while paused", arguments: WorldChange.all)
func changeShowsAtOnce(change: WorldChange) {
    let session = town()
    session.isPaused = true
    _ = session.frameSnapshot(at: 0)
    let taken = session.snapshotsTaken
    change.apply(session)
    #expect(session.frameSnapshot(at: 1) == session.world.snapshot())
    #expect(session.snapshotsTaken == taken + change.snapshots)
}

@MainActor
@Test("A pan takes no snapshot, and every frame of it shows the camera where it is")
func panKeepsTheSnapshot() {
    let session = town()
    _ = session.frameSnapshot(at: 0)
    let taken = session.snapshotsTaken
    for move in 1 ... 30 {
        session.handlePanDelta(deltaX: -8, deltaY: 4)
        #expect(session.frameSnapshot(at: Double(move) / 60).camera == session.world.camera)
    }
    #expect(session.snapshotsTaken == taken)
}

@MainActor
@Test("Each frame of a camera glide shows where it has got to")
func glideShowsOnEveryFrame() {
    let session = town()
    session.beginCameraGlide(toX: 2, y: 2, now: 0, over: 1)
    let underWay = session.frameSnapshot(at: 0.5).camera
    let arrived = session.frameSnapshot(at: 2).camera
    #expect(underWay.centerX < 8 && underWay.centerX > 2)
    #expect(arrived.centerX == 2 && arrived.centerY == 2)
}

@MainActor
@Test("A tick takes one snapshot, shared by the HUD, the audio and the next frames")
func tickTakesOneSnapshot() {
    var heard: [WorldSnapshot] = []
    let session = town(snapshots: { heard.append($0) })
    let taken = session.snapshotsTaken
    session.step()
    let frame = session.frameSnapshot(at: 0)
    #expect(session.snapshotsTaken == taken + 1)
    #expect(heard == [session.world.snapshot()] && frame == heard.first)
}

@MainActor
@Test("scenario: Triple speed takes one snapshot a firing")
func fastSpeedTakesOneSnapshot() {
    var log: [String] = []
    var events: [WorldEvent] = []
    let session = town(
        events: { events += $0; log.append("events") },
        snapshots: { log.append("snapshot \($0.tickCount)") }
    )
    // Placed on the first tick, built on a later one.
    session.enqueue(.place(.lumberjackHut, at: tile))
    session.world.testMaterialCredits = [.wood: 100, .planks: 100]
    var expected = session.world
    let expectedEvents = (0 ..< 30).flatMap { _ in expected.tick().events }
    session.speed = .triple
    let taken = session.snapshotsTaken
    for _ in 0 ..< 10 {
        session.timerFired()
    }
    #expect(session.world == expected)
    #expect(events == expectedEvents)
    #expect(session.snapshotsTaken == taken + 10)
    #expect(Array(log.prefix(4)) == ["snapshot 3", "events", "snapshot 6", "events"])
}

@MainActor
@Test("A paused firing takes no snapshot and tells nobody")
func pausedFiringIsSilent() {
    var calls = 0
    let session = town(events: { _ in calls += 1 }, snapshots: { _ in calls += 1 })
    session.isPaused = true
    let taken = session.snapshotsTaken
    session.timerFired()
    #expect(calls == 0 && session.snapshotsTaken == taken)
}

@MainActor
@Test("Selecting shows at once from the snapshot already taken")
func selectingNeedsNoSnapshot() {
    let session = town()
    session.enqueue(.place(.road, at: tile))
    session.step()
    session.isPaused = true
    #expect(session.inspector.bullets.isEmpty)
    let taken = session.snapshotsTaken
    session.handleTap(at: tile)
    #expect(!session.inspector.bullets.isEmpty)
    #expect(session.snapshotsTaken == taken)
}

private final class Flag: @unchecked Sendable {
    var isSet = false
}

@MainActor
@Test("A view that read a reused snapshot still hears of the next change")
func reusedSnapshotIsObserved() {
    let session = town()
    _ = session.snapshot
    let changed = Flag()
    withObservationTracking {
        _ = session.snapshot
    } onChange: {
        changed.isSet = true
    }
    session.world.camera.multiplyZoom(by: 2)
    #expect(changed.isSet)
}
