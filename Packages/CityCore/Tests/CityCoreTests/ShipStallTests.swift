import Testing
@testable import CityCore

// The action a ship in port waits at. Spec: `sea-transport` / Dock timeout
// policy.

/// A route between the two ports, with its ship docked at `stop`.
private func route(
    atColony: [ManifestAction] = [], atHome: [ManifestAction] = [], stop: Int = 0,
    cargo: [Good: Int] = [:], isHomeRoute: Bool = false
) -> (sea: TwoIslands, ship: EntityID) {
    var sea = TwoIslands()
    let ship = sea.addShip(cargo: cargo)
    let id = EntityID(raw: 9100)
    sea.world.routes[id] = Route(
        id: id, waypoints: [.port(id: sea.colonyPort), .port(id: sea.homePort)],
        manifest: [sea.colonyPort: atColony, sea.homePort: atHome], speed: .one, state: .active,
        isHomeRoute: isHomeRoute
    )
    sea.world.ships[ship]?.routeID = id
    sea.world.ships[ship]?.waypointIdx = stop
    sea.world.ships[ship]?.state = .docked
    return (sea, ship)
}

private func stall(_ sea: TwoIslands, _ ship: EntityID) throws -> ManifestAction? {
    try sea.world.stalledAction(of: #require(sea.world.ships[ship]))?.action
}

@Test("scenario: a ship waits at the load its port has nothing for")
func scenarioAShipWaitsAtTheLoadItsPortHasNothingFor() throws {
    var (sea, ship) = route(atColony: [.loadUpTo(good: .hops, qty: 5)])
    #expect(try stall(sea, ship) == nil, "it has not tried yet")
    sea.run(1)
    #expect(try stall(sea, ship) == .loadUpTo(good: .hops, qty: 5))
    sea.store(5, .hops, in: sea.colonyPort)
    sea.run(1)
    #expect(try stall(sea, ship) == nil)
}

@Test("scenario: a ship waits at the unload its port has no room for")
func scenarioAShipWaitsAtTheUnloadItsPortHasNoRoomFor() throws {
    var (sea, ship) = route(atColony: [.unloadUpTo(good: .wood, qty: 5)], cargo: [.wood: 5])
    sea.store(10000, .wood, in: sea.colonyPort)
    sea.run(1)
    #expect(try stall(sea, ship) == .unloadUpTo(good: .wood, qty: 5))
    #expect(try sea.world.stalledAction(of: #require(sea.world.ships[ship]))?.rival == nil)
}

@Test("A paused route's ship waits for nothing")
func aPausedRoutesShipWaitsForNothing() throws {
    var (sea, ship) = route(atColony: [.loadUpTo(good: .hops, qty: 5)])
    sea.run(1)
    sea.world.routes[EntityID(raw: 9100)]?.state = .paused
    #expect(try stall(sea, ship) == nil)
}

@Test("scenario: a ship on a home route waits for what it came to load")
func scenarioAHomeRouteShipWaitsForWhatItCameToLoad() throws {
    var (sea, ship) = route(atColony: [.loadUpTo(good: .hops, qty: 40)], isHomeRoute: true)
    sea.run(1)
    #expect(try stall(sea, ship) == .loadUpTo(good: .hops, qty: 40))
}

@Test("scenario: a ship on a home route waits for room at home")
func scenarioAHomeRouteShipWaitsForRoomAtHome() throws {
    var (sea, ship) = route(stop: 1, cargo: [.wood: 5], isHomeRoute: true)
    sea.store(10000, .wood, in: sea.homePort)
    sea.run(1)
    guard case .unloadUpTo(.wood, _) = try stall(sea, ship) else {
        Issue.record("not waiting to unload wood")
        return
    }
}

@Test("A stall at a rival's port names the rival")
func aStallAtARivalsPortNamesTheRival() throws {
    var fixture = TradeFixture()
    fixture.setStock([.planks: 1000])
    let ship = fixture.dockShip(at: fixture.rivalPort, actions: [.unloadUpTo(good: .planks, qty: 1)], cargo: [.planks: 1])
    _ = fixture.dock()
    let stall = try fixture.world.stalledAction(of: #require(fixture.world.ships[ship]))
    #expect(stall?.action == .unloadUpTo(good: .planks, qty: 1))
    #expect(stall?.rival == 1)
}
