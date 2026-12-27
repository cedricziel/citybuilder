import CityCore
@testable import CityAudio

/// The camera over the middle of `tile`, a phone's view at zoom 1 unless said otherwise.
func viewOn(_ tile: TileCoordinate, zoom: Double = 1, width: Double = 393, height: Double = 852) -> CameraView {
    let camera = Camera(centerX: Double(tile.x) + 0.5, centerY: Double(tile.y) + 0.5, zoom: zoom)
    return CameraView(camera: camera, width: width, height: height)
}

/// A large tablet's view, wide enough for a row of workshops.
func wideViewOn(_ tile: TileCoordinate) -> CameraView {
    viewOn(tile, width: 1600, height: 1600)
}
