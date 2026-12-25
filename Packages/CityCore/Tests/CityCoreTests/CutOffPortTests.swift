import Testing
@testable import CityCore

// A port that loads nothing from the town says so. Spec:
// `warehouses-and-logistics` / A port cut off from the town reports it.

@Test("scenario: a port on its own road reports no route to storage")
func portOnItsOwnRoadReportsNoRoute() {
    var world = joinedWorld()
    let port = put(.port, 1, 8, in: &world)
    put(.townCenter, 10, 8, in: &world)
    layRoads(row(11, 1 ... 2) + row(11, 10 ... 12), in: &world)

    #expect(world.buildingIssues()[port] == .noRouteToStorage)
}

@Test("scenario: a joined port reports no issue")
func joinedPortReportsNoIssue() {
    var world = joinedWorld()
    let port = put(.port, 1, 8, in: &world)
    put(.townCenter, 10, 8, in: &world)
    layRoads(row(11, 1 ... 12), in: &world)

    #expect(world.buildingIssues()[port] == nil)
}

@Test("scenario: a colony port raises no false alarm")
func colonyPortRaisesNoFalseAlarm() {
    var world = joinedWorld()
    let port = put(.port, 1, 8, in: &world)
    put(.farm, 10, 9, in: &world)
    layRoads(row(11, 1 ... 12), in: &world)

    #expect(world.buildingIssues()[port] == nil)
    #expect(world.roadGap(of: port) == nil)
}

@Test("scenario: a colony port with a warehouse it cannot reach")
func colonyPortWithAnUnreachedWarehouse() {
    var world = joinedWorld()
    let port = put(.port, 1, 8, in: &world)
    put(.warehouse, 10, 8, in: &world)
    layRoads(row(11, 1 ... 2) + row(11, 10 ... 12), in: &world)

    #expect(world.buildingIssues()[port] == .noRouteToStorage)
}

@Test func aPortWithoutRoadOrBesideAGranaryReportsNothing() {
    var world = joinedWorld()
    let bare = put(.port, 1, 1, in: &world)
    let port = put(.port, 1, 8, in: &world)
    put(.townCenter, 10, 1, in: &world)
    layRoads(row(11, 1 ... 2), in: &world)

    // "No road" comes from the road marking, not from the issues.
    #expect(world.buildingIssues()[bare] == nil)
    #expect(world.buildingIssues()[port] == .noRouteToStorage)

    var granaryOnly = joinedWorld()
    let other = put(.port, 1, 8, in: &granaryOnly)
    put(.granary, 10, 9, in: &granaryOnly)
    layRoads(row(11, 1 ... 2), in: &granaryOnly)

    #expect(granaryOnly.buildingIssues()[other] == nil)
}
