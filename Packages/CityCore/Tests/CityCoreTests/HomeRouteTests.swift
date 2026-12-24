import Foundation
import Testing
@testable import CityCore

// Spec: `sea-transport` / What a port can bring home, Bring a good home.

// MARK: - What a port can bring home

@Test("scenario: a port offers what its island has")
func scenarioAPortOffersWhatItsIslandHas() {
    var sea = TwoIslands()
    let store = sea.add(.warehouse, at: TileCoordinate(x: 4, y: 4))
    sea.addPortRoad()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.store(20, .wood, in: store)
    let offer = sea.world.homeOffer(from: sea.colonyPort)
    #expect(offer.goods == [.init(good: .hops, waiting: 12), .init(good: .wood, waiting: 20)])
    #expect(offer.obstacle == nil)
}

@Test("scenario: goods without a road do not wait")
func scenarioGoodsWithoutARoadDoNotWait() {
    var sea = TwoIslands()
    let store = sea.add(.warehouse, at: TileCoordinate(x: 4, y: 4))
    sea.store(20, .wood, in: store)
    #expect(sea.world.homeOffer(from: sea.colonyPort).goods.isEmpty)
}

@Test("scenario: a garden counts before its first harvest")
func scenarioAGardenCountsBeforeItsFirstHarvest() {
    var sea = TwoIslands()
    sea.add(.hopGarden, at: TileCoordinate(x: 3, y: 10))
    #expect(sea.world.homeOffer(from: sea.colonyPort).goods == [.init(good: .hops, waiting: 0)])
}

@Test("scenario: no port at home is named first")
func scenarioNoPortAtHomeIsNamedFirst() {
    let sea = TwoIslands(homePort: false)
    #expect(sea.world.homeOffer(from: sea.colonyPort).obstacle == .noHomePort)
}

@Test("scenario: a home port offers nothing")
func scenarioAHomePortOffersNothing() {
    var sea = TwoIslands()
    sea.store(12, .hops, in: sea.homePort)
    #expect(sea.world.homeOffer(from: sea.homePort).goods.isEmpty)
}

@Test("A port says when no water leads home, and when no ship is free")
func aPortSaysWhatElseStandsInTheWay() {
    var sea = TwoIslands()
    #expect(sea.world.homeOffer(from: sea.colonyPort).obstacle == .noFreeShip)
    for y in 0 ..< sea.world.mapHeight {
        sea.world.terrainGrid[y * sea.world.mapWidth + 12] = .grass
    }
    #expect(sea.world.homeOffer(from: sea.colonyPort).obstacle == .noSeaPath)
}

// MARK: - Bring a good home

@Test("scenario: one command brings hops home")
func scenarioOneCommandBringsHopsHome() throws {
    var sea = TwoIslands()
    let ship = sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.world.pendingCommands.append(.bringHome(port: sea.colonyPort, good: .hops))
    sea.run(1)
    let route = try #require(sea.world.routes.values.first)
    #expect(route.isHomeRoute)
    #expect(route.state == .active)
    #expect(sea.world.ships[ship]?.routeID == route.id)
    sea.run(1200)
    #expect(sea.stock(.hops, in: sea.homePort) == 12)
}

/// The ship's corner of a port on the first shore of `island` that faces water.
private func shorePort(on island: IslandID, in world: inout World) -> EntityID? {
    for (land, _) in world.tileToIslandMap().filter({ $0.value == island }).sorted(by: { ($0.key.y, $0.key.x) < ($1.key.y, $1.key.x) }) {
        let water = TileCoordinate(x: land.x, y: land.y - 1)
        guard world.contains(water), world.terrain(at: water) == .water, world.occupiedTiles[land] == nil else { continue }
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw &+= 1
        world.buildings[id] = Building(id: id, kind: .port, anchor: land, state: .operational, shipAnchor: water)
        world.occupiedTiles[land] = id
        return id
    }
    return nil
}

@Test("scenario: the route clears the land both ways", arguments: UInt64(0) ..< 20)
func scenarioTheRouteClearsTheLandBothWays(seed: UInt64) throws {
    var world = World.newGame(layout: .archipelago, seed: seed)
    let home = try #require(world.homeIslandID(in: world.tileToIslandMap()))
    let colony = try #require(world.otherIslandsBySize(home: home).last?.id)
    _ = try #require(shorePort(on: home, in: &world))
    let port = try #require(shorePort(on: colony, in: &world))
    world.stockpiles[port] = Stockpile(perGood: 100)
    _ = world.stockpiles[port]?.deposit(.hops, amount: 12)
    let ship = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw &+= 1
    world.ships[ship] = Ship(
        id: ship, position: .zero, heading: .zero, routeID: nil, waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
    )
    var events: [WorldEvent] = []
    world.apply(.bringHome(port: port, good: .hops), events: &events)
    let stops = try #require(world.routes.values.first).waypoints.map(world.waypointPosition)
    for (from, to) in zip(stops, stops.dropFirst() + stops.prefix(1)) {
        #expect(!world.segmentCrossesLand(from: from, to: to))
    }
}

@Test("scenario: a second good shares the ship")
func scenarioASecondGoodSharesTheShip() throws {
    var sea = TwoIslands()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(40)
    sea.store(20, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    let route = try #require(sea.world.routes.values.first)
    #expect(sea.world.routes.count == 1)
    #expect(route.manifest[sea.colonyPort] == [.loadUpTo(good: .hops, qty: 50), .loadUpTo(good: .wood, qty: 50)])
    #expect(sea.world.ships.values.count { $0.routeID == route.id } == 1)
}

@Test("scenario: the same good changes nothing")
func scenarioTheSameGoodChangesNothing() {
    var sea = TwoIslands()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    let before = sea.world
    sea.bringHome(.hops)
    #expect(sea.world == before)
}

@Test("scenario: nothing happens without a free ship")
func scenarioNothingHappensWithoutAFreeShip() {
    var sea = TwoIslands()
    let ship = sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    var events: [WorldEvent] = []
    sea.world.apply(
        .createRoute(waypoints: [.port(id: sea.homePort), .port(id: sea.homePort)], manifest: [:], speed: .one), events: &events
    )
    sea.world.ships[ship]?.routeID = sea.world.routes.keys.first
    sea.world.ships[ship]?.state = .sailing
    let before = sea.world
    #expect(before.routes.count == 1)
    sea.bringHome(.hops)
    #expect(sea.world == before)
}

@Test("scenario: a stopped ship is free at once")
func scenarioAStoppedShipIsFreeAtOnce() throws {
    var sea = TwoIslands()
    let ship = sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    let stopped = try #require(sea.world.routes.keys.first)
    var events: [WorldEvent] = []
    sea.world.apply(.deleteRoute(id: stopped), events: &events)
    #expect(sea.world.ships[ship]?.state == .returning)
    #expect(sea.world.homeOffer(from: sea.colonyPort).obstacle == nil)
    sea.bringHome(.hops)
    #expect(sea.world.ships[ship]?.routeID == sea.world.routes.keys.first)
    #expect(sea.world.ships[ship]?.state == .sailing)
}

@Test("A good the port cannot offer changes nothing")
func aGoodThePortCannotOfferChangesNothing() {
    var sea = TwoIslands()
    sea.addShip()
    let before = sea.world
    sea.bringHome(.hops)
    #expect(sea.world == before)
}

@Test("scenario: bringing home survives a save")
func scenarioBringingHomeSurvivesASave() throws {
    var sea = TwoIslands()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(40)
    var loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(sea.world))
    #expect(loaded == sea.world)
    sea.run(1000)
    for _ in 0 ..< 1000 {
        _ = loaded.tick()
    }
    #expect(loaded == sea.world)
}

@Test("Editing a home route makes it an ordinary one")
func editingAHomeRouteMakesItAnOrdinaryOne() throws {
    var sea = TwoIslands()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    let route = try #require(sea.world.routes.values.first)
    var events: [WorldEvent] = []
    sea.world.apply(.editRoute(id: route.id, waypoints: route.waypoints, manifest: route.manifest), events: &events)
    #expect(sea.world.routes[route.id]?.isHomeRoute == false)
}

@Test("A route saved without the mark is an ordinary route")
func aRouteSavedWithoutTheMarkIsAnOrdinaryRoute() throws {
    let route = Route(id: EntityID(raw: 1), waypoints: [], manifest: [:], speed: .one, state: .active)
    let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(route))
    var saved = try #require(object as? [String: Any])
    #expect(saved.keys.contains("isHomeRoute"))
    saved["isHomeRoute"] = nil
    let loaded = try JSONDecoder().decode(Route.self, from: JSONSerialization.data(withJSONObject: saved))
    #expect(loaded == route)
    #expect(!loaded.isHomeRoute)
}

@Test("A home route that lost its home port is replaced")
func aHomeRouteThatLostItsHomePortIsReplaced() throws {
    var sea = TwoIslands()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    let broken = try #require(sea.world.routes.keys.first)
    sea.world.routes[broken]?.state = .broken(reason: .unknownPort(portID: sea.homePort))
    sea.addShip(9001)
    sea.bringHome(.hops)
    #expect(sea.world.routes.count == 1)
    #expect(sea.world.routes[broken] == nil)
    #expect(sea.world.ships[EntityID(raw: 9001)]?.routeID == sea.world.routes.keys.first)
}
