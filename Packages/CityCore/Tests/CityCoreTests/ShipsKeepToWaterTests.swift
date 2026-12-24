import Testing
@testable import CityCore

// Spec: `sea-transport` / Ships keep to the water.

struct ShipsKeepToWaterTests {
    private func isDry(_ ship: Ship, in world: World) -> Bool {
        let tile = ship.position.tile
        return world.terrainGrid[tile.y * world.mapWidth + tile.x] != .water
    }

    /// Runs until the ship is in `state` and returns the land tiles it crossed.
    private func landCrossed(
        by ship: EntityID, in islands: inout TwoIslands, until state: ShipState, within ticks: Int = 2000
    ) throws -> [TileCoordinate] {
        var crossed: [TileCoordinate] = []
        for _ in 0 ..< ticks {
            islands.run(1)
            let now = try #require(islands.world.ships[ship])
            if isDry(now, in: islands.world) { crossed.append(now.position.tile) }
            if now.state == state { return crossed }
        }
        Issue.record("the ship never became \(state)")
        return crossed
    }

    private func water(_ x: Int, _ y: Int) -> Waypoint {
        .sea(position: Fixed2D(TileCoordinate(x: x, y: y)))
    }

    @Test("scenario: a returning ship sails around an island")
    func returningShip() throws {
        var islands = TwoIslands(homePort: false)
        let ship = islands.addShip(x: 27, y: 8)
        islands.world.ships[ship]?.turnBack()
        #expect(try landCrossed(by: ship, in: &islands, until: .idle).isEmpty)
        #expect(islands.world.ships[ship]?.position == islands.world.waypointPosition(.port(id: islands.colonyPort)))
    }

    @Test("scenario: a ship joins an ordinary route around an island")
    func joiningAnOrdinaryRoute() throws {
        var islands = TwoIslands()
        let ship = islands.addShip(x: 27, y: 8)
        islands.world.applyCreateRoute(
            waypoints: [.port(id: islands.colonyPort), water(12, 2), water(27, 2), .port(id: islands.homePort)],
            manifest: [:], speed: .one
        )
        let route = try #require(islands.world.routes.keys.first)
        islands.world.applyAssignShipToRoute(shipID: ship, routeID: route)
        #expect(try landCrossed(by: ship, in: &islands, until: .docked).isEmpty)

        // From the last stop back to the first the validator checks nothing.
        var crossed: [TileCoordinate] = []
        for _ in 0 ..< 400 {
            islands.run(1)
            let now = try #require(islands.world.ships[ship])
            if isDry(now, in: islands.world) { crossed.append(now.position.tile) }
        }
        #expect(crossed.isEmpty)
        #expect(islands.world.ships[ship]?.routeID == route)
    }

    @Test("scenario: no water leads to a port")
    func noWaterLeadsToAPort() throws {
        var islands = TwoIslands()
        islands.world.terrainGrid[6 * islands.world.mapWidth + 18] = .water
        let ship = islands.addShip(x: 18, y: 6)
        islands.world.ships[ship]?.turnBack()
        islands.run(1)
        let now = try #require(islands.world.ships[ship])
        #expect(now.state == .idle)
        #expect(now.position == Fixed2D(TileCoordinate(x: 18, y: 6)))
    }

    @Test("a ship that no water joins to its route stays where it is")
    func noWaterLeadsToTheRoute() throws {
        var islands = TwoIslands()
        islands.world.terrainGrid[6 * islands.world.mapWidth + 18] = .water
        let ship = islands.addShip(x: 18, y: 6)
        islands.world.applyCreateRoute(
            waypoints: [.port(id: islands.colonyPort), water(12, 2), water(27, 2), .port(id: islands.homePort)],
            manifest: [:], speed: .one
        )
        let route = try #require(islands.world.routes.keys.first)
        islands.world.applyAssignShipToRoute(shipID: ship, routeID: route)
        islands.run(5)
        let now = try #require(islands.world.ships[ship])
        #expect(now.state == .idle)
        #expect(now.routeID == nil)
        #expect(now.position == Fixed2D(TileCoordinate(x: 18, y: 6)))
    }

    @Test("scenario: stop and bring home again over land")
    func stopAndBringHomeOverLand() throws {
        var islands = TwoIslands()
        islands.store(12, .hops, in: islands.colonyPort)
        let ship = islands.addShip(x: 20, y: 7)
        islands.world.ships[ship]?.turnBack()
        #expect(islands.world.homeOffer(from: islands.colonyPort).obstacle == nil)
        islands.bringHome(.hops)
        #expect(islands.world.homeRoute(from: islands.colonyPort) != nil)
        let crossed = try landCrossed(by: ship, in: &islands, until: .docked)
        #expect(crossed.count < 20, "it leaves the land by the nearest shore")
    }

    @Test("a stopped ship finds its way to the port after the way it was on")
    func stoppedOnTheWay() throws {
        for ticks in stride(from: 5, through: 200, by: 15) {
            var islands = TwoIslands()
            islands.store(12, .hops, in: islands.colonyPort)
            let ship = islands.addShip(x: 20, y: 13)
            islands.bringHome(.hops)
            islands.run(ticks)
            let route = try #require(islands.world.homeRoute(from: islands.colonyPort)).id
            islands.world.applyDeleteRoute(id: route)
            #expect(try landCrossed(by: ship, in: &islands, until: .idle).isEmpty, "stopped after \(ticks) ticks")
        }
    }
}
