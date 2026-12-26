import Testing
@testable import CityCore

// Spec: `sea-transport` / Sea path between two water tiles.

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// All water, with `land` tiles as grass.
private func sea(land: [TileCoordinate] = []) -> World {
    var world = World.fixtureWithTerrain(width: 16, height: 16, fill: .water, seed: 31)
    for spot in land {
        world.terrainGrid[spot.y * world.mapWidth + spot.x] = .grass
    }
    return world
}

/// True when route validation accepts every leg, there and back.
private func isClear(_ path: [TileCoordinate], in world: World) -> Bool {
    zip(path, path.dropFirst()).allSatisfy { from, to in
        !world.segmentCrossesLand(from: Fixed2D(from), to: Fixed2D(to))
            && !world.segmentCrossesLand(from: Fixed2D(to), to: Fixed2D(from))
    }
}

@Test("scenario: open water needs no stop")
func scenarioOpenWaterNeedsNoStop() {
    #expect(sea().seaPath(from: tile(1, 2), to: tile(14, 9)) == [tile(1, 2), tile(14, 9)])
}

@Test("scenario: a path goes around a headland")
func scenarioAPathGoesAroundAHeadland() throws {
    let world = sea(land: (0 ... 11).map { tile(8, $0) })
    let path = try #require(world.seaPath(from: tile(2, 2), to: tile(14, 2)))
    #expect(path.first == tile(2, 2))
    #expect(path.last == tile(14, 2))
    #expect((3 ... 4).contains(path.count))
    #expect(isClear(path, in: world))
}

@Test("scenario: a lake has no way out")
func scenarioALakeHasNoWayOut() {
    // A ring of land around (4, 4); its corners touch the open sea only diagonally.
    let ring = [tile(4, 3), tile(3, 4), tile(5, 4), tile(4, 5)]
    #expect(sea(land: ring).seaPath(from: tile(4, 4), to: tile(12, 12)) == nil)
}

@Test("scenario: the same path every time")
func scenarioTheSamePathEveryTime() throws {
    let first = World.newGame(layout: .archipelago, seed: 7)
    let second = World.newGame(layout: .archipelago, seed: 7)
    let corners = (tile(0, 0), tile(first.mapWidth - 1, first.mapHeight - 1))
    let path = try #require(first.seaPath(from: corners.0, to: corners.1))
    #expect(path == second.seaPath(from: corners.0, to: corners.1))
    #expect(path.count > 2)
    #expect(isClear(path, in: first))
}

@Test("A sea path starts and ends on water")
func aSeaPathStartsAndEndsOnWater() {
    let world = sea(land: [tile(3, 3)])
    #expect(world.seaPath(from: tile(3, 3), to: tile(9, 9)) == nil)
    #expect(world.seaPath(from: tile(9, 9), to: tile(3, 3)) == nil)
    #expect(world.seaPath(from: tile(9, 9), to: tile(40, 9)) == nil)
}

@Test("A sea path to the tile itself is that tile")
func aSeaPathToTheTileItselfIsThatTile() {
    #expect(sea().seaPath(from: tile(5, 5), to: tile(5, 5)) == [tile(5, 5)])
}

@Test("A route needs no water stop on open water and one around a headland")
func waterStopsBetweenRouteStops() throws {
    let from = Waypoint.sea(position: Fixed2D(tile(2, 2))), to = Waypoint.sea(position: Fixed2D(tile(14, 2)))
    #expect(sea().waterStops(from: from, to: to) == [])

    let world = sea(land: (0 ... 11).map { tile(8, $0) })
    let stops = try #require(world.waterStops(from: from, to: to))
    #expect((1 ... 2).contains(stops.count))
    #expect(isClear([tile(2, 2)] + stops + [tile(14, 2)], in: world))

    let wall = sea(land: (0 ... 15).map { tile(8, $0) })
    #expect(wall.waterStops(from: from, to: to) == nil)
}
