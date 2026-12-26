import Testing
@testable import CityCore

// Scenarios from openspec/changes/join-roads-as-drawn (road-network /
// A building uses any road beside it; warehouses-and-logistics / Every
// road beside a producer counts as its road).

/// A world with a sawmill and the store its planks should reach.
private struct SawmillTown {
    var world: World
    let sawmill: EntityID
    let store: EntityID
}

/// The small test map: a sawmill with 10 wood, a warehouse on the road
/// along y = 5, and with `stub` one dead road tile north of the sawmill.
private func stubbedSawmill(stub: Bool) -> SawmillTown {
    var world = joinedWorld(height: 12)
    let sawmill = SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 3, y: 3), in: &world)
    world.stockpiles[sawmill]?.deposit(.wood, amount: 10)
    if stub { layRoads([TileCoordinate(x: 3, y: 2)], in: &world) }
    layRoads(row(5, 3 ... 16), in: &world)
    let warehouse = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 14, y: 6), in: &world)
    return SawmillTown(world: world, sawmill: sawmill, store: warehouse)
}

@Test("scenario: a dead stub does not cut a producer off", arguments: [false, true])
func scenarioADeadStubDoesNotCutAProducerOff(stub: Bool) {
    var town = stubbedSawmill(stub: stub)
    #expect(town.world.buildingIssues()[town.sawmill] == nil)
    town.world.run(3000)
    #expect(town.world.held(.planks, in: town.store) == 10)
    #expect(town.world.held(.planks, in: town.sawmill) == 0)
}

/// The sawmill of the playtest's saves, shifted by (-100, -155): the dead
/// road north of it and, as at tick 25200, the road from its east side with
/// a hole at (112, 167) and (113, 167). `closed` fills the hole.
private func playtestSawmill(closed: Bool) -> SawmillTown {
    var world = joinedWorld()
    let sawmill = SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 6, y: 8), in: &world)
    world.stockpiles[sawmill]?.deposit(.wood, amount: 10)
    layRoads(column(5, 5 ... 7) + [TileCoordinate(x: 6, y: 7)], in: &world)
    let fromSawmill = [(8, 9), (8, 10), (9, 9), (9, 10), (9, 11), (10, 10), (10, 11), (11, 11), (11, 12)]
    layRoads(fromSawmill.map { TileCoordinate(x: $0.0, y: $0.1) }, in: &world)
    let toCenter = column(13, 13 ... 14) + column(14, 14 ... 16) + column(15, 14 ... 17) + column(16, 12 ... 18)
        + column(17, 14 ... 16) + column(17, 18 ... 21) + row(18, 18 ... 20) + column(21, 18 ... 21)
    layRoads(toCenter, in: &world)
    if closed { layRoads(row(12, 12 ... 13), in: &world) }
    let center = SignatureFixture.inject(.townCenter, at: TileCoordinate(x: 18, y: 19), in: &world)
    return SawmillTown(world: world, sawmill: sawmill, store: center)
}

@Test("scenario: the playtest's sawmill delivers over its joined road", arguments: [false, true])
func scenarioThePlaytestsSawmillDeliversOverItsJoinedRoad(closed: Bool) {
    var town = playtestSawmill(closed: closed)
    #expect(town.world.buildingIssues()[town.sawmill] == (closed ? nil : .noRouteToStorage))
    town.world.run(3000)
    #expect(town.world.held(.planks, in: town.store) == (closed ? 10 : 0))
    #expect(town.world.held(.planks, in: town.sawmill) == (closed ? 0 : 10))
}

/// A farm between two separate roads: north along y = 2, south along y = 5.
private func farmBetweenTwoRoads() -> (world: World, farm: EntityID) {
    var world = joinedWorld()
    let farm = SignatureFixture.inject(.farm, at: TileCoordinate(x: 3, y: 3), in: &world)
    layRoads(row(2, 3 ... 12), in: &world)
    layRoads(row(5, 3 ... 12), in: &world)
    return (world, farm)
}

@Test("scenario: a building is no bridge")
func scenarioABuildingIsNoBridge() {
    var (world, farm) = farmBetweenTwoRoads()
    let warehouse = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 10, y: -1), in: &world)
    world.stockpiles[farm]?.deposit(.food, amount: 8)
    var paths = 0
    for _ in 0 ..< 200 {
        world.tick()
        for carrier in world.carriers.values {
            paths += 1
            #expect(carrier.path.allSatisfy { $0.y == 2 })
        }
    }
    #expect(paths > 0)
    #expect(world.held(.food, in: warehouse) > 0)
}

@Test("between two networks with a store, the shorter road wins, the same every run")
func twoStoreNetworksAreDeterministic() {
    func firstPath() -> [TileCoordinate] {
        var (world, farm) = farmBetweenTwoRoads()
        SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 13, y: 0), in: &world)
        SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 13, y: 5), in: &world)
        world.stockpiles[farm]?.deposit(.food, amount: 1)
        world.tick()
        return world.carriers.values.first?.path ?? []
    }
    let path = firstPath()
    #expect(!path.isEmpty)
    #expect(path == firstPath())
}

@Test("a producer's consumer on its second road is served")
func consumerOnTheSecondRoadIsServed() {
    var (world, farm) = farmBetweenTwoRoads()
    // Grain is no house need or material, so it goes straight to the mill.
    world.buildings[farm] = nil
    let grain = SignatureFixture.inject(.grainFarm, at: TileCoordinate(x: 3, y: 3), in: &world)
    let mill = SignatureFixture.inject(.windmill, at: TileCoordinate(x: 10, y: 6), in: &world)
    world.stockpiles[grain]?.deposit(.grain, amount: 1)
    world.tick()
    #expect(world.carriers.values.first?.mission.destination == mill)
}

@Test("scenario: a producer beside a dead stub and a joined road reports no issue", arguments: [false, true])
func scenarioAProducerBesideADeadStubReportsNoIssue(storeAsStub: Bool) {
    var world = joinedWorld()
    let farm = SignatureFixture.inject(.farm, at: TileCoordinate(x: 3, y: 3), in: &world)
    layRoads([TileCoordinate(x: 3, y: 2)], in: &world)
    layRoads(row(5, 3 ... 12), in: &world)
    SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 10, y: 6), in: &world)
    if storeAsStub { layRoads([TileCoordinate(x: 9, y: 6)], in: &world) }
    #expect(world.buildingIssues()[farm] == nil)
}

@Test("scenario: a store beside a dead stub still counts")
func scenarioAStoreBesideADeadStubStillCounts() {
    var world = joinedWorld()
    let farm = SignatureFixture.inject(.farm, at: TileCoordinate(x: 3, y: 3), in: &world)
    layRoads(row(5, 3 ... 12), in: &world)
    layRoads([TileCoordinate(x: 10, y: 1)], in: &world)
    let warehouse = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 10, y: 2), in: &world)
    #expect(world.buildingIssues()[farm] == nil)
    world.stockpiles[farm]?.deposit(.food, amount: 4)
    world.run(400)
    #expect(world.held(.food, in: warehouse) >= 4)
}

@Test("a port behind a stub still takes a shore town's goods")
func portBehindAStubStillTakesGoods() {
    var world = World.twoIslandsFixture()
    // West of the port's first tile: a dead tile. Its road starts south of that.
    layRoads([TileCoordinate(x: 7, y: 7)], in: &world)
    layRoads(column(7, 9 ... 11), in: &world)
    let port = SignatureFixture.inject(.port, at: TileCoordinate(x: 8, y: 7), in: &world)
    let farm = SignatureFixture.inject(.farm, at: TileCoordinate(x: 5, y: 10), in: &world)
    world.stockpiles[farm]?.deposit(.food, amount: 4)
    #expect(world.buildingIssues()[farm] == nil)
    world.run(400)
    #expect(world.held(.food, in: port) >= 4)
}

@Test("the first road of every side list is the first adjacent road", arguments: BuildingKind.allCases)
func firstAdjacentRoadsAgree(kind: BuildingKind) {
    let footprint = BuildingCatalog.spec(for: kind).footprint
    let anchor = TileCoordinate(x: 5, y: 5)
    let around = World.tilesAround(anchor: anchor, footprint: footprint)
    // Every suffix of the scan, so each tile is first once.
    for start in around.indices {
        var world = joinedWorld()
        layRoads(Array(around[start...]), in: &world)
        let first = world.anyAdjacentRoad(anchor: anchor, footprint: footprint)
        #expect(first == around[start])
        #expect(world.adjacentRoads(anchor: anchor, footprint: footprint).first == first)
    }
}

@Test("the roads beside a building follow every road change")
func roadsBesideFollowRoadChanges() {
    var world = joinedWorld()
    let anchor = TileCoordinate(x: 3, y: 3)
    let footprint = Footprint(width: 2, height: 2)
    func beside() -> [TileCoordinate] {
        Array(world.accessRoads(anchor: anchor, footprint: footprint))
    }
    let north = TileCoordinate(x: 3, y: 2)
    let south = TileCoordinate(x: 3, y: 5)
    #expect(beside().isEmpty)
    world.roadGraph.addRoad(at: south)
    #expect(beside() == [south])
    world.roadGraph.addRoad(at: north)
    #expect(beside() == [north, south])
    world.roadGraph.removeRoad(at: north)
    #expect(beside() == [south])
}

@Test("the roads kept beside footprints stay within their limit")
func keptFootprintsAreBounded() {
    let world = joinedWorld()
    let footprint = Footprint(width: 1, height: 1)
    for x in 0 ... RoadSearches.besideLimit {
        _ = world.accessRoads(anchor: TileCoordinate(x: x, y: 0), footprint: footprint)
    }
    #expect(world.roadGraph.searches.keptFootprints == 1)
}
