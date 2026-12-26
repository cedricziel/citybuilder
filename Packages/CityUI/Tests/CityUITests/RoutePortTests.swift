import Testing
@testable import CityCore
@testable import CityUI

// Ports by name in the route planner. Spec: `platform-shells` / Route mode.
// "A rival's port is picked by name" is in RouteModeTests.

private extension PortTown {
    var homePort: EntityID {
        id(at: Self.homePortSpot)
    }

    /// The planner with the colony's port as the first stop.
    func plan() throws -> RouteAuthoringViewModel {
        session.beginRouteAuthoring(from: colonyPort)
        return try #require(session.routeAuthoring)
    }

    /// Land from the top of the map to its bottom, between the two islands.
    func raiseWall() {
        for row in 0 ..< session.world.mapHeight {
            session.world.terrainGrid[row * session.world.mapWidth + 14] = .grass
        }
    }
}

@MainActor
@Test("scenario: a picked port brings its water stops")
func scenarioAPickedPortBringsItsWaterStops() throws {
    // The home port lies behind its island.
    let town = PortTown()
    let planner = try town.plan()

    town.session.addRouteStop(at: town.homePort, animated: false)
    #expect(planner.inProgressWaypoints.count > 2)
    #expect(planner.inProgressWaypoints.first == .port(id: town.colonyPort))
    #expect(planner.inProgressWaypoints.last == .port(id: town.homePort))
    #expect(planner.redSegments.isEmpty)

    planner.removeLastWaypoint()
    #expect(planner.inProgressWaypoints == [.port(id: town.colonyPort)])
}

@MainActor
@Test("Over open water a picked port is the only new stop")
func aPickedPortOverOpenWaterIsOneStop() throws {
    let town = PortTown()
    let second = town.add(.port, at: PortTown.secondPortSpot)
    let planner = try town.plan()
    town.session.addRouteStop(at: second, animated: false)
    #expect(planner.inProgressWaypoints == [.port(id: town.colonyPort), .port(id: second)])
}

@MainActor
@Test("Where no water leads, the picked port stands alone behind a red leg")
func aPickedPortWithoutAWayIsRed() throws {
    let town = PortTown()
    town.raiseWall()
    let planner = try town.plan()
    town.session.addRouteStop(at: town.homePort, animated: false)
    #expect(planner.inProgressWaypoints == [.port(id: town.colonyPort), .port(id: town.homePort)])
    #expect(planner.redSegments == [0])
}

@MainActor
@Test("The menu names your ports by island and leaves out the last stop")
func theMenuNamesPortsByIsland() throws {
    let town = PortTown()
    let planner = try town.plan()
    #expect(planner.portsToPick.map(\.name) == [town.homeName])
    town.session.addRouteStop(at: town.homePort, animated: false)
    #expect(planner.portsToPick.map(\.name) == [town.colonyName])

    town.add(.port, at: PortTown.secondPortSpot)
    town.session.step()
    #expect(planner.portsToPick.map(\.name).sorted() == ["\(town.colonyName) (8, 11)", "\(town.colonyName) (8, 7)"])
}

@MainActor
@Test("Without another port the menu is empty")
func theMenuIsEmptyWithoutAnotherPort() throws {
    let planner = try PortTown(homePort: false).plan()
    #expect(planner.portsToPick.isEmpty)
}
