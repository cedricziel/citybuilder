import CityCore
import CoreGraphics
import SwiftUI

/// The full screen the HUD lays out on.
struct HUDScreen: Equatable {
    let size: CGSize
    let insets: EdgeInsets
    let layout: HUDLayout
}

/// What of the HUD is up around a ghost.
struct PlacementChrome {
    var showsArrows = false
    var showsMinimap = false
    /// The iPhone's placement bar.
    var barHeight: CGFloat = 0
    /// The tool strip and the rail or dock, as measured, on the other devices.
    var controlsHeight: CGFloat = 0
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

    /// How tall a thing may be and still sit in `area` above the bar.
    static func room(in area: CGRect, above bar: CGRect) -> CGFloat {
        min(area.maxY, bar.minY - gap) - area.minY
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
        area(of: screen.size, inside: clearInsets(on: screen, showsMinimap: showsMinimap))
    }

    /// `size` inside `insets` and the margin every HUD control keeps from them.
    static func area(of size: CGSize, inside insets: EdgeInsets) -> CGRect {
        let margin = PlacementHUDLayout.edgeMargin
        return CGRect(
            x: insets.leading + margin, y: insets.top + margin,
            width: size.width - insets.leading - insets.trailing - margin * 2,
            height: size.height - insets.top - insets.bottom - margin * 2
        )
    }
}

extension PlacementHUDLayout {
    /// Where the HUD puts its buttons for a ghost at `center`: beside the iPhone's placement bar,
    /// elsewhere with confirm and cancel under the arrows and above the bottom controls.
    static func controls(center: CGPoint, on screen: HUDScreen, chrome: PlacementChrome, reasonSize: CGSize? = nil) -> Controls {
        var bare = chrome
        bare.showsMinimap = false
        let free = controlsInside(center: center, on: screen, chrome: bare, reasonSize: reasonSize)
        guard chrome.showsMinimap else { return free }
        // The minimap takes its corner only: the buttons give way where they would sit on it.
        let minimap = MinimapLayout.frame(in: screen.size, insets: screen.insets, layout: screen.layout)
            .insetBy(dx: -edgeMargin, dy: -edgeMargin)
        guard !buttonBox(free, showsActionRow: !screen.layout.isPhone).intersects(minimap) else {
            return controlsInside(center: center, on: screen, chrome: chrome, reasonSize: reasonSize)
        }
        guard !screen.layout.isPhone, let reasonSize else { return free }
        return Controls(arrows: free.arrows, row: free.row.keepingReason(of: reasonSize, off: minimap))
    }

    /// The box around the arrows and, where they hang under them, confirm and cancel.
    static func buttonBox(_ controls: Controls, showsActionRow: Bool) -> CGRect {
        var centers = Array(controls.arrows.values)
        if showsActionRow { centers += [controls.row.cancel, controls.row.confirm] }
        return centers.reduce(CGRect.null) { box, center in
            box.union(CGRect(x: center.x - buttonSize / 2, y: center.y - buttonSize / 2, width: buttonSize, height: buttonSize))
        }
    }

    private static func controlsInside(
        center: CGPoint, on screen: HUDScreen, chrome: PlacementChrome, reasonSize: CGSize?
    ) -> Controls {
        guard screen.layout.isPhone else {
            let insets = clearInsets(
                size: screen.size, insets: screen.insets, layout: screen.layout,
                showsMinimap: chrome.showsMinimap, bottomControlsHeight: chrome.controlsHeight
            )
            return controls(center: center, viewSize: screen.size, insets: insets, reasonSize: reasonSize)
        }
        // Room for a reason line, so that a nudge onto a refused tile does not lift the arrows.
        let height = max(chrome.barHeight, PlacementBarLayout.rowHeight + reservedReasonHeight)
        let insets = PlacementBarLayout.arrowInsets(
            on: screen, showsMinimap: chrome.showsMinimap,
            bar: PlacementBarLayout.frame(on: screen, height: height), centerX: center.x
        )
        return controls(center: center, viewSize: screen.size, insets: insets, reasonSize: nil, showsActionRow: false)
    }
}

private extension PlacementHUDLayout.ActionRow {
    /// The row with its reason, wider than the buttons, moved left of `corner` where it would reach into it.
    func keepingReason(of size: CGSize, off corner: CGRect) -> Self {
        let frame = CGRect(x: reason.x - size.width / 2, y: reason.y - size.height / 2, width: size.width, height: size.height)
        guard frame.intersects(corner) else { return self }
        return Self(cancel: cancel, confirm: confirm, reason: CGPoint(x: corner.minX - size.width / 2, y: reason.y))
    }
}

/// Moves the map just enough that the bar covers neither the ghost nor the
/// arrows around it.
enum PlacementClearance {
    /// The arrows' reach, or the plot's where the zoomed footprint is larger.
    static func reach(footprint: Footprint, zoom: CGFloat) -> EdgeInsets {
        let arrows = PlacementHUDLayout.arrowReach
        let plot = PlacementHUDLayout.plotReach(footprint: footprint, zoom: zoom)
        return EdgeInsets(
            top: arrows.height, leading: max(arrows.width, plot.leading),
            bottom: max(arrows.height, plot.bottom), trailing: max(arrows.width, plot.trailing)
        )
    }

    /// The reach of a box that size around its middle.
    static func reach(around size: CGSize) -> EdgeInsets {
        EdgeInsets(top: size.height / 2, leading: size.width / 2, bottom: size.height / 2, trailing: size.width / 2)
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
        var camera = self.camera
        if let glide = cameraGlide {
            (camera.centerX, camera.centerY, camera.zoom) = (glide.toX, glide.toY, glide.toZoom ?? camera.zoom)
        }
        return camera
    }

    /// Pans so the bar, `hud.placementBarHeight` tall, leaves the pending
    /// ghost visible. After the screen changed, as on a turn of the phone, a
    /// ghost that ended up past any edge comes back too.
    func keepGhostClearOfBar(on screen: HUDScreen, showsMinimap: Bool = false, animated: Bool) {
        // The map holds still while a finger carries the building.
        guard let pending = pendingPlacement, placementDrag == nil else { return }
        let turned = hud.placementScreen.map { $0 != screen } ?? false
        hud.placementScreen = screen
        hud.placementShowsMinimap = showsMinimap
        // With the tray over the building there is no bar to move out from under.
        guard hud.placementBarHeight > 0, turned || !isChoosingBuilding else { return }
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

    /// The box around the pending plot, where the map is heading.
    func plotFrame(viewSize: CGSize) -> CGRect? {
        guard let pending = pendingPlacement else { return nil }
        return PlacementHUDLayout.plotFrame(
            anchor: pending.anchor, footprint: BuildingCatalog.spec(for: pending.kind).footprint,
            camera: settledCamera, viewSize: viewSize
        )
    }

    /// The plot's middle is outside the free area or behind the bar.
    var isPlotHidden: Bool {
        guard let screen = hud.placementScreen, let plot = plotFrame(viewSize: screen.size) else { return false }
        let middle = CGPoint(x: plot.midX, y: plot.midY)
        return !PlacementBarLayout.freeArea(on: screen, showsMinimap: hud.placementShowsMinimap).contains(middle)
            || PlacementBarLayout.frame(on: screen, height: hud.placementBarHeight).contains(middle)
    }

    /// Once the bar is back from the tray, a building out of sight comes back into view: the map
    /// stayed free to pan while the tray was up.
    func showPendingBuildingWithBar(animated: Bool) {
        guard showsPendingBar, isPlotHidden else { return }
        bringPlotIntoView(animated: animated)
    }

    /// Pans by the shortest way that shows the whole pending plot above the
    /// bar, as far as it fits. False if the map had nowhere to go.
    @discardableResult
    func bringPlotIntoView(animated: Bool) -> Bool {
        guard let screen = hud.placementScreen, let plot = plotFrame(viewSize: screen.size) else { return false }
        let area = PlacementBarLayout.freeArea(on: screen, showsMinimap: hud.placementShowsMinimap)
        let bar = PlacementBarLayout.frame(on: screen, height: hud.placementBarHeight)
        // A plot too large for the space keeps its middle there.
        let kept = CGSize(
            width: min(plot.width, area.width), height: min(plot.height, PlacementBarLayout.room(in: area, above: bar))
        )
        let shift = PlacementClearance.bringIn(
            ghost: CGPoint(x: plot.midX, y: plot.midY), reach: PlacementClearance.reach(around: kept), area: area, bar: bar
        )
        return glide(byScreen: shift, animated: animated)
    }

    /// Glides the map so that what is on screen moves by `shift`. False if the map had nowhere to go.
    @discardableResult
    func glide(byScreen shift: CGSize, animated: Bool) -> Bool {
        let camera = settledCamera
        let move = Self.cameraDelta(forScreenDelta: shift, zoom: camera.zoom)
        let target = cameraOnMap(x: camera.centerX + move.x, y: camera.centerY + move.y)
        guard abs(target.x - camera.centerX) > 1e-6 || abs(target.y - camera.centerY) > 1e-6 else { return false }
        centerCamera(onX: target.x, y: target.y, animated: animated, over: 0.3)
        return true
    }
}
