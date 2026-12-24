import CityCore
import CoreGraphics
import SwiftUI
import Testing
@testable import CityUI

// Beside the iPhone's placement bar a nudge can pan the map. The arrows stay
// under the finger through that pan.

@Test("repeat taps in one spot keep nudging after the map makes way for the bar", arguments: [false, true])
@MainActor
func repeatTapsKeepNudgingAfterTheMapMakesWayForTheBar(animated: Bool) throws {
    let size = CGSize(width: 402, height: 874)
    let screen = HUDScreen(
        size: size, insets: EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0),
        layout: HUDLayout.make(size: size, idiom: .phone)
    )
    let session = GameSession(world: World.fixtureWithTerrain(width: 60, height: 60, fill: .grass, seed: 1))
    session.world.camera = Camera(centerX: 30, centerY: 30, zoom: 1)
    session.hud.placementBarHeight = 108
    session.beginPendingPlacement(kind: .house, at: TileCoordinate(x: 36, y: 36))
    session.keepGhostClearOfBar(on: screen, animated: false)
    var hold = ArrowHold()

    func draw() -> (center: CGPoint, arrow: CGPoint) {
        let ghost = PlacementHUDLayout.viewPoint(
            forTile: session.pendingPlacement!.anchor, camera: session.world.camera, viewSize: size
        )
        let center = hold.center(for: session.pendingPlacement!.anchor, camera: session.settledCamera, viewSize: size, ghostAt: ghost)
        let controls = PlacementHUDLayout.controls(
            center: center, viewSize: size,
            insets: PlacementBarLayout.arrowInsets(
                on: screen, showsMinimap: false, bar: PlacementBarLayout.frame(on: screen, height: 108), centerX: center.x
            ),
            reasonSize: nil, showsActionRow: false
        )
        return (center, controls.arrows[.se]!)
    }

    let finger = draw().arrow
    let cameraBefore = session.world.camera
    let start = try #require(session.pendingPlacement?.anchor)
    for tap in 1 ... 5 {
        #expect(draw().arrow == finger, "tap \(tap)")
        try hold.nudge(.se, on: #require(session.placementHUD), at: draw().center, camera: session.settledCamera, viewSize: size)
        let before = session.settledCamera
        session.keepGhostClearOfBar(on: screen, animated: animated)
        hold.follow(from: before, to: session.settledCamera, viewSize: size)
        #expect(draw().arrow == finger, "after tap \(tap), map moving")
        session.stepCameraGlide(now: .greatestFiniteMagnitude)
        #expect(draw().arrow == finger, "after tap \(tap), map at rest")
    }
    #expect(session.world.camera != cameraBefore)
    #expect(session.pendingPlacement?.anchor == TileCoordinate(x: start.x + 5, y: start.y))
}

private struct TappedOnce {
    var hold: ArrowHold
    let camera: Camera
    let ghost: TileCoordinate
}

/// A hold after one arrow tap in the middle of a screen of `size`.
@MainActor
private func tappedOnce(on size: CGSize) throws -> TappedOnce {
    let session = GameSession(world: World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1))
    session.world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    session.beginPendingPlacement(kind: .house, at: TileCoordinate(x: 12, y: 12))
    var hold = ArrowHold()
    let hud = try #require(session.placementHUD)
    let held = CGPoint(x: size.width / 2, y: size.height / 2)
    hold.nudge(.se, on: hud, at: held, camera: session.world.camera, viewSize: size)
    let ghost = try #require(session.pendingPlacement?.anchor)
    return TappedOnce(hold: hold, camera: session.world.camera, ghost: ghost)
}

@Test("turning the phone ends the hold, and turning back does not revive it")
@MainActor
func turningThePhoneEndsTheHold() throws {
    let portrait = CGSize(width: 375, height: 667), landscape = CGSize(width: 667, height: 375)
    var tapped = try tappedOnce(on: portrait)
    let camera = tapped.camera
    tapped.hold.follow(from: camera, to: camera, viewSize: landscape)
    tapped.hold.follow(from: camera, to: camera, viewSize: portrait)
    #expect(tapped.hold.center(for: tapped.ghost, camera: camera, viewSize: portrait, ghostAt: .zero) == .zero)
}

@Test("the map making way after a pan by hand does not bring a held point back")
@MainActor
func aMoveAfterAPanDoesNotReviveTheHold() throws {
    let size = CGSize(width: 375, height: 667)
    var tapped = try tappedOnce(on: size)
    var panned = tapped.camera
    panned.centerX += 3
    var cleared = panned
    cleared.centerY += 1
    tapped.hold.follow(from: panned, to: cleared, viewSize: size)
    #expect(tapped.hold.center(for: tapped.ghost, camera: cleared, viewSize: size, ghostAt: .zero) == .zero)
}
