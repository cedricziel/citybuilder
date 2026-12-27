import CityCore
import Foundation

/// How a place on the map is heard, by where the camera shows it. A half-view is the distance from
/// the middle of the screen to its edge.
/// Spec: `audio-playback` / Workshops are heard by their place on screen.
enum ScreenRule {
    struct Heard: Equatable, Sendable {
        /// 0 is silent, 1 as loud as it gets.
        let gain: Double
        /// -1 left to 1 right.
        let pan: Float
    }

    /// Full within this many half-views of the middle.
    static let fullReach = 0.25
    /// Silent from here, off screen.
    static let silentReach = 1.6
    /// The level at the screen's edge.
    static let edgeGain = pow(10.0, -12.0 / 20)
    /// The view never counts as narrower or shorter than this from middle to edge, in points at
    /// zoom 1: two tiles, so that zoomed right in the neighbour is still heard.
    static let smallestHalfView = 128.0
    /// Single workshops are whole from the first zoom and gone from the second.
    static let singleWhole = 0.9
    static let singleGone = 0.35
    /// Nature steps back by this much at the closest zoom.
    static let natureDip = 3.0
    /// Short of hard left and right, so a loop never leaves one ear.
    static let widestPan = 0.8

    /// The gain `reach` half-views from the middle: a straight fall in decibels to the edge, then a
    /// straight fall to silence.
    static func gain(reach: Double) -> Double {
        if reach <= fullReach { return 1 }
        if reach <= 1 { return pow(edgeGain, (reach - fullReach) / (1 - fullReach)) }
        return edgeGain * max(0, (silentReach - reach) / (silentReach - 1))
    }

    /// How much of single workshops is left at `zoom`.
    static func singleShare(zoom: Double) -> Double {
        smooth(from: log2(singleGone), to: log2(singleWhole), log2(zoom))
    }

    /// The share nature plays at: all of it at zoom 1 and further out, a little less close in.
    static func natureShare(zoom: Double) -> Double {
        pow(10, -natureDip * smooth(from: 0, to: log2(Camera.maxZoom), log2(zoom)) / 20)
    }

    /// The workshops in view it takes for the town's murmur to be full.
    static let fullTown = 12.0

    /// How loud the town's murmur is, 0 to 1: it takes over as single workshops fade out, and
    /// grows with the work in view. `inView` adds up each working workshop's gain by its place.
    static func murmur(zoom: Double, inView: Double) -> Double {
        (1 - singleShare(zoom: zoom)) * min(1, (inView / fullTown).squareRoot())
    }

    /// How `tile` is heard in `view`.
    static func hear(_ tile: TileCoordinate, in view: CameraView) -> Heard {
        let place = place(of: tile, in: view)
        return Heard(
            gain: gain(reach: place.reach) * singleShare(zoom: view.camera.zoom),
            pan: Float(max(-widestPan, min(widestPan, place.across * widestPan)))
        )
    }

    /// How much `tile` is in view, 0 to 1, however far out the camera is.
    static func presence(of tile: TileCoordinate, in view: CameraView) -> Double {
        gain(reach: place(of: tile, in: view).reach)
    }

    /// Where the tile's middle is in half-views: to the right of the middle, and from it in all.
    private static func place(of tile: TileCoordinate, in view: CameraView) -> (across: Double, reach: Double) {
        // Drawn as `IsoMath` draws 64×32 tiles.
        let dx = Double(tile.x) + 0.5 - view.camera.centerX
        let dy = Double(tile.y) + 0.5 - view.camera.centerY
        let zoom = view.camera.zoom
        let across = (dx - dy) * 32 / max(view.width / 2 / zoom, smallestHalfView)
        let down = (dx + dy) * 16 / max(view.height / 2 / zoom, smallestHalfView)
        return (across, (across * across + down * down).squareRoot())
    }

    private static func smooth(from: Double, to: Double, _ value: Double) -> Double {
        let share = max(0, min(1, (value - from) / (to - from)))
        return share * share * (3 - 2 * share)
    }
}
