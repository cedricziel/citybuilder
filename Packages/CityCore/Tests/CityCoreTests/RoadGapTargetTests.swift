import Testing
@testable import CityCore

// Which buildings have a link to show, and where it leads.

@Test func aHouseIsLinkedToAMarketHubNotToAWarehouse() {
    var world = joinedWorld()
    let house = put(.house, 2, 2, in: &world)
    put(.warehouse, 8, 1, in: &world)
    let market = put(.marketplace, 2, 10, in: &world)
    layRoads(row(4, 2 ... 3) + row(4, 8 ... 10) + row(9, 2 ... 3), in: &world)

    #expect(world.roadGap(of: house)?.target == RoadGap.Target(id: market, kind: .marketplace))
}

@Test func aStoreWithoutRoadIsLinkedToATileBesideIt() {
    var world = joinedWorld()
    let townCenter = put(.townCenter, 10, 1, in: &world)
    let house = put(.house, 10, 8, in: &world)

    let gap = world.roadGap(of: house)

    #expect(gap?.tiles == column(10, 4 ... 7).reversed())
    #expect(gap?.joinedRoad == [])
    #expect(gap?.target.id == townCenter)
}

@Test func aCutOffPortIsLinkedToTheTownNotToAnotherPort() {
    var world = joinedWorld()
    let port = put(.port, 1, 8, in: &world)
    put(.port, 6, 8, in: &world)
    let townCenter = put(.townCenter, 14, 8, in: &world)
    layRoads(row(11, 1 ... 2) + row(11, 6 ... 7) + row(11, 14 ... 16), in: &world)

    #expect(world.roadGap(of: port)?.target.id == townCenter)
}

@Test func aForesterWithoutRoadHasALinkLikeAnyBuilding() {
    var world = joinedWorld()
    put(.townCenter, 10, 1, in: &world)
    layRoads(row(4, 10 ... 12), in: &world)
    let forester = put(.forester, 10, 7, in: &world)

    #expect(world.roadGap(of: forester)?.tiles.count == 2)
}

@Test func aBuildingWithoutARoadProblemHasNoLink() {
    let layout = gapBehindAWatchtower()
    var world = layout.world
    let (sawmill, townCenter) = (layout.sawmill, layout.townCenter)
    let watch = put(.fireWatch, 5, 5, in: &world)
    let site = SignatureFixture.inject(.sawmill, at: at(2, 4), in: &world, state: .constructing)
    let rival = SignatureFixture.inject(.sawmill, at: at(14, 14), in: &world, owner: .rival(0))
    let road = world.occupiedTiles[at(0, 3)]

    #expect(world.roadGap(of: townCenter) == nil)
    // Beside a road, with nothing to fetch or deliver.
    #expect(world.roadGap(of: watch) == nil)
    #expect(world.roadGap(of: site) == nil)
    #expect(world.roadGap(of: rival) == nil)
    #expect(road.flatMap(world.roadGap(of:)) == nil)
    #expect(world.roadGap(of: EntityID(raw: 9999)) == nil)
    #expect(world.roadGap(of: sawmill) != nil)
}

@Test func nothingToLinkToOnItsIslandMeansNoLink() {
    var world = joinedWorld()
    for tile in column(12, 0 ... 23) {
        world.terrainGrid[tile.y * world.mapWidth + tile.x] = .water
    }
    world.islands = IslandDetector.detectIslands(
        width: 24, height: 24, terrain: world.terrainGrid, mapHeightForClimate: 24, seed: 1
    )
    put(.townCenter, 1, 1, in: &world)
    let colonyFarm = put(.farm, 16, 8, in: &world)

    #expect(world.roadGap(of: colonyFarm) == nil)
}

@Test func aWayNeverStepsOntoAnotherIsland() {
    let layout = roadsAcrossAGap()
    var world = layout.world
    // An islet across a channel, and a wall that makes the search flood.
    for tile in column(1, 0 ... 23) {
        world.terrainGrid[tile.y * world.mapWidth + tile.x] = .water
    }
    world.islands = IslandDetector.detectIslands(
        width: 24, height: 24, terrain: world.terrainGrid, mapHeightForClimate: 24, seed: 1
    )
    for y in stride(from: 0, to: 24, by: 2) {
        put(.house, 8, y, in: &world)
    }

    let gap = world.roadGap(of: layout.sawmill)

    #expect(gap?.blocked.count == 2)
    #expect(gap?.tiles.allSatisfy { $0.x > 1 } == true)
}

@Test func theQueryLeavesTheWorldAsItWas() {
    let layout = gapBehindAWatchtower()
    let world = layout.world
    let sawmill = layout.sawmill
    let before = world

    _ = world.roadGap(of: sawmill)

    #expect(world.buildings == before.buildings)
    #expect(world.roadGraph.roadTiles == before.roadGraph.roadTiles)
    #expect(world.economy.balance == before.economy.balance)
}
