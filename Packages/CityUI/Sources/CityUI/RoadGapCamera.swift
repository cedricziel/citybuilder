import CityCore
import SwiftUI

/// The camera of the gap view: every ghost and both road ends between the top bar and the bar.
/// Spec: `platform-shells` / The gap view is seen over everything.
extension GameSession {
    /// Glides to the middle of the gap, zoomed out where it doesn't fit, or to the building's end
    /// of a way too wide for the smallest zoom. A gap already in view keeps the camera.
    func frameRoadGap(on screen: HUDScreen, showsMinimap: Bool, animated: Bool) {
        // Where the iPhone's bar is shielded from a second tap once it is gone.
        if screen.layout.isPhone { hud.placementScreen = screen }
        guard let pending = pendingRoadGap, let start = pending.gap.tiles.first else { return }
        let tiles = pending.framedTiles

        var area = PlacementBarLayout.freeArea(on: screen, showsMinimap: showsMinimap)
        let barTop = screen.layout.isPhone
            ? PlacementBarLayout.frame(on: screen, height: max(hud.placementBarHeight, PlacementBarLayout.rowHeight)).minY
            : screen.size.height - screen.insets.bottom - screen.layout.margin - hud.placementControlsHeight
        area.size.height = max(0, min(area.maxY, barTop - PlacementBarLayout.gap) - area.minY)

        // The tiles on screen as the camera will stand, whole diamonds included.
        let camera = settledCamera
        let points = tiles.map { PlacementHUDLayout.viewPoint(forTile: $0, camera: camera, viewSize: screen.size) }
        guard let first = points.first else { return }
        let shown = points.reduce(CGRect(origin: first, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
            .insetBy(dx: -PlacementHUDLayout.halfTileWidth * camera.zoom, dy: -PlacementHUDLayout.halfTileHeight * camera.zoom)
        guard !area.contains(shown) else { return }

        let fitting = camera.zoom * min(1, Double(area.width / shown.width), Double(area.height / shown.height))
        let zoom = max(fitting, Camera.minZoom)
        // Too wide even zoomed out: stand where the way starts, so the player pans along the ghosts.
        let place = fitting < Camera.minZoom
            ? PlacementHUDLayout.viewPoint(forTile: start, camera: camera, viewSize: screen.size)
            : CGPoint(x: shown.midX, y: shown.midY)
        // Zooming scales that place about the screen's middle; the rest is a pan to the free area.
        let scale = zoom / camera.zoom
        let zoomed = CGPoint(
            x: screen.size.width / 2 + (place.x - screen.size.width / 2) * scale,
            y: screen.size.height / 2 + (place.y - screen.size.height / 2) * scale
        )
        let move = Self.cameraDelta(forScreenDelta: CGSize(width: area.midX - zoomed.x, height: area.midY - zoomed.y), zoom: zoom)
        let target = cameraOnMap(x: camera.centerX + move.x, y: camera.centerY + move.y)
        centerCamera(onX: target.x, y: target.y, zoom: zoom, animated: animated, over: 0.35)
    }
}

/// Keeps the gap in view as the view opens, the way changes or the screen or bar does.
struct RoadGapCameraKeeper: View {
    let session: GameSession
    let showsMinimap: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Trigger: Equatable {
        let tiles: [TileCoordinate]
        let screen: HUDScreen
        let barHeight: CGFloat
        let controlsHeight: CGFloat
    }

    var body: some View {
        if let pending = session.pendingRoadGap {
            // The safe area is read before it is ignored: inside, the insets read zero.
            GeometryReader { safe in
                let layout = HUDMetrics.layout(for: safe.size)
                GeometryReader { proxy in
                    let screen = HUDScreen(size: proxy.size, insets: safe.hudInsets(for: layout), layout: layout)
                    let trigger = Trigger(
                        tiles: pending.gap.tiles, screen: screen, barHeight: session.hud.placementBarHeight,
                        controlsHeight: session.hud.placementControlsHeight
                    )
                    Color.clear.onChange(of: trigger, initial: true) {
                        session.frameRoadGap(on: screen, showsMinimap: showsMinimap, animated: !reduceMotion)
                    }
                }
                .ignoresSafeArea()
            }
            .allowsHitTesting(false)
        }
    }
}
