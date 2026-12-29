import CityCore
import CoreGraphics
import SwiftUI
import Testing
@testable import CityUI

// The arrows move with the ghost, so a second tap on the same spot used to
// land beside them and throw the ghost onto the tile under the finger.

private let size = CGSize(width: 402, height: 874)
private let insets = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)

/// What the overlay holds and draws, without the views.
@MainActor
private struct Overlay {
    let session = GameSession(world: World.fixtureWithTerrain(width: 40, height: 40, fill: .grass, seed: 1))
    var hold = ArrowHold()

    init(at tile: TileCoordinate = TileCoordinate(x: 20, y: 20)) {
        session.world.camera = Camera(centerX: 20, centerY: 20, zoom: 1)
        session.beginPendingPlacement(kind: .house, at: tile)
    }

    var anchor: TileCoordinate? {
        session.pendingPlacement?.anchor
    }

    var ghost: CGPoint {
        PlacementHUDLayout.viewPoint(forTile: anchor!, camera: session.world.camera, viewSize: size)
    }

    func controls(reason: CGSize? = nil) -> PlacementHUDLayout.Controls {
        let center = hold.center(for: anchor!, camera: session.world.camera, viewSize: size, ghostAt: ghost)
        return PlacementHUDLayout.controls(center: center, viewSize: size, insets: insets, reasonSize: reason)
    }

    var arrow: CGPoint {
        controls().arrows[.se]!
    }

    mutating func tapArrow() {
        let center = hold.center(for: anchor!, camera: session.world.camera, viewSize: size, ghostAt: ghost)
        hold.nudge(.se, on: session.placementHUD!, at: center, camera: session.world.camera, viewSize: size)
    }
}

@Test("five quick taps on one spot move the ghost five tiles, and none reaches the map")
@MainActor
func fiveQuickTapsOnOneSpotMoveTheGhostFiveTiles() {
    var overlay = Overlay()
    let finger = overlay.arrow
    for _ in 0 ..< 5 {
        #expect(overlay.arrow == finger)
        #expect(PlacementHUDLayout.guardedArrows(Array(overlay.controls().arrows.values)).contains { $0.contains(finger) })
        overlay.tapArrow()
    }
    #expect(overlay.anchor == TileCoordinate(x: 25, y: 20))
}

@Test("a tap just off an arrow does not reach the map, one clearly beside it does")
func aTapClearlyBesideAnArrowReachesTheMap() {
    let area = PlacementHUDLayout.guardedArrows([CGPoint(x: 100, y: 100)])
    // The arrow reaches 22 points from its middle.
    #expect(area.contains { $0.contains(CGPoint(x: 100 + 25, y: 100)) })
    #expect(!area.contains { $0.contains(CGPoint(x: 100 + 30, y: 100)) })
    #expect(!area.contains { $0.contains(CGPoint(x: 100, y: 100 - 30)) })
}

@Test("a tap within 12 points of the checkmark or cancel does not reach the map")
func aTapBesideConfirmOrCancelDoesNotReachTheMap() {
    let area = PlacementHUDLayout.guarded([CGPoint(x: 100, y: 100)])
    #expect(area.contains { $0.contains(CGPoint(x: 100 + 33, y: 100)) })
    #expect(!area.contains { $0.contains(CGPoint(x: 100 + 35, y: 100)) })
}

@Test("the controls move to the ghost once the hold lapses")
@MainActor
func theControlsMoveToTheGhostOnceTheHoldLapses() {
    var overlay = Overlay()
    let before = overlay.arrow
    overlay.tapArrow()
    #expect(overlay.arrow == before)
    overlay.hold.lapse(fingerDown: false)
    #expect(overlay.arrow == CGPoint(x: before.x + 32, y: before.y + 16))
}

@Test("nothing slides under a finger that is down when the hold would lapse")
@MainActor
func nothingSlidesUnderAFingerThatIsDown() {
    var overlay = Overlay()
    let before = overlay.controls().row
    overlay.tapArrow()
    overlay.hold.lapse(fingerDown: true)
    #expect(overlay.controls().row == before)
}

@Test("a map tap, a pan and a zoom each move the controls at once", arguments: ["tap", "pan", "zoom"])
@MainActor
func aMapTapAPanAndAZoomMoveTheControlsAtOnce(change: String) {
    var overlay = Overlay()
    overlay.tapArrow()
    switch change {
    case "tap": overlay.session.handleTap(at: TileCoordinate(x: 18, y: 19))
    case "pan": overlay.session.handlePanDelta(deltaX: 20, deltaY: 0)
    default: overlay.session.world.camera.zoom = 2
    }
    let fresh = PlacementHUDLayout.controls(center: overlay.ghost, viewSize: size, insets: insets, reasonSize: nil)
    #expect(overlay.controls().arrows == fresh.arrows)
}

@Test("a camera move the game makes itself keeps the arrows where they are")
@MainActor
func aCameraMoveTheGameMakesKeepsTheArrowsWhereTheyAre() {
    var overlay = Overlay()
    let before = overlay.arrow
    overlay.tapArrow()
    let camera = overlay.session.world.camera
    overlay.session.world.camera.centerY += 1
    overlay.hold.follow(from: camera, to: overlay.session.world.camera, viewSize: size)
    #expect(overlay.arrow == before)
}

@Test("a refusal reason appearing at the bottom edge does not move the arrows")
@MainActor
func aReasonAppearingAtTheBottomEdgeDoesNotMoveTheArrows() {
    let overlay = Overlay(at: TileCoordinate(x: 38, y: 38))
    let reason = CGSize(width: PlacementHUDLayout.reasonMaxWidth, height: 40)
    #expect(overlay.controls(reason: reason).arrows == overlay.controls().arrows)
}
