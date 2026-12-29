import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/settle-a-new-island (island-settlement).

private typealias Sea = SettlingSea

private func expectRefused(_ world: World, _ island: IslandID, _ refusal: SettlementRefusal) {
    #expect(world.settlementRefusal(of: island) == refusal)
    var sent = world, idle = world
    sent.enqueue(.settleIsland(island))
    sent.testRun(ticks: 1)
    idle.testRun(ticks: 1)
    #expect(sent.economy.balance == idle.economy.balance)
    #expect(sent.settlerVoyage == idle.settlerVoyage)
    #expect(sent.ships.count == idle.ships.count)
}

@Test("the nearest island by sea is offered first")
func theNearestIslandBySeaIsOfferedFirst() {
    #expect(Sea.world().settlementOffer == SettlementOffer(islandID: Sea.near, price: 10000, reserve: 1000))
}

@Test("scenario: the offer opens at the price and the reserve")
func scenarioTheOfferOpensAtThePriceAndTheReserve() {
    var world = Sea.world(money: 10999)
    expectRefused(world, Sea.near, .notEnoughMoney)
    world.economy.balance = 11000
    #expect(world.settlementRefusal(of: Sea.near) == nil)
    world.sendSettlers()
    #expect(world.economy.balance == 1000)
    #expect(world.settlerVoyage?.islandID == Sea.near)
    #expect(world.settlerVoyage?.paid == 10000)
}

@Test("scenario: the second island costs more")
func scenarioTheSecondIslandCostsMore() {
    var world = Sea.world()
    world.sendSettlers()
    world.sailOut()
    #expect(world.settlementOffer == SettlementOffer(islandID: Sea.far, price: 15000, reserve: 1000))
    world.economy.balance = 15999
    expectRefused(world, Sea.far, .notEnoughMoney)
    world.economy.balance = 16000
    world.sendSettlers()
    #expect(world.economy.balance == 1000)
}

@Test("scenario: nothing of the town's is used")
func scenarioNothingOfTheTownsIsUsed() throws {
    var world = Sea.world()
    let ship = try #require(world.playerShips.first)
    let route = Route(
        id: EntityID(raw: 900),
        waypoints: [.sea(position: Fixed2D(Sea.dock)), .sea(position: Fixed2D(TileCoordinate(x: 39, y: 4)))],
        manifest: [:], speed: ship.shipClass.baseSpeed, state: .active
    )
    world.routes[route.id] = route
    world.applyAssignShipToRoute(shipID: ship.id, routeID: route.id)
    let stores = world.stockpiles
    var idle = world
    idle.testRun(ticks: 1)
    world.sendSettlers()
    #expect(world.stockpiles == stores)
    #expect(world.ships[ship.id] == idle.ships[ship.id])
    #expect(world.ships[ship.id]?.routeID == route.id)
    #expect(world.playerShips.count == 2)
}

@Test("scenario: no island is left")
func scenarioNoIslandIsLeft() {
    var world = Sea.world()
    for _ in 0 ..< 2 {
        world.sendSettlers()
        world.sailOut()
    }
    #expect(world.settlementOffer == nil)
    #expect(world.settlementRefusal(of: Sea.near) == .notOffered)
}

@Test("scenario: settlers sail without a home port")
func scenarioSettlersSailWithoutAHomePort() throws {
    var world = Sea.world()
    world.sendSettlers()
    let voyage = try #require(world.settlerVoyage)
    let ship = try #require(world.ships[voyage.shipID])
    #expect(ship.position.distance(to: Fixed2D(Sea.dock)) <= ship.shipClass.baseSpeed)
    world.sailOut()
    #expect(world.owner(ofIsland: Sea.near) == .player)
}

@Test("settlers set out from the home port")
func settlersSetOutFromTheHomePort() throws {
    var world = Sea.world()
    let port = world.testPlace(.port, at: TileCoordinate(x: 27, y: 9), owner: .player)
    let anchorage = try #require(world.buildings[port]?.shipAnchor)
    world.sendSettlers()
    let voyage = try #require(world.settlerVoyage)
    let ship = try #require(world.ships[voyage.shipID])
    #expect(ship.position.distance(to: Fixed2D(anchorage)) <= ship.shipClass.baseSpeed)
}

@Test("scenario: one voyage at a time")
func scenarioOneVoyageAtATime() {
    var world = Sea.world(money: 28000)
    world.sendSettlers()
    #expect(world.economy.balance == 18000)
    #expect(world.settlementOffer == nil)
    expectRefused(world, Sea.far, .voyageUnderWay)
}

@Test("the island is reserved while the settlers sail")
func theIslandIsReservedWhileTheSettlersSail() {
    var world = Sea.world()
    world.sendSettlers()
    #expect(world.settlerVoyage?.islandID == Sea.near)
    #expect(world.owner(ofIsland: Sea.near) == nil)
    for owner in [Owner.player, .rival(1)] {
        #expect(world.canPlace(.road, at: Sea.nearSite, for: owner) == .rejected(.nobodyLives(on: Sea.near)))
    }
    expectRefused(world, Sea.near, .voyageUnderWay)
}

@Test("the settlers' ship takes no orders")
func theSettlersShipTakesNoOrders() throws {
    var world = Sea.world()
    world.sendSettlers()
    let id = try #require(world.settlerVoyage).shipID
    let route = Route(id: EntityID(raw: 900), waypoints: [], manifest: [:], speed: .zero, state: .active)
    world.routes[route.id] = route
    world.enqueue(.assignShipToRoute(shipID: id, routeID: route.id))
    world.enqueue(.unassignShip(shipID: id))
    world.testRun(ticks: 1)
    #expect(world.ships[id]?.routeID == nil)
    #expect(world.ships[id]?.state == .sailing)
    #expect(world.shipErrands[id] == nil)
    #expect(world.fleet[id] == nil && world.fleet.count == 1)
    world.sailOut()
    #expect(world.owner(ofIsland: Sea.near) == .player)
}

@Test("scenario: no way across the sea")
func scenarioNoWayAcrossTheSea() {
    let world = Sea.world(dock: Sea.pond)
    #expect(world.settlementOffer != nil)
    expectRefused(world, world.settlementOffer?.islandID ?? 0, .noSeaPath)
}

@Test("scenario: a voyage survives a save", arguments: [1, 5])
func scenarioAVoyageSurvivesASave(ticks: Int) throws {
    var world = Sea.world()
    world.sendSettlers()
    world.testRun(ticks: ticks)
    var loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    #expect(loaded.settlerVoyage != nil)
    for _ in 0 ..< 200 {
        let expected = world.testRun(ticks: 1)
        #expect(loaded.testRun(ticks: 1) == expected)
        #expect(loaded.islandsToSettle == world.islandsToSettle)
    }
    #expect(world.owner(ofIsland: Sea.near) == .player)
}

@Test("a settle command queued in a paused game survives a save")
func aQueuedSettleCommandSurvivesASave() throws {
    var world = Sea.world()
    world.enqueue(.settleIsland(Sea.near))
    var loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world.settledForSave()))
    loaded.testRun(ticks: 1)
    #expect(loaded.settlerVoyage?.islandID == Sea.near)
}

@Test("scenario: called back")
func scenarioCalledBack() throws {
    var world = Sea.world(money: 11640)
    world.sendSettlers()
    let id = try #require(world.settlerVoyage).shipID
    world.testRun(ticks: 3)
    let before = world.economy.balance
    world.enqueue(.recallSettlers)
    let events = world.testRun(ticks: 1)
    #expect(world.economy.balance == before + 10000)
    #expect(world.ships[id] == nil)
    #expect(world.settlerVoyage == nil)
    #expect(world.settlementOffer == SettlementOffer(islandID: Sea.near, price: 10000, reserve: 1000))
    #expect(events.contains(.settlersReturned(island: Sea.near, refund: 10000, calledBack: true)))
    #expect(world.testRun(ticks: 200).isEmpty)
    #expect(world.owner(ofIsland: Sea.near) == nil)
}

@Test("calling back in the tick of the landing gets the money back")
func callingBackInTheTickOfTheLanding() {
    var world = Sea.world()
    world.sendSettlers()
    var probe = world
    probe.sailOut()
    world.testRun(ticks: Int(probe.tickCount - world.tickCount) - 1)
    var landing = world
    landing.testRun(ticks: 1)
    #expect(landing.owner(ofIsland: Sea.near) == .player)

    world.enqueue(.recallSettlers)
    world.testRun(ticks: 1)
    #expect(world.owner(ofIsland: Sea.near) == nil)
    #expect(world.economy.balance == 50000)
    #expect(world.playerShips.count == 1)
    #expect(world.townCenter(onIsland: Sea.near, tileToIsland: world.tileToIslandMap()) == nil)
}

/// The site itself, a corner of its road ring and the far side of it.
private let blockedTiles = [
    Sea.nearSite, TileCoordinate(x: Sea.nearSite.x - 1, y: Sea.nearSite.y - 1),
    TileCoordinate(x: Sea.nearSite.x + 3, y: Sea.nearSite.y + 3)
]

@Test("scenario: they cannot land", arguments: blockedTiles)
func scenarioTheyCannotLand(blocked: TileCoordinate) {
    var world = Sea.world()
    world.sendSettlers()
    world.occupiedTiles[blocked] = EntityID(raw: 999)
    let events = world.sailOut()
    #expect(events.contains(.settlersReturned(island: Sea.near, refund: 10000, calledBack: false)))
    #expect(world.economy.balance == 50000)
    #expect(world.playerShips.count == 1)
    #expect(world.owner(ofIsland: Sea.near) == nil)
    #expect(world.settlementOffer?.islandID == Sea.near)
}

@Test("a site under water cannot be landed on")
func aSiteUnderWaterCannotBeLandedOn() {
    var world = Sea.world()
    world.sendSettlers()
    world.terrainGrid[Sea.nearSite.y * Sea.width + Sea.nearSite.x] = .water
    world.sailOut()
    #expect(world.economy.balance == 50000)
}

@Test("scenario: somebody else is there first")
func scenarioSomebodyElseIsThereFirst() {
    var world = Sea.world()
    world.testSeatRival(on: Sea.near)
    #expect(world.settlementOffer?.islandID == Sea.far)
    #expect(world.economy.balance == 50000)
    expectRefused(world, Sea.near, .notOffered)
}

@Test("settlers come back from an island somebody took on the way")
func settlersComeBackFromATakenIsland() {
    var world = Sea.world()
    world.sendSettlers()
    world.testSeatRival(on: Sea.near)
    world.sailOut()
    #expect(world.islandsToSettle.allSatisfy { !$0.isSettled })
    #expect(world.playerShips.count == 1)
}

@Test("scenario: too late to call back")
func scenarioTooLateToCallBack() {
    var world = Sea.world()
    world.sendSettlers()
    world.sailOut()
    let landed = world.economy.balance
    world.enqueue(.recallSettlers)
    let events = world.testRun(ticks: 1)
    #expect(world.economy.balance == landed)
    #expect(world.owner(ofIsland: Sea.near) == .player)
    #expect(!events.contains { if case .settlersReturned = $0 { true } else { false } })
}

@Test("the landing puts up a town center in 100 ticks, with its road and its goods")
func theLanding() throws {
    var world = Sea.world()
    world.sendSettlers()
    let events = world.sailOut()
    let map = world.tileToIslandMap()
    let center = try #require(world.townCenter(onIsland: Sea.near, tileToIsland: map))
    #expect(events.contains(.settlersLanded(island: Sea.near, townCenter: center.id)))
    #expect(center.anchor == Sea.nearSite)
    #expect(center.owner == .player)
    #expect(center.state == .constructing)
    #expect(center.buildDurationTicks == 100)
    #expect(world.stockpiles[center.id]?.quantity(of: .wood) == 40)
    #expect(world.stockpiles[center.id]?.quantity(of: .planks) == 20)
    let ring = Set(World.ringSquare(of: center.anchor)).subtracting(center.footprint.tiles(anchor: center.anchor))
    #expect(ring.allSatisfy { world.roadGraph.roadTiles.contains($0) })
    world.testRun(ticks: 10)
    // Saved half built, it goes on at the same pace.
    world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    world.testRun(ticks: 89)
    #expect(world.buildings[center.id]?.state == .constructing)
    world.testRun(ticks: 1)
    #expect(world.buildings[center.id]?.state == .operational)
}

@Test("scenario: the ship stays")
func scenarioTheShipStays() throws {
    var world = Sea.world()
    world.sendSettlers()
    let id = try #require(world.settlerVoyage).shipID
    world.sailOut()
    #expect(world.playerShips.count == 2)
    let ship = try #require(world.ships[id])
    #expect(ship.state == .idle)
    #expect(ship.routeID == nil)
    #expect(ship.cargo.isEmpty)
    let route = Route(id: EntityID(raw: 900), waypoints: [], manifest: [:], speed: .zero, state: .active)
    world.routes[route.id] = route
    world.enqueue(.assignShipToRoute(shipID: id, routeID: route.id))
    world.testRun(ticks: 1)
    #expect(world.ships[id]?.routeID == route.id)
}

// MARK: - On a generated map

/// A Normal game that has paid for its first island and seen the town center stand.
private func landedGame() throws -> (world: World, center: Building) {
    var world = islandGame(islandsToSettle: true)
    world.economy.balance = 30000
    let offer = try #require(world.settlementOffer)
    world.sendSettlers()
    world.sailOut()
    world.testRun(ticks: 100)
    let center = try #require(world.townCenter(onIsland: offer.islandID, tileToIsland: world.tileToIslandMap()))
    #expect(center.state == .operational)
    return (world, center)
}

@Test("every island to settle has somewhere to land", arguments: sweepSeeds(0 ..< 50))
func everyIslandToSettleHasSomewhereToLand(seed: UInt64) {
    let world = islandGame(seed: seed, difficulty: .easy, islandsToSettle: true)
    #expect(world.islandsToSettle.count == 4)
    #expect(world.islandsToSettle.allSatisfy { $0.landingTile != nil }, "seed \(seed)")
}

/// Puts a port and a hut up on the newly settled island; their anchors.
private func buildOn(_ world: inout World, by center: Building) throws -> (port: TileCoordinate, hut: TileCoordinate) {
    let island = try #require(world.tileToIslandMap()[center.anchor])
    let port = try #require(PlayerBot.portSlot(on: island, nearest: center.anchor, in: world))
    layRoads(port.roads, in: &world)
    world.enqueue(.place(.port, at: port.anchor))
    world.testRun(ticks: 1)
    let hut = try #require(PlayerBot.slot(for: .lumberjackHut, within: 14, of: center.anchor, in: world) {
        world.forestTiles(inCatchmentOf: .lumberjackHut, at: $0) >= 10
    })
    layRoads(hut.roads, in: &world)
    world.enqueue(.place(.lumberjackHut, at: hut.anchor))
    world.testRun(ticks: 1)
    return (port.anchor, hut.anchor)
}

@Test("scenario: a port at once")
func scenarioAPortAtOnce() throws {
    var (world, center) = try landedGame()
    #expect(world.stockpiles[center.id]?.quantity(of: .wood) == 40)
    #expect(world.stockpiles[center.id]?.quantity(of: .planks) == 20)

    // Both go up from what the settlers brought.
    let (port, hut) = try buildOn(&world, by: center)
    for anchor in [port, hut] {
        let site = try #require(world.occupiedTiles[anchor].flatMap { world.buildings[$0] })
        #expect(site.constructionState == .actively, "\(site.kind)")
    }
}

@Test("scenario: wood comes home")
func scenarioWoodComesHome() throws {
    var (world, center) = try landedGame()
    let map = world.tileToIslandMap()
    let (port, _) = try buildOn(&world, by: center)

    let homeIsland = try #require(world.homeIslandID(in: map))
    let home = try #require(world.townCenter(onIsland: homeIsland, tileToIsland: map))
    let homePort = try #require(PlayerBot.portSlot(on: homeIsland, nearest: home.anchor, in: world))
    world.seedUnlimitedTestInventory()
    layRoads(homePort.roads, in: &world)
    world.enqueue(.place(.port, at: homePort.anchor))
    world.testRun(ticks: 600)

    let new = try #require(world.occupiedTiles[port])
    let atHome = try #require(world.occupiedTiles[homePort.anchor])
    world.enqueue(.bringHome(port: new, good: .wood))
    var landed = 0
    for _ in 0 ..< 3000 where landed == 0 {
        world.testRun(ticks: 1)
        landed = world.stockpiles[atHome]?.quantity(of: .wood) ?? 0
    }
    #expect(landed > 0)
}
