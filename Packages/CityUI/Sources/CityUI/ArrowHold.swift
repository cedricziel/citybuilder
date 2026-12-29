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

    /// Nudges the ghost and holds the controls around `center`, where they are drawn.
    /// The map follows a building that the nudge took out of view.
    @MainActor
    mutating func nudge(
        _ direction: NudgeDirection, on hud: PlacementHUDViewModel, at center: CGPoint, camera: Camera, viewSize: CGSize,
        animated: Bool = false
    ) {
        // A drag that began on this arrow moved the map with it.
        guard !hud.session.isArrowPan else { return }
        hud.nudge(direction)
        guard let ghost = hud.session.pendingPlacement?.anchor else { return }
        held = Held(center: center, ghost: ghost, camera: camera, viewSize: viewSize)
        taps += 1
        let before = hud.session.settledCamera
        hud.session.bringPlotIntoView(animated: animated)
        follow(from: before, to: hud.session.settledCamera, viewSize: viewSize)
    }

    /// The game moved the map itself, to keep the ghost in view: hold on,
    /// unless a pan by hand or a turn of the phone had ended the hold already.
    mutating func follow(from old: Camera, to new: Camera, viewSize: CGSize) {
        guard held?.camera == old, held?.viewSize == viewSize else {
            held = nil
            return
        }
        held?.camera = new
    }

    /// The delay passed. A finger still down keeps the controls under it.
    mutating func lapse(fingerDown: Bool) {
        if !fingerDown {
            held = nil
        }
    }
}

extension GameSession {
    /// The point the nudge arrows are drawn round for a ghost on `anchor`: where a hold keeps
    /// them, or else the ghost.
    func arrowCenter(for anchor: TileCoordinate, viewSize: CGSize, isPhone: Bool) -> CGPoint {
        // The iPhone holds against where the map is heading, so that a glide the game starts is not a pan.
        hud.arrowHold.center(
            for: anchor, camera: isPhone ? settledCamera : camera, viewSize: viewSize,
            ghostAt: PlacementHUDLayout.viewPoint(forTile: anchor, camera: camera, viewSize: viewSize)
        )
    }
}

extension PlacementHUDLayout {
    /// The areas around the arrows at `centers` where a tap is a near miss. A small ring, so
    /// that a tap on the tiles beside an arrow moves the outline there (#844).
    static func guardedArrows(_ centers: [CGPoint]) -> [CGRect] {
        guarded(centers, reach: arrowMissReach)
    }

    /// The areas around `centers` where a tap is a near miss, not a map tap.
    static func guarded(_ centers: [CGPoint], reach: CGFloat = nearMissReach) -> [CGRect] {
        let side = buttonSize + reach * 2
        return centers.map { CGRect(x: $0.x - side / 2, y: $0.y - side / 2, width: side, height: side) }
    }
}
