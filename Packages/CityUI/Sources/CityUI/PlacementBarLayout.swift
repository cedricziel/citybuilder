import CityCore
import CoreGraphics
import SwiftUI

/// The full screen the HUD lays out on.
struct HUDScreen: Equatable {
    let size: CGSize
    let insets: EdgeInsets
    let layout: HUDLayout
}

/// Where the iPhone's placement bar and its buttons sit. Spec:
/// `platform-shells` / Placement bar on iPhone.
enum PlacementBarLayout {
    static let margin: CGFloat = 8
    static let gap: CGFloat = 8
    static let rowHeight: CGFloat = 64
    /// One line of the refusal reason; it wraps upwards.
    static let reasonHeight: CGFloat = 26
    static let landscapeWidth: CGFloat = 372
    static let cornerRadius: CGFloat = 14
    static let pictureSize = CGSize(width: 46, height: 48)
    static let cancelSize = CGSize(width: 48, height: 48)
    static let confirmSize = CGSize(width: 60, height: 48)

    /// The bar `height` points tall, in full-screen coordinates: along the
    /// bottom in portrait, at the trailing corner in landscape.
    static func frame(on screen: HUDScreen, height: CGFloat) -> CGRect {
        let (size, insets, layout) = (screen.size, screen.insets, screen.layout)
        let available = size.width - insets.leading - insets.trailing - margin * 2
        let width = layout.placement == .leftRail ? min(landscapeWidth, available) : available
        return CGRect(
            x: size.width - insets.trailing - margin - width,
            y: size.height - insets.bottom - margin - height,
            width: width, height: height
        )
    }

    /// The check and the cross, in full-screen coordinates. The row is at the
    /// bar's foot, so a reason above it does not move them.
    static func buttonFrames(on screen: HUDScreen) -> [CGRect] {
        let bar = frame(on: screen, height: rowHeight)
        let check = CGRect(
            x: bar.maxX - gap - confirmSize.width, y: bar.maxY - gap - confirmSize.height,
            width: confirmSize.width, height: confirmSize.height
        )
        let cross = CGRect(x: check.minX - gap - cancelSize.width, y: check.minY, width: cancelSize.width, height: cancelSize.height)
        return [check, cross]
    }

    /// The insets the nudge arrows around a ghost at `centerX` keep inside
    /// while the bar replaces the build controls. Unlike the old row of
    /// buttons, the bar only holds them up where it is under them.
    static func arrowInsets(on screen: HUDScreen, showsMinimap: Bool, bar: CGRect, centerX: CGFloat) -> EdgeInsets {
        var clear = clearInsets(on: screen, showsMinimap: showsMinimap)
        let halfWidth = PlacementHUDLayout.arrowReach.width
        if centerX + halfWidth > bar.minX, centerX - halfWidth < bar.maxX {
            clear.bottom = screen.size.height - bar.minY
        }
        return clear
    }

    /// The safe area below the top bar, and below the minimap where it sits there.
    static func clearInsets(on screen: HUDScreen, showsMinimap: Bool) -> EdgeInsets {
        let (size, insets, layout) = (screen.size, screen.insets, screen.layout)
        // Landscape hides the minimap with the rail; portrait keeps it top trailing.
        var clear = PlacementHUDLayout.clearInsets(
            size: size, insets: insets, layout: layout,
            showsMinimap: showsMinimap && MinimapLayout.corner(for: layout) == .topTrailing, bottomControlsHeight: 0
        )
        (clear.leading, clear.bottom) = (insets.leading, insets.bottom)
        return clear
    }

    /// Where the pending plot can be seen: below the top bar and inside the safe area.
    static func freeArea(on screen: HUDScreen, showsMinimap: Bool) -> CGRect {
        let clear = clearInsets(on: screen, showsMinimap: showsMinimap)
        let margin = PlacementHUDLayout.edgeMargin
        return CGRect(
            x: clear.leading + margin, y: clear.top + margin,
            width: screen.size.width - clear.leading - clear.trailing - margin * 2,
            height: screen.size.height - clear.top - clear.bottom - margin * 2
        )
    }
}

/// Moves the map just enough that the bar covers neither the ghost nor the
/// arrows around it.
enum PlacementClearance {
    /// The arrows' reach, or the plot's where the zoomed footprint is larger.
    static func reach(footprint: Footprint, zoom: CGFloat) -> EdgeInsets {
        let arrows = PlacementHUDLayout.arrowReach
        // The plot runs from the anchor tile down to both sides, one iso tile per step.
        let down = CGFloat(footprint.width + footprint.height - 1) * PlacementHUDLayout.halfTileHeight * zoom
        let right = CGFloat(footprint.width) * PlacementHUDLayout.halfTileWidth * zoom
        let left = CGFloat(footprint.height) * PlacementHUDLayout.halfTileWidth * zoom
        return EdgeInsets(
            top: arrows.height, leading: max(arrows.width, left), bottom: max(arrows.height, down), trailing: max(arrows.width, right)
        )
    }

    /// The screen distance to move a ghost at `ghost` so that `bar` no longer
    /// covers it: up, or beside the bar when that is shorter and leaves it
    /// on screen. Zero for a ghost that is already clear.
    static func shift(ghost: CGPoint, reach: EdgeInsets, bar: CGRect, topLimit: CGFloat, leadingLimit: CGFloat) -> CGSize {
        let gap = PlacementBarLayout.gap
        let covered = ghost.y + reach.bottom > bar.minY - gap
            && ghost.x + reach.trailing > bar.minX - gap && ghost.x - reach.leading < bar.maxX + gap
        guard covered else { return .zero }
        let up = bar.minY - gap - reach.bottom - ghost.y
        let aside = bar.minX - gap - reach.trailing - ghost.x
        let fitsAbove = ghost.y + up - reach.top >= topLimit
        let fitsBeside = ghost.x + aside - reach.leading >= leadingLimit
        if fitsBeside, !fitsAbove || abs(aside) < abs(up) { return CGSize(width: aside, height: 0) }
        return CGSize(width: 0, height: up)
    }

    /// The screen distance that brings a ghost at `ghost`, with its `reach`,
    /// inside `area` and clear of `bar`, from wherever it is.
    static func bringIn(ghost: CGPoint, reach: EdgeInsets, area: CGRect, bar: CGRect) -> CGSize {
        // A plot too large for the space overhangs; its anchor and arrows stay in.
        let arrows = PlacementHUDLayout.arrowReach
        var reach = reach
        let height = min(area.maxY, bar.minY - PlacementBarLayout.gap) - area.minY
        reach.bottom = min(reach.bottom, max(height - reach.top, arrows.height))
        reach.leading = min(reach.leading, max(area.width / 2, arrows.width))
        reach.trailing = min(reach.trailing, max(area.width / 2, arrows.width))
        let inside = CGPoint(
            x: max(min(ghost.x, area.maxX - reach.trailing), area.minX + reach.leading),
            y: max(min(ghost.y, area.maxY - reach.bottom), area.minY + reach.top)
        )
        let clear = shift(ghost: inside, reach: reach, bar: bar, topLimit: area.minY, leadingLimit: area.minX)
        return CGSize(width: inside.x - ghost.x + clear.width, height: inside.y - ghost.y + clear.height)
    }
}

extension GameSession {
    /// The camera as it will rest: a glide in progress counts as already there.
    var settledCamera: Camera {
        var camera = world.camera
        if let glide = cameraGlide { (camera.centerX, camera.centerY) = (glide.toX, glide.toY) }
        return camera
    }

    /// Pans so the bar, `hud.placementBarHeight` tall, leaves the pending
    /// ghost visible. After the screen changed, as on a turn of the phone, a
    /// ghost that ended up past any edge comes back too.
    func keepGhostClearOfBar(on screen: HUDScreen, showsMinimap: Bool = false, animated: Bool) {
        guard let pending = pendingPlacement else { return }
        let turned = hud.placementScreen.map { $0 != screen } ?? false
        hud.placementScreen = screen
        guard hud.placementBarHeight > 0 else { return }
        let camera = settledCamera
        let ghost = PlacementHUDLayout.viewPoint(forTile: pending.anchor, camera: camera, viewSize: screen.size)
        let footprint = BuildingCatalog.spec(for: pending.kind).footprint
        let reach = PlacementClearance.reach(footprint: footprint, zoom: CGFloat(camera.zoom))
        let bar = PlacementBarLayout.frame(on: screen, height: hud.placementBarHeight)
        let area = PlacementBarLayout.freeArea(on: screen, showsMinimap: showsMinimap)
        let shift = turned
            ? PlacementClearance.bringIn(ghost: ghost, reach: reach, area: area, bar: bar)
            : PlacementClearance.shift(ghost: ghost, reach: reach, bar: bar, topLimit: area.minY, leadingLimit: screen.insets.leading)
        guard shift != .zero else { return }
        let move = Self.cameraDelta(forScreenDelta: shift, zoom: camera.zoom)
        centerCamera(onX: camera.centerX + move.x, y: camera.centerY + move.y, animated: animated, over: 0.3)
    }
}
