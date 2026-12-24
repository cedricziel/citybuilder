import Testing
@testable import CityCore

// Spec: `sea-transport` / A home route keeps moving, A port gathers for its
// home route.

/// A home route for `goods`, with its ship docked at the colony port.
private func docked(_ goods: [Good], stock: [Good: Int] = [:], cargo: [Good: Int] = [:]) throws -> (sea: TwoIslands, ship: EntityID) {
    var sea = TwoIslands()
    let anchor = try #require(sea.world.buildings[sea.colonyPort]?.shipAnchor)
    let ship = sea.addShip(x: Int32(anchor.x), y: Int32(anchor.y), cargo: cargo)
    for good in goods {
        sea.store(1, good, in: sea.colonyPort)
        sea.bringHome(good)
        _ = sea.world.stockpiles[sea.colonyPort]?.withdraw(good, amount: 1)
    }
    sea.run(1)
    #expect(sea.world.ships[ship]?.state == .docked)
    for (good, amount) in stock {
        sea.store(amount, good, in: sea.colonyPort)
    }
    return (sea, ship)
}

// MARK: - A home route keeps moving

@Test("scenario: an empty store of wood does not hold the hops")
func scenarioAnEmptyStoreOfWoodDoesNotHoldTheHops() throws {
    for goods in [[Good.hops, .wood], [.wood, .hops]] {
        var (sea, ship) = try docked(goods, stock: [.hops: 10])
        sea.run(1)
        #expect(sea.world.ships[ship]?.cargo == [.hops: 10])
        #expect(sea.world.ships[ship]?.state == .sailing)
    }
}

@Test("scenario: a ship waits for the first harvest")
func scenarioAShipWaitsForTheFirstHarvest() throws {
    var (sea, ship) = try docked([.hops])
    sea.run(50)
    #expect(sea.world.ships[ship]?.state == .docked)
    sea.store(1, .hops, in: sea.colonyPort)
    sea.run(1)
    #expect(sea.world.ships[ship]?.cargo == [.hops: 1])
    #expect(sea.world.ships[ship]?.state == .sailing)
}

@Test("scenario: left-over cargo goes ashore")
func scenarioLeftOverCargoGoesAshore() throws {
    var (sea, ship) = try docked([.hops], stock: [.hops: 10], cargo: [.wood: 40])
    sea.run(300)
    #expect(sea.stock(.wood, in: sea.homePort) == 40)
    #expect(sea.stock(.hops, in: sea.homePort) == 10)
    #expect(sea.world.ships[ship]?.cargo.isEmpty == true)
}

@Test("scenario: an empty ship does not wait at home")
func scenarioAnEmptyShipDoesNotWaitAtHome() throws {
    var (sea, ship) = try docked([.hops])
    let route = try #require(sea.world.routes.values.first)
    let berth = sea.world.waypointPosition(.port(id: sea.homePort))
    sea.world.ships[ship]?.position = berth
    sea.world.ships[ship]?.waypointIdx = try #require(route.waypoints.firstIndex(of: .port(id: sea.homePort)))
    sea.run(1)
    #expect(sea.world.ships[ship]?.state == .sailing)
}

@Test("A home route gives up waiting after the dock timeout")
func aHomeRouteGivesUpWaitingAfterTheDockTimeout() throws {
    var (sea, ship) = try docked([.hops])
    sea.world.ships[ship]?.dockedTicksWaited = World.shipDockTimeout - 2
    sea.run(1)
    #expect(sea.world.ships[ship]?.state == .docked)
    sea.run(1)
    #expect(sea.world.ships[ship]?.state == .sailing)
}

// MARK: - A port gathers for its home route

/// A warehouse or town center on the port's road, and a home route for `good`.
private func gathering(_ good: Good, _ amount: Int, from kind: BuildingKind) -> (sea: TwoIslands, store: EntityID) {
    var sea = TwoIslands()
    let store = sea.add(kind, at: TileCoordinate(x: 4, y: 4))
    sea.addPortRoad()
    sea.addShip()
    sea.store(amount, good, in: store)
    sea.bringHome(good)
    return (sea, store)
}

@Test("scenario: wood walks from the town center to the ship")
func scenarioWoodWalksFromTheTownCenterToTheShip() {
    var (sea, store) = gathering(.wood, 20, from: .townCenter)
    #expect(sea.world.routes.count == 1)
    sea.run(3000)
    #expect(sea.stock(.wood, in: store) == 0)
    #expect(sea.stock(.wood, in: sea.homePort) > 0)
}

@Test("scenario: stopping the route stops the carriers")
func scenarioStoppingTheRouteStopsTheCarriers() throws {
    var (sea, store) = gathering(.wood, 40, from: .warehouse)
    sea.run(20)
    #expect(sea.stock(.wood, in: store) < 40)
    try sea.world.pendingCommands.append(.deleteRoute(id: #require(sea.world.routes.keys.first)))
    sea.run(1)
    let left = sea.stock(.wood, in: store)
    sea.run(200)
    #expect(sea.stock(.wood, in: store) == left)
}

@Test("scenario: a town keeps what its houses eat")
func scenarioATownKeepsWhatItsHousesEat() {
    var (sea, center) = gathering(.food, 30, from: .townCenter)
    let house = sea.add(.house, at: TileCoordinate(x: 5, y: 8))
    sea.world.populations[house, default: HousePopulation()].population = 4
    let reserve = sea.world.hubReserves(service: sea.world.hubService())[center]?[.food] ?? 0
    #expect(reserve > 0)
    sea.run(600)
    let atSea = sea.world.ships.values.reduce(0) { $0 + ($1.cargo[.food] ?? 0) }
    let taken = sea.stock(.food, in: sea.colonyPort) + atSea + sea.stock(.food, in: sea.homePort)
    #expect(taken > 0)
    #expect(taken <= 30 - reserve)
}

@Test("The determinism fixture lands wood and hops at home")
func theDeterminismFixtureLandsWoodAndHopsAtHome() throws {
    var world = World.homeRouteFixture()
    for _ in 0 ..< 1500 {
        _ = world.tick()
    }
    let port = try #require(world.occupiedTiles[TileCoordinate(x: 24, y: 7)])
    for good in [Good.wood, .hops] {
        #expect((world.stockpiles[port]?.quantity(of: good) ?? 0) > 0)
    }
}
