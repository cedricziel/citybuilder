import Testing
@testable import CityCore

@Test("an island has a settlement site only while it is free to settle")
func anIslandHasASiteOnlyWhileItIsFree() {
    var world = SettlingSea.world()
    #expect(world.settlementSite(on: SettlingSea.near) == SettlingSea.nearSite)
    #expect(world.settlementSite(on: SettlingSea.far) == SettlingSea.farSite)
    #expect(world.settlementSite(on: SettlingSea.home) == nil)

    world.sendSettlers()
    #expect(world.settlementSite(on: SettlingSea.near) == SettlingSea.nearSite)
    world.sailOut()
    #expect(world.settlementSite(on: SettlingSea.near) == nil)
}

@Test("the settlers say about how many ticks they still need", arguments: [SettlingSea.dock, TileCoordinate(x: 60, y: 2)])
func theSettlersSayHowLongTheyNeed(dock: TileCoordinate) throws {
    var world = SettlingSea.world(dock: dock)
    #expect(world.settlerTicksLeft == nil)
    world.sendSettlers()
    let left = try #require(world.settlerTicksLeft)
    var sailed = 0
    while world.settlerVoyage != nil, sailed < 3000 {
        world.testRun(ticks: 1)
        sailed += 1
    }
    #expect(abs(sailed - left) <= 2, "\(sailed) sailed, \(left) said")
    #expect(world.settlerTicksLeft == nil)
}

@Test("an island no ship can get to is out of reach")
func anIslandNoShipCanGetToIsOutOfReach() {
    var world = SettlingSea.world()
    #expect(world.canSail(to: SettlingSea.near))
    #expect(!world.canSail(to: SettlingSea.home))

    world.islandGame?.islandsToSettle?[0].landingTile = nil
    #expect(!world.canSail(to: SettlingSea.near))
}

private extension World {
    /// Lands settlers on the island on offer.
    mutating func settleNext() {
        sendSettlers()
        sailOut()
    }

    mutating func buildPort(on island: IslandID) throws -> EntityID {
        try testPlace(.port, at: #require(harbour(on: island)), owner: .player)
    }

    /// A route that loads `good` at `port`, with the settlers' ship on it.
    mutating func take(_ good: Good, from port: EntityID, state: RouteState = .active) throws {
        let id = EntityID(raw: nextEntityRaw)
        nextEntityRaw &+= 1
        routes[id] = Route(
            id: id, waypoints: [.port(id: port)], manifest: [port: [.loadUpTo(good: good, qty: 40)]],
            speed: ShipClass.default.baseSpeed, state: state
        )
        let ship = try #require(playerShips.first { $0.routeID == nil })
        ships[ship.id]?.routeID = id
    }
}

@Test("a settled island needs a port, then a ship for its wood")
func aSettledIslandNeedsAPortThenAShipForItsWood() throws {
    var world = SettlingSea.world(money: 100_000)
    #expect(world.settlementNeed == nil)
    world.settleNext()
    #expect(world.settlementNeed == .port(SettlingSea.near))

    let port = try world.buildPort(on: SettlingSea.near)
    #expect(world.playerPort(on: SettlingSea.near)?.id == port)
    #expect(world.settlementNeed == .woodHome(SettlingSea.near, port: port))

    try world.take(.wood, from: port)
    #expect(world.settlementNeed == nil)
}

@Test("planks sawn over there bring the wood home too, other goods do not", arguments: [Good.planks, .food])
func planksBringTheWoodHomeToo(good: Good) throws {
    var world = SettlingSea.world(money: 100_000)
    world.settleNext()
    let port = try world.buildPort(on: SettlingSea.near)
    try world.take(good, from: port)
    #expect(world.settlementNeed == (good == .planks ? nil : .woodHome(SettlingSea.near, port: port)))
}

@Test("a route that stands still brings no wood home")
func aRouteThatStandsStillBringsNoWoodHome() throws {
    var world = SettlingSea.world(money: 100_000)
    world.settleNext()
    let port = try world.buildPort(on: SettlingSea.near)
    try world.take(.wood, from: port, state: .paused)
    #expect(world.settlementNeed == .woodHome(SettlingSea.near, port: port))

    let route = try #require(world.routes.keys.first)
    world.routes[route]?.state = .active
    #expect(world.settlementNeed == nil)

    // Bringing wood there is not taking it away.
    world.routes[route]?.manifest = [port: [.unloadUpTo(good: .wood, qty: 40)]]
    #expect(world.settlementNeed == .woodHome(SettlingSea.near, port: port))
    world.routes[route]?.manifest = [port: [.loadUpTo(good: .wood, qty: 40)]]

    for ship in world.playerShips {
        world.ships[ship.id]?.routeID = nil
    }
    #expect(world.settlementNeed == .woodHome(SettlingSea.near, port: port))
}

@Test("every settled island gets a port before any wood is asked for")
func everySettledIslandGetsAPortBeforeAnyWoodIsAskedFor() throws {
    var world = SettlingSea.world(money: 100_000)
    world.settleNext()
    _ = try world.buildPort(on: SettlingSea.near)
    world.settleNext()
    #expect(world.settlementNeed == .port(SettlingSea.far))
}
