import Testing
@testable import CityCore

// A port without a road is worth a link of its own: joined to it, a building
// has a store, and the port then asks for the road to the town.

private struct PortByTheGarden {
    var world: World
    let garden: EntityID
    let port: EntityID
    let townCenter: EntityID
}

/// A port without a road one tile left of a garden, and a town center on a
/// road far from both.
private func portByTheGarden() -> PortByTheGarden {
    var world = joinedWorld()
    let port = put(.port, 2, 8, in: &world)
    let garden = put(.hopGarden, 5, 8, in: &world)
    let townCenter = put(.townCenter, 12, 1, in: &world)
    layRoads(row(4, 12 ... 14), in: &world)
    return PortByTheGarden(world: world, garden: garden, port: port, townCenter: townCenter)
}

@Test("scenario: a port without a road is nearer than the town")
func aPortWithoutRoadIsNearerThanTheTown() {
    let layout = portByTheGarden()

    let gap = layout.world.roadGap(of: layout.garden)

    #expect(gap?.tiles == [at(4, 8)])
    #expect(gap?.target == RoadGap.Target(id: layout.port, kind: .port))
    #expect(gap?.joinedRoad == [])
}

@Test func theLinkToAPortLeadsOnFromThePortToTheTown() throws {
    let layout = portByTheGarden()
    var world = layout.world
    try layRoads(#require(world.roadGap(of: layout.garden)).tiles, in: &world)

    #expect(world.buildingIssues()[layout.port] == .noRouteToStorage)
    let onward = try #require(world.roadGap(of: layout.port))
    #expect(onward.target.id == layout.townCenter)
    layRoads(onward.tiles, in: &world)

    #expect(world.buildingIssues()[layout.port] == nil)
    #expect(world.roadGap(of: layout.garden) == nil)
}

@Test func aFarmBesideARoadlessWarehouseIsLedToTheTown() {
    var world = joinedWorld()
    put(.warehouse, 2, 8, in: &world)
    let farm = put(.farm, 6, 8, in: &world)
    let townCenter = put(.townCenter, 14, 1, in: &world)
    layRoads(row(4, 14 ... 16), in: &world)

    let gap = world.roadGap(of: farm)

    #expect(gap?.target.id == townCenter)
    #expect((gap?.tiles.count ?? 0) > 1)
}

@Test func aRoadlessPortTooFarToReachDoesNotHideTheTownsRoad() {
    var world = joinedWorld(width: 200, height: 12)
    put(.port, 2, 4, in: &world)
    let sawmill = put(.sawmill, 80, 4, in: &world)
    put(.townCenter, 180, 0, in: &world)
    layRoads(row(3, 180 ... 182), in: &world)

    let gap = world.roadGap(of: sawmill)

    #expect(gap?.tiles == [])
    #expect(gap?.joinedRoad == row(3, 180 ... 182))
}
