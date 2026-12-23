import CityCore
import Foundation
import Testing
@testable import CityUI

// Scenarios from openspec/specs/rendering-2_5d, "Touches within the slop are taps": the pan
// starts past the slop without jumping by it.

@MainActor
private func camera(after readings: [CGSize], slop: CGFloat) -> Camera {
    let session = GameSession(world: World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1))
    for reading in readings {
        session.panDrag(to: reading, slop: slop)
    }
    return session.world.camera
}

/// The camera after one pan step of `points` screen points to the right.
@MainActor
private func camera(pannedBy points: CGFloat) -> Camera {
    camera(after: [CGSize(width: points, height: 0)], slop: 0)
}

@Test("a pan starts past the slop without jumping by it")
@MainActor
func panStartsPastTheSlopWithoutJumping() {
    let slop = CityRootView.touchSlop
    #expect(camera(after: [CGSize(width: slop, height: 0)], slop: slop) == camera(pannedBy: 0))
    #expect(camera(after: [CGSize(width: 12, height: 0)], slop: 10) == camera(pannedBy: 2))
    #expect(camera(after: [CGSize(width: 12, height: 0), CGSize(width: 30, height: 0)], slop: 10) == camera(pannedBy: 20))
}

@Test("a fast first reading keeps the movement past the slop")
@MainActor
func fastFirstReadingKeepsTheMovementPastTheSlop() {
    #expect(camera(after: [CGSize(width: 50, height: 0)], slop: 10) == camera(pannedBy: 40))
}

@Test("without a slop, as on the Mac, the pan follows the whole drag")
@MainActor
func panWithoutSlopFollowsTheWholeDrag() {
    let session = GameSession(world: World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1))
    session.handlePanDelta(deltaX: 12, deltaY: 0)
    #expect(camera(after: [CGSize(width: 1, height: 0), CGSize(width: 12, height: 0)], slop: 0) == session.world.camera)
}
