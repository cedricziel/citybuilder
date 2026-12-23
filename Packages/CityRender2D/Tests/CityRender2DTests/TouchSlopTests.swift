import CityCore
import Foundation
import SpriteKit
import Testing
@testable import CityRender2D

// Scenarios from openspec/specs/rendering-2_5d, "Touches within the slop are taps" and
// "Long-press begins only while inspecting". The UIKit overrides only forward to these
// calls, so the rules are tested without a live view.

private final class Source: IsoWorldDataSource {
    let snapshot: WorldSnapshot
    init(_ snapshot: WorldSnapshot) {
        self.snapshot = snapshot
    }

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }
}

private final class Finger {
    var id: ObjectIdentifier {
        ObjectIdentifier(self)
    }
}

/// A scene zoomed to half, so a screen point is two scene points.
@MainActor
private final class Harness {
    let scene = IsoWorldScene()
    private(set) var intents: [Intent] = []
    private let first = Finger()
    private let second = Finger()
    private let start: CGPoint

    static let startTile = TileCoordinate(x: 2, y: 3)

    init() {
        scene.dataSource = Source(World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1).snapshot())
        // Just inside the tile's right corner, so a wobble of a few points leaves the tile.
        let center = IsoMath.screenPoint(forTile: Self.startTile)
        start = CGPoint(x: center.x + IsoMath.tileWidth / 2 - 1, y: center.y)
        scene.intentSink = { [unowned self] in intents.append($0) }
    }

    /// The scene point under a finger `dx` screen points right of where the first one landed.
    private func location(_ dx: CGFloat) -> CGPoint {
        CGPoint(x: start.x + dx * 2, y: start.y)
    }

    private func view(_ dx: CGFloat) -> CGPoint {
        CGPoint(x: 100 + dx, y: 200)
    }

    func down(second isSecond: Bool = false, at dx: CGFloat = 0) {
        let finger = isSecond ? second : first
        scene.touchBegan(finger.id, at: location(dx), inView: view(dx), isOnlyTouch: !isSecond)
    }

    func move(second isSecond: Bool = false, to dx: CGFloat) {
        scene.touchMoved((isSecond ? second : first).id, at: location(dx), inView: view(dx))
    }

    func up(second isSecond: Bool = false, at dx: CGFloat = 0) {
        scene.touchEnded((isSecond ? second : first).id, at: location(dx), inView: view(dx))
    }

    func cancel() {
        scene.touchCancelled(first.id)
    }

    var taps: [TileCoordinate] {
        intents.compactMap { if case let .tapTile(tile) = $0 { tile } else { nil } }
    }

    var painted: [TileCoordinate] {
        intents.compactMap { if case let .dragTile(tile) = $0 { tile } else { nil } }
    }
}

@Test("a wobble under the slop is a tap at the touch-down point", arguments: [CGFloat(1), 3, 8, 9.9])
@MainActor
func wobbleUnderSlopIsATapAtTouchDown(wobble: CGFloat) {
    let harness = Harness()
    harness.down()
    harness.move(to: wobble)
    harness.up(at: wobble)
    #expect(harness.intents == [.tapTile(Harness.startTile)])
}

@Test("movement past the slop drags from the touch-down tile and sends no tap", arguments: [CGFloat(10), 12, 80])
@MainActor
func movementPastSlopDragsFromTouchDownTile(distance: CGFloat) {
    let harness = Harness()
    harness.down()
    harness.move(to: 4)
    harness.move(to: distance)
    harness.up(at: distance)
    #expect(harness.painted.first == Harness.startTile)
    #expect(harness.painted.count > 1)
    #expect(harness.taps.isEmpty)
}

@Test("a drag that returns to where it started is still a drag")
@MainActor
func dragReturningToStartIsStillADrag() {
    let harness = Harness()
    harness.down()
    harness.move(to: 40)
    harness.move(to: 1)
    harness.up(at: 1)
    #expect(harness.taps.isEmpty)
}

@Test("a release past the slop with no movement reported is not a tap")
@MainActor
func releasePastSlopWithoutMovementIsNotATap() {
    let harness = Harness()
    harness.down()
    harness.up(at: 40)
    #expect(harness.taps.isEmpty)
}

@Test("a second finger voids the touch, whichever finger lifts first", arguments: [true, false])
@MainActor
func secondFingerVoidsTheTouch(secondLiftsFirst: Bool) {
    let harness = Harness()
    harness.down()
    harness.move(to: 3)
    harness.down(second: true, at: 60)
    harness.move(to: 60)
    harness.move(second: true, to: 90)
    harness.up(second: secondLiftsFirst, at: 60)
    harness.up(second: !secondLiftsFirst, at: 60)
    #expect(harness.intents.isEmpty)
}

@Test("a second finger stops a drag that had begun")
@MainActor
func secondFingerStopsADrag() {
    let harness = Harness()
    harness.down()
    harness.move(to: 40)
    let painted = harness.painted
    harness.down(second: true, at: 60)
    harness.move(to: 120)
    harness.up(at: 120)
    #expect(harness.painted == painted)
    #expect(harness.taps.isEmpty)
}

@Test("a cancelled touch sends nothing, and the next tap works")
@MainActor
func cancelledTouchSendsNothing() {
    let harness = Harness()
    harness.down()
    harness.move(to: 3)
    harness.cancel()
    harness.up(at: 3)
    #expect(harness.intents.isEmpty)
    harness.down()
    harness.up()
    #expect(harness.intents == [.tapTile(Harness.startTile)])
}

@Test("long-press begins only while inspecting")
@MainActor
func longPressBeginsOnlyWhileInspecting() {
    let scene = IsoWorldScene()
    #expect(!scene.allowsLongPress)
    scene.inspectingProvider = { true }
    #expect(scene.allowsLongPress)
    scene.inspectingProvider = { false }
    #expect(!scene.allowsLongPress)
}
