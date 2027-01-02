import CityCore
import CoreGraphics
import Foundation
import QuartzCore

/// A camera move toward a target, eased out over `duration`. View state
/// only: the simulation never reads the camera. Design D4.
public struct CameraGlide: Equatable, Sendable {
    public static let duration: TimeInterval = 0.25

    let fromX, fromY, toX, toY: Double
    let start: TimeInterval
    var length = CameraGlide.duration
    /// Both nil for a glide that only pans.
    var fromZoom, toZoom: Double?

    /// The camera center at `now`.
    func position(at now: TimeInterval) -> (x: Double, y: Double) {
        let eased = eased(at: now)
        return (fromX + (toX - fromX) * eased, fromY + (toY - fromY) * eased)
    }

    /// The zoom at `now`, nil for a glide that only pans.
    func zoom(at now: TimeInterval) -> Double? {
        guard let fromZoom, let toZoom else { return nil }
        return fromZoom + (toZoom - fromZoom) * eased(at: now)
    }

    private func eased(at now: TimeInterval) -> Double {
        1 - pow(1 - progress(at: now), 3)
    }

    func progress(at now: TimeInterval) -> Double {
        min(max((now - start) / length, 0), 1)
    }
}

/// The minimap moves the camera. Spec: `platform-shells` / Minimap moves
/// the camera.
public extension GameSession {
    /// Centers the camera on the map point under `point`, clamped onto the
    /// map. A glide is stepped by the renderer's per-frame snapshot pull;
    /// Reduce Motion passes `animated: false`.
    func centerCamera(onMinimapPoint point: CGPoint, projection: MinimapProjection, animated: Bool) {
        let (x, y) = projection.clampedTile(at: point)
        centerCamera(onX: x, y: y, animated: animated)
    }

    func centerCamera(
        onX x: Double, y: Double, zoom: Double? = nil, animated: Bool, over length: TimeInterval = CameraGlide.duration
    ) {
        guard animated else {
            cameraGlide = nil
            moveCamera(toX: x, y: y, zoom: zoom)
            return
        }
        beginCameraGlide(toX: x, y: y, zoom: zoom, now: CACurrentMediaTime(), over: length)
    }

    /// Centers the camera on the middle of `building`'s footprint.
    internal func centerCamera(on building: Building, animated: Bool) {
        let middle = Self.middle(of: building)
        centerCamera(onX: middle.x, y: middle.y, animated: animated)
    }

    internal static func middle(of building: Building) -> (x: Double, y: Double) {
        let footprint = building.footprint
        return (
            Double(building.anchor.x) + Double(footprint.width - 1) / 2,
            Double(building.anchor.y) + Double(footprint.height - 1) / 2
        )
    }

    /// Opens `building`'s card and brings it into view.
    internal func selectAndCenter(_ building: Building, animated: Bool) {
        selectedTile = building.anchor
        centerCamera(on: building, animated: animated)
    }

    /// Starts a glide from the current camera center; `stepCameraGlide`
    /// moves the camera.
    internal func beginCameraGlide(
        toX x: Double, y: Double, zoom: Double? = nil, now: TimeInterval, over length: TimeInterval = CameraGlide.duration
    ) {
        let camera = world.camera
        cameraGlide = CameraGlide(
            fromX: camera.centerX, fromY: camera.centerY, toX: x, toY: y, start: now, length: length,
            fromZoom: zoom.map { _ in camera.zoom }, toZoom: zoom
        )
    }

    /// Runs once per rendered frame: steps a glide and hands the camera to
    /// the minimap, whose camera layer then redraws only when the camera
    /// moves rather than on every tick.
    internal func frameWillRender(now: TimeInterval) {
        stepCameraGlide(now: now)
        stepShipFollow(now: now)
        if minimap.camera != world.camera {
            minimap.camera = world.camera
        }
    }

    internal func stepCameraGlide(now: TimeInterval) {
        guard let glide = cameraGlide else { return }
        let (x, y) = glide.position(at: now)
        moveCamera(toX: x, y: y, zoom: glide.zoom(at: now))
        if glide.progress(at: now) >= 1 {
            cameraGlide = nil
        }
    }

    private func moveCamera(toX x: Double, y: Double, zoom: Double? = nil) {
        updateCamera { $0 = Camera(centerX: x, centerY: y, zoom: zoom ?? $0.zoom) }
        cameraDidMove()
    }
}
