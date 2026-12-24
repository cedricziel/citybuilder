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
        session.keepGhostClearOfBar(on: screen, animated: animated)
        hold.follow(session.settledCamera)
        #expect(draw().arrow == finger, "after tap \(tap), map moving")
        session.stepCameraGlide(now: .greatestFiniteMagnitude)
        #expect(draw().arrow == finger, "after tap \(tap), map at rest")
    }
    #expect(session.world.camera != cameraBefore)
    #expect(session.pendingPlacement?.anchor == TileCoordinate(x: start.x + 5, y: start.y))
}
