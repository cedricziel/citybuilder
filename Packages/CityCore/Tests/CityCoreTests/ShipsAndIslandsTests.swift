import Testing
@testable import CityCore

// Spec: `platform-shells` / Ships and islands, A ship that waits too long. What
// the list is told; the list itself is CityUI's.

private extension TwoIslands {
    var home: IslandID {
        world.tileToIslandMap()[TwoIslands.homePortSpot] ?? 0
    }

    var colony: IslandID {
        world.tileToIslandMap()[TwoIslands.colonyPortSpot] ?? 0
    }

    mutating func addHouse(at anchor: TileCoordinate, residents: UInt32, owner: Owner = .player) {
        let house = SignatureFixture.inject(.house, at: anchor, in: &world)
        world.buildings[house]?.owner = owner
        world.populations[house] = HousePopulation()
        world.populations[house]?.population = residents
    }

    func place(_ island: IslandID) throws -> IslandPlace {
        try #require(world.islandPlaces.first { $0.islandID == island })
    }

    /// The only ship, on a home route from the colony with hops to load.
    mutating func sailForHops() throws -> (ship: EntityID, route: RouteID) {
        let ship = addShip()
        store(40, .hops, in: colonyPort)
        bringHome(.hops)
        return try (ship, #require(world.ships[ship]?.routeID))
    }

    mutating func seatRival(on island: IslandID) {
        world.testSeatRival()
        let seated = world.rivals[0]
        world.rivals[0] = RivalTown(
            id: seated.id, name: seated.name, islandID: island, culture: seated.culture, colour: seated.colour,
            age: seated.age, treasury: 0, townCenterID: seated.townCenterID, ai: seated.ai
        )
    }
}

// MARK: - The islands

@Test("Home comes first, then the colony, with the residents of each and where hops grow")
func islandsInOrder() throws {
    var sea = TwoIslands.islandGame()
    SignatureFixture.inject(.townCenter, at: TileCoordinate(x: 17, y: 8), in: &sea.world)
    sea.addHouse(at: TileCoordinate(x: 17, y: 5), residents: 5)
    sea.addHouse(at: TileCoordinate(x: 20, y: 5), residents: 3)
    #expect(sea.world.islandPlaces.map(\.islandID) == [sea.home, sea.colony])
    let home = try sea.place(sea.home), colony = try sea.place(sea.colony)
    #expect(home.isHome && home.hasTownCenter && !home.growsLuxury)
    #expect(home.residents == 8)
    #expect(home.focus == TileCoordinate(x: 18, y: 9))
    #expect(!colony.isHome && colony.growsLuxury)
    #expect(colony.residents == 0)
}

@Test("An island with buildings but no town center is listed at its oldest building, an empty one is not")
func islandWithoutATownCenter() throws {
    var sea = TwoIslands.islandGame()
    sea.add(.hopGarden, at: TileCoordinate(x: 3, y: 3))
    let colony = try sea.place(sea.colony)
    let port = try #require(sea.world.buildings[sea.colonyPort])
    #expect(!colony.hasTownCenter)
    #expect(port.footprint.tiles(anchor: port.anchor).contains(colony.focus))
    let bare = World.twoIslandsFixture()
    #expect(bare.islandPlaces.isEmpty)
}

@Test("A port anchored in the sea belongs to its island")
func portAnchoredInTheSea() throws {
    var sea = TwoIslands.islandGame()
    let spot = TileCoordinate(x: 1, y: 7)
    #expect(sea.world.islandID(at: spot) == nil)
    sea.world.buildings[sea.colonyPort] = nil
    sea.colonyPort = SignatureFixture.inject(.port, at: spot, in: &sea.world)
    #expect(try sea.place(sea.colony).owner == .player)
    let ship = sea.addShip()
    #expect(sea.world.shipErrands[ship] == .atAnchor(portsMissingOn: []))
}

@Test("A rival's island comes last and counts only the rival's residents")
func rivalAndPlayerOnOneIsland() throws {
    var sea = TwoIslands.islandGame()
    sea.addHouse(at: TileCoordinate(x: 3, y: 3), residents: 4)
    sea.addHouse(at: TileCoordinate(x: 3, y: 10), residents: 7, owner: .rival(1))
    #expect(try sea.place(sea.colony).residents == 4)
    sea.seatRival(on: sea.colony)
    let shared = try sea.place(sea.colony)
    #expect(shared.owner == .rival(1))
    #expect(shared.residents == 7)
    #expect(sea.world.islandPlaces.map(\.islandID) == [sea.home, sea.colony])
}

@Test("Every culture's luxury grows on the colony only, and nowhere outside an island game", arguments: Culture.allCases)
func whereTheLuxuryGrows(culture: Culture) throws {
    var sea = TwoIslands.islandGame()
    sea.world.culture = culture
    let climate = try #require(culture.luxuryChain.garden.climate)
    for index in sea.world.islands.indices {
        sea.world.islands[index].climate = sea.world.islands[index].id == sea.colony ? climate : climate.other
    }
    #expect(sea.world.islandPlaces.map(\.growsLuxury) == [false, true])
    sea.world.islandGame = nil
    #expect(sea.world.islandPlaces.map(\.growsLuxury) == [false, false])
}

// MARK: - The ships

@Test("scenario: a free ship is easy to spot")
func scenarioAFreeShipIsEasyToSpot() {
    var sea = TwoIslands.islandGame()
    let ship = sea.addShip()
    let rivals = sea.addShip(9001)
    sea.world.ships[rivals]?.owner = .rival(1)
    #expect(sea.world.shipErrands == [ship: .atAnchor(portsMissingOn: [])])
}

@Test("scenario: the ship's row says what is missing")
func scenarioTheShipsRowSaysWhatIsMissing() {
    var sea = TwoIslands.islandGame()
    let ship = sea.addShip()
    sea.world.buildings[sea.colonyPort]?.owner = .rival(1)
    #expect(sea.world.shipErrands[ship] == .atAnchor(portsMissingOn: [sea.colony]))
    sea.world.buildings[sea.homePort] = nil
    #expect(sea.world.shipErrands[ship] == .atAnchor(portsMissingOn: [sea.home, sea.colony]))
    sea.world.buildings[sea.colonyPort]?.owner = .player
    sea.world.buildings[sea.colonyPort]?.state = .constructing
    #expect(sea.world.shipErrands[ship] == .atAnchor(portsMissingOn: [sea.home]))
    sea.world.islandGame = nil
    #expect(sea.world.shipErrands[ship] == .atAnchor(portsMissingOn: []))
}

@Test("When the crop grows at home, home is named once")
func portMissingAtHomeOnly() {
    var sea = TwoIslands.islandGame(homePort: false)
    let ship = sea.addShip()
    for index in sea.world.islands.indices {
        sea.world.islands[index].climate = sea.world.islands[index].id == sea.home ? .temperate : .tropical
    }
    #expect(sea.world.shipErrands[ship] == .atAnchor(portsMissingOn: [sea.home]))
}

@Test("scenario: a ship says what it does")
func scenarioAShipSaysWhatItDoes() throws {
    var sea = TwoIslands.islandGame()
    let (ship, route) = try sea.sailForHops()
    var seen: [ShipErrand] = []
    for _ in 0 ..< 600 {
        let errand = try #require(sea.world.shipErrands[ship])
        if seen.last != errand { seen.append(errand) }
        if errand == .sailing(from: sea.colony, to: sea.home, route: route) {
            #expect(sea.world.ships[ship]?.cargo == [.hops: 40])
        }
        _ = sea.world.tick()
    }
    let trip: [ShipErrand] = [
        .sailing(from: nil, to: sea.colony, route: route), .inPort(on: sea.colony, route: route),
        .sailing(from: sea.colony, to: sea.home, route: route), .inPort(on: sea.home, route: route)
    ]
    #expect(Array(seen.prefix(5)) == trip + [trip[0]])
}

@Test("A paused route holds the ship, and its errand stays")
func pausedRouteKeepsTheErrand() throws {
    var sea = TwoIslands.islandGame()
    let (ship, route) = try sea.sailForHops()
    sea.world.pendingCommands.append(.setRoutePaused(id: route, paused: true))
    sea.run(5)
    #expect(sea.world.routes[route]?.state == .paused)
    #expect(sea.world.shipErrands[ship] == .sailing(from: nil, to: sea.colony, route: route))
}

@Test("A ship that gets a route with cargo on board names no port it never left")
func aLoadedShipOnANewRouteNamesNoOrigin() throws {
    var sea = TwoIslands.islandGame()
    let ship = sea.addShip(cargo: [.wood: 5])
    sea.store(40, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    let route = try #require(sea.world.routes.keys.first)
    #expect(sea.world.shipErrands[ship] == .sailing(from: nil, to: sea.colony, route: route))
}

@Test("A ship turns back when its route is deleted, breaks or has no port left")
func shipTurnsBack() throws {
    var sea = TwoIslands.islandGame()
    let (ship, route) = try sea.sailForHops()
    let sailing = sea.world

    sea.world.pendingCommands.append(.deleteRoute(id: route))
    sea.run(1)
    #expect(sea.world.shipErrands[ship] == .turningBack)

    sea.world = sailing
    sea.world.routes[route]?.state = .broken(reason: .fewerThanTwoPorts)
    #expect(sea.world.shipErrands[ship] == .turningBack)

    sea.world = sailing
    sea.world.routes[route]?.waypoints = []
    #expect(sea.world.shipErrands[ship] == .turningBack)
}
