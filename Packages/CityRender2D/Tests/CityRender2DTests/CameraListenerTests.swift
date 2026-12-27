import CityCore
import Foundation
import SpriteKit
import Testing
@testable import CityRender2D

// Tests for spec `rendering-2_5d` "Camera listener callback"
// (`add-spatial-audio` M4). The scene exposes a `cameraListener` hook
// that fires when the view changes, at most ten times a second, with the
// camera and the view's size, so the audio follows the view without being
// driven per-frame.

@MainActor
private final class SnapshotSource: IsoWorldDataSource {
    var snapshot: WorldSnapshot
    init(snapshot: WorldSnapshot) {
        self.snapshot = snapshot
    }

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }
}

private func snapshot(cameraAt centerX: Double, _ centerY: Double) -> WorldSnapshot {
    var world = World.fixtureWithTerrain(width: 4, height: 4, fill: .grass, seed: 1)
    world.camera = Camera(centerX: centerX, centerY: centerY, zoom: 1.0)
    return world.snapshot()
}

@MainActor
private func sceneWithCamera(at centerX: Double, _ centerY: Double) -> (IsoWorldScene, SnapshotSource) {
    let dataSource = SnapshotSource(snapshot: snapshot(cameraAt: centerX, centerY))
    let scene = IsoWorldScene(size: CGSize(width: 800, height: 600))
    scene.dataSource = dataSource
    return (scene, dataSource)
}

@MainActor
@Test("scenario: a moving view is pushed at most ten times a second")
func movingViewIsPushedTenTimesASecond() {
    let (scene, source) = sceneWithCamera(at: 1, 1)
    var pushes: [CameraView] = []
    scene.cameraListener = { pushes.append($0) }
    // A second of a drag at 120 frames a second.
    for tick in 0 ..< 120 {
        source.snapshot = snapshot(cameraAt: 1 + Double(tick) / 100, 1)
        scene.update(Double(tick) / 120.0)
    }
    #expect((8 ... 11).contains(pushes.count), "\(pushes.count)")
}

@MainActor
@Test("scenario: a resting view is pushed again once a second")
func restingViewIsPushedOnceASecond() {
    let (scene, _) = sceneWithCamera(at: 2.5, 3.5)
    var pushes: [CameraView] = []
    scene.cameraListener = { pushes.append($0) }
    for tick in 0 ..< 180 {
        scene.update(Double(tick) / 60.0)
    }
    #expect(pushes.count == 3)
}

@MainActor
@Test("scenario: a map that is only a picture reports nothing")
func pictureMapReportsNothing() {
    let (game, _) = sceneWithCamera(at: 1, 1)
    let (picture, _) = sceneWithCamera(at: 3, 3)
    picture.reportsCamera = false
    var pushes: [CameraView] = []
    game.cameraListener = { pushes.append($0) }
    picture.cameraListener = { pushes.append($0) }
    game.update(0)
    picture.update(0.05)
    #expect(pushes.map(\.camera.centerX) == [1])
}

@MainActor
@Test("scenario: callback receives the camera and the view's size")
func callbackReceivesTheCameraAndTheViewSize() {
    let (scene, _) = sceneWithCamera(at: 5.4, 6.2)
    var pushes: [CameraView] = []
    scene.cameraListener = { pushes.append($0) }
    scene.update(0)
    #expect(pushes == [CameraView(camera: Camera(centerX: 5.4, centerY: 6.2, zoom: 1), width: 800, height: 600)])
}

@MainActor
@Test("scenario: no callback means no work")
func scenarioNoCallbackMeansNoWork() {
    // With cameraListener nil, the scene's per-frame tick does no
    // bookkeeping. We can't directly observe "did no work",
    // but we can show that setting a listener later still produces the
    // first push (i.e. the throttle bookkeeping wasn't accidentally
    // running in the background and burning the budget).
    let (scene, _) = sceneWithCamera(at: 0, 0)
    for tick in 0 ..< 60 {
        scene.update(Double(tick) / 60.0)
    }
    var pushes: [CameraView] = []
    scene.cameraListener = { pushes.append($0) }
    scene.update(1.0)
    #expect(pushes.count == 1, "first push after attaching the listener must fire")
}
