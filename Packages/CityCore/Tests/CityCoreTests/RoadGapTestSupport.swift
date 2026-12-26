@testable import CityCore

// Shared setup for the `show-the-road-gap` scenarios.

func at(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

@discardableResult
func put(_ kind: BuildingKind, _ x: Int, _ y: Int, in world: inout World) -> EntityID {
    SignatureFixture.inject(kind, at: at(x, y), in: &world)
}

struct RoadGapLayout {
    var world: World
    let sawmill: EntityID
    let townCenter: EntityID
}

/// A sawmill on a road ending at (3, 3) and a town center on a road
/// starting at (5, 4), a watchtower above the gap.
func gapBehindAWatchtower() -> RoadGapLayout {
    var world = joinedWorld()
    let sawmill = put(.sawmill, 0, 1, in: &world)
    let townCenter = put(.townCenter, 7, 1, in: &world)
    put(.fireWatch, 4, 2, in: &world)
    layRoads(row(3, 0 ... 3) + row(4, 5 ... 9), in: &world)
    return RoadGapLayout(world: world, sawmill: sawmill, townCenter: townCenter)
}

/// A sawmill's road on the left and a town center's on the right, both on
/// row 10, with x 7 to 11 free between them.
func roadsAcrossAGap(width: Int = 24, height: Int = 24) -> RoadGapLayout {
    var world = joinedWorld(width: width, height: height)
    let sawmill = put(.sawmill, 4, 8, in: &world)
    let townCenter = put(.townCenter, 12, 7, in: &world)
    layRoads(row(10, 4 ... 6) + row(10, 12 ... 14), in: &world)
    return RoadGapLayout(world: world, sawmill: sawmill, townCenter: townCenter)
}

/// Whether the tiles lead, edge by edge, from `starts` to `goals`.
func isWay(_ tiles: [TileCoordinate], from starts: [TileCoordinate], to goals: [TileCoordinate]) -> Bool {
    func touch(_ lhs: TileCoordinate, _ rhs: TileCoordinate) -> Bool {
        abs(lhs.x - rhs.x) + abs(lhs.y - rhs.y) == 1
    }
    guard let first = tiles.first, let last = tiles.last else { return false }
    return starts.contains { touch($0, first) } && goals.contains { touch($0, last) }
        && zip(tiles, tiles.dropFirst()).allSatisfy(touch)
}
