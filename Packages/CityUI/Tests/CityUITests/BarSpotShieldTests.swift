import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// A second tap where the check or the cross was, after the iPhone's placement bar
// has left. Spec: `platform-shells` / Placement bar on iPhone.

private func screen(_ width: CGFloat, _ height: CGFloat, top: CGFloat = 0, side: CGFloat = 0, bottom: CGFloat = 0) -> HUDScreen {
    let size = CGSize(width: width, height: height)
    let insets = EdgeInsets(top: top, leading: side, bottom: bottom, trailing: side)
    return HUDScreen(size: size, insets: insets, layout: HUDLayout.make(size: size, idiom: .phone))
}

private let portrait = [screen(375, 667, top: 20), screen(402, 874, top: 62, bottom: 34)]
private let landscape = [screen(667, 375), screen(874, 402, side: 62, bottom: 21)]

/// The middle of the check and of the cross on the bar: 8 points in from its corner.
private func checkPoint(_ screen: HUDScreen) -> CGPoint {
    CGPoint(x: screen.size.width - screen.insets.trailing - 16 - 30, y: screen.size.height - screen.insets.bottom - 16 - 24)
}

private func crossPoint(_ screen: HUDScreen) -> CGPoint {
    CGPoint(x: checkPoint(screen).x - 30 - 8 - 24, y: checkPoint(screen).y)
}

@MainActor
private func barUp(on screen: HUDScreen) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.economy.balance = 100_000
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.selectTool(.place(.house))
    session.handleTap(at: TileCoordinate(x: 12, y: 12))
    session.hud.placementBarHeight = 64
    session.keepGhostClearOfBar(on: screen, animated: false)
    return session
}

/// Places or cancels well after the bar appeared, and returns when it left.
@MainActor
private func leave(_ session: GameSession, placing: Bool) throws -> Date {
    let later = Date().addingTimeInterval(1)
    if placing {
        session.confirmFromPlacementBar(now: later)
    } else {
        session.cancelFromPlacementBar(now: later)
    }
    #expect(session.pendingPlacement == nil)
    #expect(session.selectedTool == .place(.house))
    return try #require(session.hud.barsSwappedAt)
}

@Test("scenario: a second tap where the check was is swallowed", arguments: [0.45, 0.7], [true, false])
@MainActor
private func secondTapIsSwallowed(delay: TimeInterval, placing: Bool) throws {
    for screen in portrait {
        let session = barUp(on: screen)
        let left = try leave(session, placing: placing)
        let shield = session.hud.spotShield
        #expect(shield.swallows(checkPoint(screen), at: left.addingTimeInterval(delay)))
        #expect(shield.swallows(crossPoint(screen), at: left.addingTimeInterval(delay)))
        #expect(!shield.swallows(checkPoint(screen), at: left.addingTimeInterval(1.01)))
    }
}

@Test("scenario: another build button works 0.4 seconds after the bar left", arguments: portrait.indices)
@MainActor
private func otherBuildButtonsWork(index: Int) throws {
    let screen = portrait[index]
    let session = barUp(on: screen)
    let left = try leave(session, placing: true)
    let tap = left.addingTimeInterval(0.4)
    let leadingButton = CGPoint(x: screen.insets.leading + 40, y: checkPoint(screen).y)
    let aboveTheSpots = CGPoint(x: checkPoint(screen).x, y: checkPoint(screen).y - 60)
    for point in [leadingButton, aboveTheSpots] {
        #expect(!session.hud.spotShield.swallows(point, at: tap))
    }
    #expect(BarSwapGuard.accepts(tapAt: tap, swappedAt: left))
}

@Test("a swallowed tap starts the second again, so a third tap is safe too")
@MainActor
private func swallowedTapRestarts() throws {
    let screen = portrait[0]
    let session = barUp(on: screen)
    let left = try leave(session, placing: true)
    session.hud.spotShield.tap(at: left.addingTimeInterval(0.7))
    #expect(session.hud.spotShield.swallows(checkPoint(screen), at: left.addingTimeInterval(1.6)))
    #expect(!session.hud.spotShield.swallows(checkPoint(screen), at: left.addingTimeInterval(1.71)))
}

@Test("in landscape the spots stay clear of the build rail", arguments: landscape.indices)
@MainActor
private func landscapeSpots(index: Int) throws {
    let screen = landscape[index]
    let session = barUp(on: screen)
    let left = try leave(session, placing: true)
    let shield = session.hud.spotShield
    // Only the map or the minimap lies where the check was; a tap there would start a new ghost.
    #expect(shield.swallows(checkPoint(screen), at: left.addingTimeInterval(0.45)))
    let rail = CGPoint(x: screen.insets.leading + 30, y: checkPoint(screen).y)
    #expect(!shield.swallows(rail, at: left.addingTimeInterval(0.4)))
    #expect(shield.spots.allSatisfy { $0.minX > screen.size.width / 2 })
}

@Test("a new ghost within the second frees the spots for its own buttons")
@MainActor
private func nextBarIsNotShielded() throws {
    let screen = portrait[0]
    let session = barUp(on: screen)
    let left = try leave(session, placing: true)
    session.handleTap(at: TileCoordinate(x: 8, y: 8))
    #expect(session.pendingPlacement != nil)
    #expect(!session.hud.spotShield.swallows(checkPoint(screen), at: left.addingTimeInterval(0.5)))
}
