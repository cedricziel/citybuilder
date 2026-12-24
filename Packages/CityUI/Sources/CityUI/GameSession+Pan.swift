import CityCore
import SwiftUI

extension GameSession {
    /// Iso projection constants. Kept here (rather than imported from
    /// CityRender2D) so CityUI does not depend on the renderer package.
    nonisolated static let tileWidth: Double = 64
    nonisolated static let tileHeight: Double = 32

    /// Translate a screen-space pan delta (pixels) into a tile-space
    /// camera delta and apply it.
    ///
    /// Derived from first principles:
    /// - SwiftUI DragGesture.translation: y is DOWN-positive
    /// - SpriteKit scene (and IsoMath): y is UP-positive
    /// - For the world to follow the finger, the camera must move OPPOSITE
    ///   the finger by the same screen amount. In scene-y-up coords:
    ///       camera_dx_scene = -dxScreen
    ///       camera_dy_scene = +dyScreen   (sign flip because of y-down → y-up)
    /// - Inverting the iso projection (screen.x = (col-row)·halfW,
    ///   scene.y = -(col+row)·halfH):
    ///       dCol - dRow =  camera_dx_scene / halfW = -dxScreen / halfW
    ///       dCol + dRow = -camera_dy_scene / halfH = -dyScreen / halfH
    ///   →   dCol = -(dxScreen/tileWidth + dyScreen/tileHeight) / zoom
    ///       dRow =  (dxScreen/tileWidth - dyScreen/tileHeight) / zoom
    ///
    /// Concrete check: drag up by 32 px (dyScreen = -32) yields dCol = +1,
    /// dRow = +1, so the camera's (col, row) both increase, scene-y
    /// decreases, camera moves DOWN in scene, content shifts UP — which is
    /// "drag up → scroll down" in scroll-bar parlance.
    public func handlePanDelta(deltaX: CGFloat, deltaY: CGFloat) {
        cameraGlide = nil
        shipFollow = nil
        let zoom = max(world.camera.zoom, 0.0001)
        let move = Self.cameraDelta(forScreenDelta: CGSize(width: deltaX, height: deltaY), zoom: zoom)
        updateCamera { $0.pan(deltaX: move.x, deltaY: move.y) }
        cameraDidMove()
    }

    /// Changes the camera and nothing else of the world. A snapshot copies the camera and derives
    /// nothing from it, so the one taken stays good with the new camera in it: a pan costs no
    /// snapshot. Write the camera through this, not through `world`.
    func updateCamera(_ change: (inout Camera) -> Void) {
        var camera = world.camera
        change(&camera)
        let taken = takenSnapshot
        world.camera = camera
        takenSnapshot = taken
        takenSnapshot?.camera = camera
    }

    /// The camera move, in tiles, that shifts the content by `delta` on screen.
    nonisolated static func cameraDelta(forScreenDelta delta: CGSize, zoom: Double) -> (x: Double, y: Double) {
        let across = Double(delta.width) / tileWidth, down = Double(delta.height) / tileHeight
        return (-(across + down) / zoom, (across - down) / zoom)
    }
}
