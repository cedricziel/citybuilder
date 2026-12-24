import CityCore
import Foundation
import Testing
@testable import CityUI

// Scenarios from openspec/specs/rendering-2_5d, "A pinch zooms around the fingers".

private let screen = CGSize(width: 400, height: 800)
/// Up and to the right of the screen's centre.
private let fingers = CGPoint(x: 320, y: 220)

@MainActor
private func makeSession(centerX: Double = 12, centerY: Double = 12, zoom: Double = 1) -> GameSession {
    let session = GameSession(world: World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1))
    session.world.camera = Camera(centerX: centerX, centerY: centerY, zoom: zoom)
    return session
}

/// The map point under the fingers, by `handlePanDelta`'s projection.
@MainActor
private func mapPointUnderFingers(_ session: GameSession) -> (x: Double, y: Double) {
    let camera = session.world.camera
    let overW = Double(fingers.x - screen.width / 2) / 64
    let overH = Double(fingers.y - screen.height / 2) / 32
    return (camera.centerX + (overW + overH) / camera.zoom, camera.centerY + (overH - overW) / camera.zoom)
}

@Test("a pinch keeps the map point under the fingers, at any zoom and at the map's edge", arguments: [
    (camera: Camera(centerX: 12, centerY: 12, zoom: 1), magnifications: [1.2, 2.0], zoom: 2.0),
    (camera: Camera(centerX: 12, centerY: 12, zoom: 1), magnifications: [0.8, 0.5], zoom: 0.5),
    (camera: Camera(centerX: 12, centerY: 12, zoom: 1), magnifications: [100.0], zoom: Camera.maxZoom),
    (camera: Camera(centerX: 12, centerY: 12, zoom: 0.5), magnifications: [0.01], zoom: Camera.minZoom),
    (camera: Camera(centerX: 12, centerY: 12, zoom: Camera.maxZoom), magnifications: [1.5], zoom: Camera.maxZoom),
    (camera: Camera(centerX: 0, centerY: 0, zoom: 1), magnifications: [2.0], zoom: 2.0),
    (camera: Camera(centerX: 24, centerY: 24, zoom: 1), magnifications: [0.5], zoom: 0.5)
])
@MainActor
func pinchKeepsThePointUnderTheFingers(camera: Camera, magnifications: [Double], zoom: Double) {
    let session = makeSession(centerX: camera.centerX, centerY: camera.centerY, zoom: camera.zoom)
    let before = mapPointUnderFingers(session)
    for magnification in magnifications {
        session.pinch(to: magnification, from: fingers, in: screen)
    }
    let after = mapPointUnderFingers(session)
    #expect(session.world.camera.zoom == zoom)
    #expect(abs(before.x - after.x) < 1e-9 && abs(before.y - after.y) < 1e-9)
}

@Test("the drag of a pinching finger does not move the map, then or after")
@MainActor
func dragDuringAPinchDoesNotMoveTheMap() {
    let session = makeSession()
    session.pinch(to: 2, from: fingers, in: screen)
    let pinched = session.world.camera
    session.panDrag(to: CGSize(width: 40, height: 0), slop: 10)
    session.panDrag(to: CGSize(width: 90, height: 0), slop: 10)
    #expect(session.world.camera == pinched)

    // The pinch is over and one finger stays down: only its movement from here pans.
    session.lastMagnification = 1
    session.panDrag(to: CGSize(width: 96, height: 0), slop: 10)
    let expected = makeSession()
    expected.world.camera = pinched
    expected.handlePanDelta(deltaX: 6, deltaY: 0)
    #expect(session.world.camera == expected.world.camera)
}
