import CityCore
import CoreGraphics
import SwiftUI

/// Keeps the placement controls where they are while the player nudges, so a
/// second tap on an arrow still hits it after the ghost has moved on. Spec:
/// `rendering-2_5d` / Placement HUD.
struct ArrowHold: Equatable {
    /// How long after the last arrow tap the controls move to the ghost.
    static let delay = Duration.milliseconds(800)

    /// Arrow taps so far; each one restarts the delay.
    private(set) var taps = 0
    private var held: Held?

    private struct Held: Equatable {
        /// Where the ghost was on screen at the first tap.
        let center: CGPoint
        /// Where the last tap left the ghost. Anything else that moves it ends the hold.
        var ghost: TileCoordinate
        var camera: Camera
        let viewSize: CGSize
    }

    /// The point the controls are laid out around: the held one, or
    /// `ghostAt` once the ghost, the camera or the view changed otherwise.
    func center(for ghost: TileCoordinate, camera: Camera, viewSize: CGSize, ghostAt current: CGPoint) -> CGPoint {
        guard let held, held.ghost == ghost, held.camera == camera, held.viewSize == viewSize else { return current }
        return held.center
    }

    /// Nudges the ghost and holds the controls where the tap found them.
    @MainActor
    mutating func nudge(_ direction: NudgeDirection, on hud: PlacementHUDViewModel, camera: Camera, viewSize: CGSize) {
        let center = center(
            for: hud.anchor, camera: camera, viewSize: viewSize,
            ghostAt: PlacementHUDLayout.viewPoint(forTile: hud.anchor, camera: camera, viewSize: viewSize)
        )
        hud.nudge(direction)
        guard let ghost = hud.session.pendingPlacement?.anchor else { return }
        held = Held(center: center, ghost: ghost, camera: camera, viewSize: viewSize)
        taps += 1
    }

    /// The game moved the map itself, to keep the ghost in view: hold on.
    mutating func follow(_ camera: Camera) {
        held?.camera = camera
    }

    /// The delay passed. A finger still down keeps the controls under it.
    mutating func lapse(fingerDown: Bool) {
        if !fingerDown {
            held = nil
        }
    }
}

extension PlacementHUDLayout {
    /// The areas around `centers` where a tap is a near miss, not a map tap.
    static func guarded(_ centers: [CGPoint]) -> [CGRect] {
        let side = buttonSize + nearMissReach * 2
        return centers.map { CGRect(x: $0.x - side / 2, y: $0.y - side / 2, width: side, height: side) }
    }
}
