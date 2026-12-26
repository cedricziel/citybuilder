import Foundation
import Testing
@testable import CityCore

@Test("scenario: two tiles behind a watchtower")
func linkBehindAWatchtower() {
    let layout = gapBehindAWatchtower()
    let (world, sawmill, townCenter) = (layout.world, layout.sawmill, layout.townCenter)

    let gap = world.roadGap(of: sawmill)

    #expect(gap?.tiles == [at(4, 3), at(5, 3)])
    #expect(gap?.cost == 10)
    #expect(gap?.target == RoadGap.Target(id: townCenter, kind: .townCenter))
    #expect(gap?.ownRoad == row(3, 0 ... 3))
    #expect(gap?.joinedRoad == row(4, 5 ... 9))
    #expect(gap?.blocked == [])
}

@Test("scenario: a building without any road")
func linkFromAHouseWithoutRoad() {
    var world = joinedWorld()
    put(.townCenter, 10, 1, in: &world)
    layRoads(row(4, 10 ... 12), in: &world)
    let house = put(.house, 10, 8, in: &world)

    let gap = world.roadGap(of: house)

    #expect(gap?.tiles == [at(10, 7), at(10, 6), at(10, 5)])
    #expect(gap?.ownRoad == [])
    #expect(gap?.joinedRoad == row(4, 10 ... 12))
}

@Test("scenario: a port without a road")
func linkFromAPortWithoutRoad() {
    var world = joinedWorld()
    put(.townCenter, 1, 0, in: &world)
    layRoads(row(3, 1 ... 3), in: &world)
    let port = put(.port, 1, 8, in: &world)

    let gap = world.roadGap(of: port)

    #expect(gap?.tiles == column(1, 4 ... 7).reversed())
    #expect(gap?.joinedRoad == row(3, 1 ... 3))
}

@Test("scenario: building the link solves the issue")
func buildingTheLinkSolvesTheIssue() throws {
    let layout = gapBehindAWatchtower()
    var world = layout.world
    let sawmill = layout.sawmill
    #expect(world.buildingIssues()[sawmill] == .noRouteToStorage)

    let gap = try #require(world.roadGap(of: sawmill))
    layRoads(gap.tiles, in: &world)
    world.run(1)

    #expect(world.buildingIssues()[sawmill] != .noRouteToStorage)
    #expect(world.roadGap(of: sawmill) == nil)
}

@Test("scenario: the link goes around a farm")
func linkGoesAroundAFarm() throws {
    let layout = roadsAcrossAGap()
    var world = layout.world
    let sawmill = layout.sawmill
    let farm = put(.farm, 8, 9, in: &world)

    let gap = try #require(world.roadGap(of: sawmill))

    #expect(gap.tiles.count == 7)
    #expect(gap.blocked.isEmpty)
    #expect(gap.tiles.allSatisfy { world.occupiedTiles[$0] != farm })
    #expect(isWay(gap.tiles, from: gap.ownRoad, to: gap.joinedRoad))
}

@Test("scenario: the same world gives the same link")
func sameWorldSameLink() throws {
    var world = joinedWorld()
    let sawmill = put(.sawmill, 2, 8, in: &world)
    put(.townCenter, 8, 14, in: &world)
    layRoads(row(10, 2 ... 4) + row(13, 7 ... 9), in: &world)
    let loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))

    let gap = try #require(world.roadGap(of: sawmill))

    #expect(gap.tiles == [at(5, 10), at(6, 10), at(7, 10), at(7, 11), at(7, 12)])
    #expect(world.roadGap(of: sawmill) == gap)
    #expect(loaded.roadGap(of: sawmill) == gap)
}

@Test("scenario: a row of houses closes the way")
func houseRowClosesTheWay() throws {
    let layout = roadsAcrossAGap()
    var world = layout.world
    let sawmill = layout.sawmill
    for y in stride(from: 0, to: 24, by: 2) where y != 12 {
        put(.house, 8, y, in: &world)
    }
    // One thin spot, two rows down.
    put(.fireWatch, 8, 12, in: &world)
    put(.fireWatch, 8, 13, in: &world)

    let gap = try #require(world.roadGap(of: sawmill))

    #expect(gap.blocked == [RoadGap.Blocked(tile: at(8, 12), reason: .tileOccupied)])
    #expect(gap.tiles.contains(at(8, 12)))
    #expect(isWay(gap.tiles, from: gap.ownRoad, to: gap.joinedRoad))
}

@Test("scenario: water closes the way")
func channelClosesTheWay() throws {
    let layout = roadsAcrossAGap(height: 50)
    var world = layout.world
    let sawmill = layout.sawmill
    // Open only far down, so the island stays one and going around is
    // longer than any link.
    for tile in column(8, 0 ... 48) {
        world.terrainGrid[tile.y * world.mapWidth + tile.x] = .water
    }
    world.islands = IslandDetector.detectIslands(
        width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid,
        mapHeightForClimate: world.mapHeight, seed: 1
    )

    let gap = try #require(world.roadGap(of: sawmill))

    #expect(gap.blocked == [RoadGap.Blocked(tile: at(8, 10), reason: .terrainNotBuildable)])
    #expect(gap.tiles == row(10, 7 ... 11))
}

@Test("scenario: too far apart")
func tooFarApartHasNoTiles() {
    var world = joinedWorld(width: 90, height: 8)
    let sawmill = put(.sawmill, 1, 1, in: &world)
    let townCenter = put(.townCenter, 80, 0, in: &world)
    layRoads(row(3, 1 ... 3) + row(3, 80 ... 82), in: &world)

    let gap = world.roadGap(of: sawmill)

    #expect(gap?.tiles == [])
    #expect(gap?.cost == 0)
    #expect(gap?.blocked == [])
    #expect(gap?.ownRoad == row(3, 1 ... 3))
    #expect(gap?.joinedRoad == row(3, 80 ... 82))
    #expect(gap?.target.id == townCenter)
}
