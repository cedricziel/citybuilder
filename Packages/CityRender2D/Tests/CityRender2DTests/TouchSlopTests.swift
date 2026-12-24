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
    /// Fingers reported as they landed, kept apart from what they went on to do.
    private(set) var touchDowns = 0
    private let first = Finger()
    private let second = Finger()
    private let start: CGPoint
    /// The fingers on the map, so a landing finger knows whether it is alone, as UIKit reports it.
    private var onMap: Set<ObjectIdentifier> = []

    static let startTile = TileCoordinate(x: 2, y: 3)

    init() {
        scene.dataSource = Source(World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1).snapshot())
        // Just inside the tile's right corner, so a wobble of a few points leaves the tile.
        let center = IsoMath.screenPoint(forTile: Self.startTile)
        start = CGPoint(x: center.x + IsoMath.tileWidth / 2 - 1, y: center.y)
        scene.intentSink = { [unowned self] intent in
            if intent == .touchDown {
                touchDowns += 1
            } else {
                intents.append(intent)
            }
        }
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
        scene.touchBegan(finger.id, at: location(dx), inView: view(dx), isOnlyTouch: onMap.isEmpty)
        onMap.insert(finger.id)
    }

    /// Both fingers land in one event, so neither is alone.
    func downTogether() {
        for finger in [first, second] {
            scene.touchBegan(finger.id, at: location(0), inView: view(0), isOnlyTouch: false)
            onMap.insert(finger.id)
        }
    }

    func move(second isSecond: Bool = false, to dx: CGFloat) {
        scene.touchMoved((isSecond ? second : first).id, at: location(dx), inView: view(dx))
    }

    func up(second isSecond: Bool = false, at dx: CGFloat = 0) {
        let finger = isSecond ? second : first
        scene.touchEnded(finger.id, at: location(dx), inView: view(dx))
        onMap.remove(finger.id)
    }

    /// The system takes a finger, as when a pinch or pan is recognised.
    func cancel(second isSecond: Bool = false) {
        let finger = isSecond ? second : first
        scene.touchCancelled(finger.id)
        onMap.remove(finger.id)
    }

    var taps: [TileCoordinate] {
        intents.compactMap { if case let .tapTile(tile) = $0 { tile } else { nil } }
    }

    var painted: [TileCoordinate] {
        intents.compactMap { if case let .dragTile(tile) = $0 { tile } else { nil } }
    }

    /// One entry per drag that ended: whether the finger lifted.
    var dragEnds: [Bool] {
        intents.compactMap { if case let .dragEnded(completed) = $0 { completed } else { nil } }
    }
}

@MainActor
@Test("A finger is reported as it lands, before it moves or lifts")
func fingerLandingIsReported() {
    let harness = Harness()
    harness.down()
    #expect(harness.touchDowns == 1)
    #expect(harness.intents.isEmpty)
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

/// What the fingers do once both are down; each ends with the map clear.
private enum AfterTheSecondFinger: CaseIterable {
    case secondLiftsFirst, firstLiftsFirst, firstMovesOnAlone, firstLandsAgain, secondLandsAgain, bothAreTaken

    @MainActor
    func play(on harness: Harness, from dx: CGFloat) {
        switch self {
        case .secondLiftsFirst:
            harness.up(second: true, at: 60)
            harness.up(at: dx)
        case .firstLiftsFirst:
            harness.up(at: dx)
            harness.up(second: true, at: 60)
        case .firstMovesOnAlone:
            harness.up(second: true, at: 60)
            harness.move(to: dx + 40)
            harness.up(at: dx + 40)
        case .firstLandsAgain:
            harness.up(at: dx)
            harness.down(at: dx)
            harness.up(second: true, at: 60)
            harness.up(at: dx)
        case .secondLandsAgain:
            harness.up(second: true, at: 60)
            harness.down(second: true, at: 60)
            harness.up(second: true, at: 60)
            harness.up(at: dx)
        case .bothAreTaken:
            harness.cancel()
            harness.cancel(second: true)
        }
    }
}

/// Distances are multiples of the slop, so the rule is tested whatever it is set to.
@Test(
    "a second finger rules out a tap until every finger has lifted",
    arguments: [0, 0.3, 0.99, 3] as [CGFloat],
    AfterTheSecondFinger.allCases
)
@MainActor
private func secondFingerRulesOutATap(slops: CGFloat, then ending: AfterTheSecondFinger) {
    let moved = slops * IsoWorldScene.touchSlop
    let harness = Harness()
    harness.down()
    harness.move(to: moved)
    harness.down(second: true, at: 60)
    let painted = harness.painted
    harness.move(second: true, to: 90)
    ending.play(on: harness, from: moved)
    #expect(harness.taps.isEmpty)
    #expect(harness.painted == painted)

    harness.down()
    harness.up()
    #expect(harness.taps == [Harness.startTile], "the next gesture taps again")
}

@Test("fingers that land together never tap", arguments: [true, false])
@MainActor
func fingersLandingTogetherNeverTap(secondLiftsFirst: Bool) {
    let harness = Harness()
    harness.downTogether()
    harness.up(second: secondLiftsFirst)
    harness.up(second: !secondLiftsFirst)
    #expect(harness.intents.isEmpty)
}

@Test(
    "the end of a pan never taps",
    arguments: [1, 1.2, 8] as [CGFloat], [true, false]
)
@MainActor
func endOfAPanNeverTaps(slops: CGFloat, systemTakesTheTouch: Bool) {
    let harness = Harness()
    harness.down()
    harness.move(to: slops * IsoWorldScene.touchSlop)
    harness.move(to: 0)
    if systemTakesTheTouch {
        harness.cancel()
    } else {
        harness.up()
    }
    #expect(harness.taps.isEmpty)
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

@Test("scenario: a lifted finger ends its drag once, after the last tile")
@MainActor
func aLiftedFingerEndsItsDragOnce() {
    let harness = Harness()
    harness.down()
    harness.move(to: 80)
    harness.up(at: 120)
    #expect(harness.dragEnds == [true])
    #expect(harness.intents.last == .dragEnded(completed: true))
}

@Test("scenario: a drag that a second finger or the system takes away ends cancelled", arguments: [true, false])
@MainActor
func aDragTakenAwayEndsCancelled(bySecondFinger: Bool) {
    let harness = Harness()
    harness.down()
    harness.move(to: 80)
    if bySecondFinger { harness.down(second: true) } else { harness.cancel() }
    harness.up(at: 120)
    #expect(harness.dragEnds == [false])
}

@Test("a tap ends no drag")
@MainActor
func aTapEndsNoDrag() {
    let harness = Harness()
    harness.down()
    harness.up()
    harness.down()
    harness.cancel()
    #expect(harness.dragEnds.isEmpty)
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
