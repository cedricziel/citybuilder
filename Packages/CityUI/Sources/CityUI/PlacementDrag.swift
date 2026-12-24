import CityCore
import SwiftUI

/// A finger that went down on the pending building and carries it. Spec:
/// `platform-shells` / Dragging a pending building.
struct PlacementDrag: Equatable {
    /// A finger this close to the plot's middle takes the building too.
    static let reach: CGFloat = 22

    /// Where the building was when the finger went down.
    let from: TileCoordinate
    private let footprint: Footprint
    private let start: CGPoint
    /// A pinch took over: the building is back, and this drag does nothing more.
    var isDropped = false

    /// Nil for a finger that went down beside the building: that drag pans.
    init?(start: CGPoint, anchor: TileCoordinate, footprint: Footprint, camera: Camera, viewSize: CGSize) {
        let corner = PlacementHUDLayout.viewPoint(forTile: anchor, camera: camera, viewSize: viewSize)
        // The finger's offset from the anchor tile's middle, in tiles.
        let offset = Self.tiles(from: corner, to: start, zoom: camera.zoom)
        let isOnPlot = offset.x >= -0.5 && offset.x <= Double(footprint.width) - 0.5
            && offset.y >= -0.5 && offset.y <= Double(footprint.height) - 0.5
        let plot = PlacementHUDLayout.plotFrame(anchor: anchor, footprint: footprint, camera: camera, viewSize: viewSize)
        guard isOnPlot || hypot(start.x - plot.midX, start.y - plot.midY) <= Self.reach else { return nil }
        from = anchor
        self.footprint = footprint
        self.start = start
    }

    /// The anchor with the finger at `point`: as far from the finger as at the
    /// start, and stopped at the map's edge.
    func anchor(at point: CGPoint, zoom: Double, mapWidth: Int, mapHeight: Int) -> TileCoordinate {
        let moved = Self.tiles(from: start, to: point, zoom: zoom)
        func onMap(_ start: Int, _ delta: Double, _ last: Int) -> Int {
            // A building that already hangs over the edge is not pulled in.
            min(max(start + Int(delta.rounded()), 0), max(last, start))
        }
        return TileCoordinate(
            x: onMap(from.x, moved.x, mapWidth - footprint.width),
            y: onMap(from.y, moved.y, mapHeight - footprint.height)
        )
    }

    private static func tiles(from: CGPoint, to: CGPoint, zoom: Double) -> (x: Double, y: Double) {
        // The camera moves against the tiles that pass under the finger.
        let camera = GameSession.cameraDelta(forScreenDelta: CGSize(width: to.x - from.x, height: to.y - from.y), zoom: zoom)
        return (-camera.x, -camera.y)
    }
}

extension PlacementHUDLayout {
    /// How far a plot reaches from the middle of its anchor tile on screen.
    static func plotReach(footprint: Footprint, zoom: CGFloat) -> EdgeInsets {
        // Columns run down to the right and rows down to the left, one iso tile per step.
        let (width, height) = (CGFloat(footprint.width), CGFloat(footprint.height))
        return EdgeInsets(
            top: halfTileHeight * zoom, leading: height * halfTileWidth * zoom,
            bottom: (width + height - 1) * halfTileHeight * zoom, trailing: width * halfTileWidth * zoom
        )
    }

    /// The box around a pending building's plot on screen.
    static func plotFrame(anchor: TileCoordinate, footprint: Footprint, camera: Camera, viewSize: CGSize) -> CGRect {
        let middle = viewPoint(forTile: anchor, camera: camera, viewSize: viewSize)
        let reach = plotReach(footprint: footprint, zoom: CGFloat(camera.zoom))
        return CGRect(
            x: middle.x - reach.leading, y: middle.y - reach.top,
            width: reach.leading + reach.trailing, height: reach.top + reach.bottom
        )
    }
}

extension GameSession {
    /// Whether the map's drag holds the building at this moment.
    var isCarryingBuilding: Bool {
        placementDrag?.isDropped == false
    }

    /// One reading of the map's one-finger drag. The first decides whether it
    /// carries the pending building or pans.
    func mapDrag(from start: CGPoint, to point: CGPoint, slop: CGFloat) {
        if placementDrag == nil, lastPanX == 0, lastPanY == 0 { takeBuilding(at: start) }
        guard let drag = placementDrag else {
            panDrag(to: CGSize(width: point.x - start.x, height: point.y - start.y), slop: slop)
            return
        }
        guard !drag.isDropped else { return }
        movePendingPlacement(to: drag.anchor(at: point, zoom: world.camera.zoom, mapWidth: world.mapWidth, mapHeight: world.mapHeight))
    }

    /// Only the iPhone's placement records its screen, so every other drag pans.
    private func takeBuilding(at start: CGPoint) {
        guard lastMagnification == 1, let pending = pendingPlacement, let screen = hud.placementScreen,
              let drag = PlacementDrag(
                  start: start, anchor: pending.anchor, footprint: BuildingCatalog.spec(for: pending.kind).footprint,
                  camera: world.camera, viewSize: screen.size
              )
        else { return }
        placementDrag = drag
        cameraGlide = nil
    }

    /// A pinch only zooms: a carried building goes back to where the drag began.
    func dropCarriedBuilding() {
        guard isCarryingBuilding, let drag = placementDrag else { return }
        placementDrag?.isDropped = true
        movePendingPlacement(to: drag.from)
    }

    /// A drag that began on an arrow, or on the ring around it: past `slop` it
    /// pans, and the arrow under the finger then does not nudge.
    func panFromArrow(by translation: CGSize, slop: CGFloat) {
        guard isArrowPan || hypot(translation.width, translation.height) >= slop else { return }
        isArrowPan = true
        panDrag(to: translation, slop: slop)
    }

    /// The finger lifted, or the system took the gesture. A building that was
    /// carried may now lie under the bar.
    func endDrag(animated: Bool = false) {
        let wasCarrying = isCarryingBuilding
        (lastPanX, lastPanY) = (0, 0)
        placementDrag = nil
        isArrowPan = false
        if wasCarrying, let screen = hud.placementScreen {
            keepGhostClearOfBar(on: screen, showsMinimap: hud.placementShowsMinimap, animated: animated)
        }
    }
}
