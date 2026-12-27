import Foundation
import Testing
@testable import CityCore

// Spec: openspec/changes/build-ships-to-order, `port-and-shipyard`: ships are
// built to order, and a shipyard is supplied for one ship.

private let recipe: [Good: Int] = [.wood: 20, .planks: 10]
private let plenty: [Good: Int] = [.wood: 100, .planks: 100]

private func place(_ kind: BuildingKind, at anchor: TileCoordinate, in world: inout World) throws -> EntityID {
    world.enqueue(.place(kind, at: anchor))
    world.tick()
    let id = try #require(world.occupiedTiles[anchor])
    world.buildings[id]?.state = .operational
    return id
}

/// A shipyard on the east shore and a stocked warehouse on its road.
private struct Town {
    var world: World
    let yard: EntityID
    let store: EntityID

    init(stock: [Good: Int] = plenty) throws {
        var world = World.fixtureWithTerrain(width: 16, height: 12, fill: .grass, seed: 11)
        for y in 0 ..< world.mapHeight {
            for x in 8 ..< world.mapWidth {
                world.terrainGrid[y * world.mapWidth + x] = .water
            }
        }
        world.economy.credit(100_000)
        world.islands = IslandDetector.detectIslands(
            width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid,
            mapHeightForClimate: world.mapHeight, seed: 11
        )
        world.seedUnlimitedTestInventory()
        for y in 1 ... 8 {
            _ = try place(.road, at: TileCoordinate(x: 6, y: y), in: &world)
        }
        store = try place(.warehouse, at: TileCoordinate(x: 3, y: 1), in: &world)
        yard = try place(.shipyard, at: TileCoordinate(x: 7, y: 1), in: &world)
        world.testMaterialCredits = [:]
        world.testSetStock(stock, in: store)
        self.world = world
    }

    var isOnOrder: Bool {
        world.buildings[yard]?.awaitsShipOrder == false
    }

    var shipCount: Int {
        world.ships.count
    }

    var progress: UInt64 {
        world.productions[yard]?.ticksThisCycle ?? 0
    }

    var isStalled: Bool {
        world.productions[yard]?.isStalled == true
    }

    func held(_ good: Good) -> Int {
        world.stockpiles[yard]?.quantity(of: good) ?? 0
    }

    func inbound(_ good: Good) -> Int {
        world.inboundUnits(to: yard, good: good).ofGood
    }

    mutating func run(_ ticks: Int) {
        for _ in 0 ..< ticks {
            world.tick()
        }
    }

    mutating func run(untilShips count: Int) {
        for _ in 0 ..< 1500 where shipCount < count {
            world.tick()
        }
    }

    /// Sends the order and runs the tick that applies it.
    mutating func order(_ order: Bool) {
        world.enqueue(.orderShip(yard, order))
        world.tick()
    }

    /// The first ship is launched from goods already in the yard.
    mutating func launchFirstShip() {
        world.testSetStock(recipe, in: yard)
        run(untilShips: 1)
    }

    mutating func saveAndLoad() throws {
        world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    }
}

private func encoded(_ world: World) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try encoder.encode(world)
}

// MARK: - Ships are built to order

@Test("scenario: the first ship needs no order")
func scenarioFirstShipNeedsNoOrder() throws {
    var town = try Town()
    town.run(untilShips: 1)
    #expect(town.shipCount == 1)
    #expect(!town.isOnOrder)
}

@Test("scenario: a shipyard stops after its ship")
func scenarioShipyardStopsAfterItsShip() throws {
    var town = try Town()
    town.run(untilShips: 1)
    town.world.testSetStock(plenty, in: town.store)
    var mostInbound = 0
    for _ in 0 ..< 1000 {
        town.world.tick()
        mostInbound = max(mostInbound, town.world.supplyCarrierCount(to: town.yard))
    }
    #expect(town.shipCount == 1)
    #expect(mostInbound == 0)
    #expect(town.world.buildingIssues()[town.yard] == nil)
    #expect(!town.isStalled)
    #expect(town.world.statistics.current.producers[.shipyard] == nil)
}

@Test("scenario: an order builds one more ship")
func scenarioOrderBuildsOneMoreShip() throws {
    var town = try Town()
    town.launchFirstShip()
    town.order(true)
    #expect(town.isOnOrder)
    town.run(untilShips: 2)
    town.run(1000)
    #expect(town.shipCount == 2)
    #expect(!town.isOnOrder)
}

@Test("scenario: a cancelled order costs nothing")
func scenarioCancelledOrderCostsNothing() throws {
    var town = try Town(stock: [:])
    town.launchFirstShip()
    town.world.testSetStock(recipe, in: town.yard)
    town.order(true)
    town.run(99)
    #expect(town.progress == 100)

    town.order(false)
    town.run(500)
    #expect(!town.isOnOrder)
    #expect(town.progress == 100)
    #expect(town.held(.wood) == 20 && town.held(.planks) == 10)

    town.order(true)
    town.run(98)
    #expect(town.shipCount == 1)
    town.run(1)
    #expect(town.shipCount == 2)
}

/// A yard on order writes no key, so this save is what the game wrote before
/// the rule.
@Test("scenario: an order in an old save")
func scenarioOrderInAnOldSave() throws {
    var town = try Town(stock: [:])
    town.world.testSetStock([.wood: 40, .planks: 20], in: town.yard)
    town.run(100)
    #expect(town.progress == 100)
    let save = try #require(String(data: encoded(town.world), encoding: .utf8))
    #expect(!save.contains("awaitingShipOrder"))

    try town.saveAndLoad()
    town.run(100)
    #expect(town.shipCount == 1)
    #expect(try String(data: encoded(town.world), encoding: .utf8)?.contains("awaitingShipOrder") == true)
    town.run(1000)
    #expect(town.shipCount == 1)
    #expect(town.held(.wood) == 20 && town.held(.planks) == 10)
}

enum NotTheirYard: CaseIterable {
    case sawmill, rivalsShipyard, shipyardBeingBuilt, burningShipyard
}

@Test("scenario: only a shipyard of the player's takes orders", arguments: NotTheirYard.allCases, [true, false])
func scenarioOnlyThePlayersShipyardTakesOrders(target: NotTheirYard, order: Bool) throws {
    var town = try Town()
    var id = town.yard
    switch target {
    case .sawmill: id = try place(.sawmill, at: TileCoordinate(x: 4, y: 5), in: &town.world)
    case .rivalsShipyard: town.world.buildings[id]?.owner = .rival(1)
    case .shipyardBeingBuilt: town.world.buildings[id]?.state = .constructing
    case .burningShipyard: town.world.buildings[id]?.state = .burning
    }
    // The state the command would change, were it taken.
    town.world.buildings[id]?.awaitsShipOrder = order
    var ordered = town.world
    ordered.enqueue(.orderShip(id, order))
    town.world.tick()
    ordered.tick()
    #expect(ordered == town.world)
}

@Test("a rival's shipyard builds one ship and stops")
func rivalShipyardBuildsOneShip() throws {
    var town = try Town()
    town.world.buildings[town.yard]?.owner = .rival(1)
    town.world.testSetStock([.wood: 40, .planks: 20], in: town.yard)
    town.run(1000)
    #expect(town.world.ships.values.map(\.owner) == [.rival(1)])
}

@Test("an order without wood waits")
func orderWithoutWoodWaits() throws {
    var town = try Town(stock: [:])
    town.launchFirstShip()
    town.order(true)
    town.run(100)
    #expect(town.isOnOrder)
    #expect(town.world.buildingIssues()[town.yard] == .missingInputs([.planks, .wood]))
    #expect(town.isStalled)

    town.order(false)
    #expect(!town.isStalled)
    #expect(town.world.buildingIssues()[town.yard] == nil)
}

@Test("a yard without an order has no issue even without a road")
func yardWithoutAnOrderHasNoRoadIssue() throws {
    var town = try Town()
    town.launchFirstShip()
    for y in 1 ... 8 {
        town.world.enqueue(.demolish(at: TileCoordinate(x: 6, y: y)))
    }
    town.world.tick()
    #expect(town.world.buildingIssues()[town.yard] == nil)
    town.order(true)
    #expect(town.world.buildingIssues()[town.yard] == .noRoad)
}

@Test("an order waiting to be applied survives a save")
func waitingOrderSurvivesASave() throws {
    var town = try Town()
    town.launchFirstShip()
    town.world.enqueue(.orderShip(town.yard, true))
    let before = town.world
    try town.saveAndLoad()
    #expect(town.world == before)
    #expect(!town.isOnOrder)
    town.world.tick()
    #expect(town.isOnOrder)
}

@Test("the wood of a launched ship counts as used by production")
func launchCountsAsUsedByProduction() throws {
    var town = try Town(stock: [:])
    town.launchFirstShip()
    let goods = town.world.statistics.current.goods
    #expect(goods[.wood]?.usedByProduction == 20)
    #expect(goods[.planks]?.usedByProduction == 10)
}

@Test("the goods of a cancelled order stay the island's stock")
func cancelledOrderGoodsStayTheIslandsStock() throws {
    var town = try Town(stock: [:])
    town.launchFirstShip()
    town.world.testSetStock(recipe, in: town.yard)
    town.order(true)
    town.order(false)
    let summaries = town.world.snapshot().islandSummaries.values
    #expect(summaries.map { $0.stockpile[.wood] ?? 0 }.reduce(0, +) == 20)
    #expect(summaries.map { $0.stockpile[.planks] ?? 0 }.reduce(0, +) == 10)

    // Not the town's first sawmill, so it takes its plank too.
    SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 0, y: 8), in: &town.world, state: .constructing)
    let sawmill = try place(.sawmill, at: TileCoordinate(x: 4, y: 5), in: &town.world)
    let cost = BuildingCatalog.spec(for: .sawmill).materialCost
    #expect(town.world.buildings[sawmill]?.materialsDelivered == cost)
    #expect(town.held(.wood) == 20 - (cost[.wood] ?? 0))
}

// MARK: - A shipyard is supplied for one ship

@Test("scenario: no wood for a second ship")
func scenarioNoWoodForASecondShip() throws {
    var town = try Town()
    var mostWood = 0, mostPlanks = 0
    for _ in 0 ..< 1500 where town.shipCount == 0 {
        town.world.tick()
        mostWood = max(mostWood, town.held(.wood) + town.inbound(.wood))
        mostPlanks = max(mostPlanks, town.held(.planks) + town.inbound(.planks))
    }
    #expect(town.shipCount == 1)
    #expect(mostWood == 20)
    #expect(mostPlanks == 10)
}

@Test("a workshop is still supplied for two cycles")
func workshopIsStillSuppliedForTwoCycles() throws {
    var town = try Town()
    let sawmill = try place(.sawmill, at: TileCoordinate(x: 4, y: 5), in: &town.world)
    town.world.testSetStock([:], in: sawmill)
    town.world.testSetStock([:], in: town.yard)
    town.world.carriers = [:]
    #expect(town.world.shortfall(of: .wood, at: sawmill, amount: 3) == 6)
    #expect(town.world.shortfall(of: .wood, at: town.yard, amount: 3) == 3)
}

// MARK: - The shipyard the callout leads to

@Test("the callout leads to a yard with a ship on order, then to the lowest ID")
func calloutShipyardPrefersAnOrder() throws {
    var town = try Town()
    let first = town.yard
    let second = try place(.shipyard, at: TileCoordinate(x: 7, y: 5), in: &town.world)
    #expect(town.world.calloutShipyard()?.id == first)

    town.world.buildings[first]?.awaitsShipOrder = true
    #expect(town.world.calloutShipyard()?.id == second)

    town.world.buildings[second]?.awaitsShipOrder = true
    #expect(town.world.calloutShipyard()?.id == first)

    town.world.buildings[first]?.owner = .rival(1)
    #expect(town.world.calloutShipyard()?.id == second)

    town.world.buildings[second]?.owner = .rival(1)
    #expect(town.world.calloutShipyard() == nil)
}

@Test("an order that waits counts, as it does while the game is paused")
func waitingOrderCounts() throws {
    var town = try Town()
    let first = town.yard
    let second = try place(.shipyard, at: TileCoordinate(x: 7, y: 5), in: &town.world)
    town.world.buildings[first]?.awaitsShipOrder = true
    town.world.buildings[second]?.awaitsShipOrder = true
    #expect(!town.world.isShipOnOrder(at: first))

    town.world.enqueue(.orderShip(second, true))
    #expect(town.world.isShipOnOrder(at: second))
    #expect(town.world.calloutShipyard()?.id == second)

    town.world.enqueue(.orderShip(second, false))
    #expect(!town.world.isShipOnOrder(at: second))
    #expect(town.world.calloutShipyard()?.id == first)
}

@Test("a producer without a store is not supplied")
func noStoreIsNotSupplied() throws {
    let shipyard = try #require(ProductionCatalog.recipe(for: .shipyard))
    #expect(!shipyard.isSupplied(by: nil))
}

// MARK: - Rivals

/// The new key is written only once a launch has set it, and rivals have no
/// shipyard, so their saves gain no byte. The whole bytes are compared by the
/// determinism fixture: dictionaries are written in no fixed order here.
@Test("a rival's game is byte for byte unchanged")
func rivalGameIsByteForByteUnchanged() throws {
    var world = World.newGame(layout: .archipelago, seed: 42, difficulty: .hard)
    _ = world.testRun(ticks: 600)
    let rivals = world.buildings.values.filter { $0.owner != .player }
    #expect(!rivals.isEmpty)
    #expect(!rivals.contains { $0.kind == .shipyard })
    let save = try #require(String(data: encoded(world), encoding: .utf8))
    #expect(!save.contains("awaitingShipOrder"))
}
