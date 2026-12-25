@testable import CityCore

// Shared setup for the `join-roads-as-drawn` scenarios.

/// Straight into the world, so a layout is exactly the tiles listed.
func layRoads(_ tiles: [TileCoordinate], in world: inout World) {
    for tile in tiles {
        SignatureFixture.inject(.road, at: tile, in: &world)
        world.roadGraph.addRoad(at: tile)
    }
}

func row(_ y: Int, _ xs: ClosedRange<Int>) -> [TileCoordinate] {
    xs.map { TileCoordinate(x: $0, y: y) }
}

func column(_ x: Int, _ ys: ClosedRange<Int>) -> [TileCoordinate] {
    ys.map { TileCoordinate(x: x, y: $0) }
}

/// A grass map with islands detected and no free construction materials.
func joinedWorld(width: Int = 24, height: Int = 24) -> World {
    var world = SignatureFixture.grass(width: width, height: height)
    world.islands = IslandDetector.detectIslands(
        width: width, height: height, terrain: world.terrainGrid, mapHeightForClimate: height, seed: 1
    )
    world.testMaterialCredits = [:]
    return world
}

extension World {
    func held(_ good: Good, in building: EntityID) -> Int {
        stockpiles[building]?.quantity(of: good) ?? 0
    }

    mutating func run(_ ticks: Int) {
        for _ in 0 ..< ticks {
            tick()
        }
    }
}
