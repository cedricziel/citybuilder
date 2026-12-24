import CityCore
import CityRender2D
import SwiftUI

/// The big town Settings opens for a speed test, as the app shell provides it. Nothing played in it
/// is saved.
public struct TestTownSource: Sendable {
    let isOffered: @Sendable () async -> Bool
    let load: @Sendable () throws -> World

    public init(isOffered: @escaping @Sendable () async -> Bool, load: @escaping @Sendable () throws -> World) {
        self.isOffered = isOffered
        self.load = load
    }
}

extension Camera {
    /// Far enough out to hold half the test town on the smallest iPhone, near enough to tell its
    /// buildings apart.
    static let townZoom = 0.6

    /// The camera on the middle of the player's densest built part: the most buildings that fit an
    /// iPhone SE's screen less the top row and the build controls. Nil with nothing built.
    static func overTown(of world: World) -> Camera? {
        let points = world.buildings.values
            .filter { $0.owner == .player && $0.kind != .road }
            .sorted { $0.id.raw < $1.id.raw }
            .map { IsoMath.screenPoint(forTile: $0.anchor) }
        let reach = CGSize(width: 375 / 2 / townZoom, height: (667 / 2 - 100) / townZoom)
        let densest = points
            .map { centre in points.filter { abs($0.x - centre.x) <= reach.width && abs($0.y - centre.y) <= reach.height } }
            .max { $0.count < $1.count }
        guard let densest, let left = densest.map(\.x).min(), let right = densest.map(\.x).max(),
              let bottom = densest.map(\.y).min(), let top = densest.map(\.y).max()
        else { return nil }
        let middle = IsoMath.tileCoordinate(forScreenPoint: CGPoint(x: (left + right) / 2, y: (bottom + top) / 2))
        return Camera(centerX: middle.col, centerY: middle.row, zoom: townZoom)
    }
}

extension EnvironmentValues {
    /// The title screen under its Settings sheet, which opens the test town. Nil during a game.
    @Entry var titleScreen: TitleScreenViewModel?
}
