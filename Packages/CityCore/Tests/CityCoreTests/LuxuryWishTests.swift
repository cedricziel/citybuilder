import Foundation
import Testing
@testable import CityCore

// Spec: `platform-shells` / A house asks for the luxury, The first merchants
// after sailing, A ship that waits too long.

private extension TwoIslands {
    /// Runs `ticks` and returns what the island game told the player.
    mutating func told(within ticks: Int) -> [WorldEvent] {
        (0 ..< ticks).flatMap { _ in
            world.tick().events.filter {
                switch $0 {
                case .houseAskedForLuxury, .shipThankedForLuxury, .shipStillIdle: true
                default: false
                }
            }
        }
    }

    /// As many full citizen houses as it takes until one asks; returns the first.
    @discardableResult
    mutating func addWishingTown() -> EntityID {
        let spots = [(17, 5), (19, 5), (21, 5)].map { TileCoordinate(x: $0.0, y: $0.1) }
        precondition(spots.count == World.housesUntilTheWish)
        return spots.map { addCitizens(at: $0) }[0]
    }
}

private let nextSpot = TileCoordinate(x: 20, y: 8)

// MARK: - A house asks for the luxury

@Test("scenario: the house asks once")
func scenarioTheHouseAsksOnce() throws {
    var sea = TwoIslands.islandGame()
    let colony = try #require(sea.world.colonyIslandID)
    _ = sea.addHomeStore()
    #expect(sea.world.luxuryWish == nil)
    let house = sea.addWishingTown()
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
    let wish = try #require(sea.world.luxuryWish)
    #expect(wish.chain == sea.world.culture.luxuryChain)
    #expect(wish.islandID == colony)

    sea.addCitizens(at: nextSpot)
    #expect(sea.told(within: 5).isEmpty)
    try sea.saveAndLoad()
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == wish)
}

@Test("The snapshot knows the luxury once a house asked for it or a ship brought it")
func theSnapshotKnowsTheLuxury() {
    var sea = TwoIslands.islandGame()
    #expect(!sea.world.snapshot().isLuxuryKnown)
    sea.world.islandGame?.askedFrom = 1
    #expect(sea.world.snapshot().isLuxuryKnown)
    sea.world.islandGame?.askedFrom = nil
    sea.world.islandGame?.luxuryFrom = 2
    #expect(sea.world.snapshot().isLuxuryKnown)
}

@Test("scenario: a small town does not ask yet")
func scenarioASmallTownDoesNotAskYet() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    let house = sea.addWishingTown()
    let empty = sea.addCitizens(at: nextSpot)
    sea.world.populations[empty]?.population = 0
    sea.world.buildings[house]?.owner = .rival(1)
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == nil)

    sea.world.buildings[house]?.owner = .player
    #expect(sea.told(within: 1) == [.houseAskedForLuxury(house: house)])
}

@Test("scenario: the wish stays when houses are lost")
func scenarioTheWishStaysWhenHousesAreLost() throws {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    sea.addWishingTown()
    #expect(sea.told(within: 5).count == 1)
    let wish = try #require(sea.world.luxuryWish)
    let houses = sea.world.populations
    for house in houses.keys {
        sea.world.populations[house] = HousePopulation()
    }
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == wish)

    try sea.saveAndLoad()
    for (house, population) in houses {
        sea.world.populations[house] = population
    }
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == wish)
}

@Test("scenario: a house that lacks more asks too")
func scenarioAHouseThatLacksMoreAsksToo() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore(without: [.bread, .tools, .cloth, .beer])
    let house = sea.addWishingTown()
    sea.world.populations[house]?.population -= 1
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
}

@Test("Peasants do not ask, and the house asks on the tick it becomes citizens")
func theHouseAsksAsItBecomesCitizens() throws {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    sea.addWishingTown()
    let house = try #require(sea.world.populations.keys.max { $0.raw < $1.raw })
    sea.world.populations[house]?.tier = .peasants
    sea.world.populations[house]?.population = 4
    let asked = sea.told(within: Int(HousePopulation.tierChangeTicks) - 1)
    #expect(asked.isEmpty)
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
    #expect(sea.world.populations[house]?.tier == .citizens)
}

@Test("scenario: sailors are not asked")
func scenarioSailorsAreNotAsked() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    #expect(!sea.world.shipsLuxuryHome)
    sea.bringHome(.hops)
    #expect(sea.world.shipsLuxuryHome)
    sea.addWishingTown()
    #expect(sea.told(within: 5).isEmpty)
}

@Test("A route that brings home something else does not answer the wish")
func aRouteForWoodDoesNotAnswerTheWish() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    sea.addShip()
    sea.store(12, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    #expect(!sea.world.shipsLuxuryHome)
    let house = sea.addWishingTown()
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
}

@Test("A house on an island where the crop grows does not ask")
func aHouseWhereTheCropGrowsDoesNotAsk() throws {
    var sea = TwoIslands.islandGame()
    let home = sea.world.homeIslandID(in: sea.world.tileToIslandMap())
    _ = sea.addHomeStore()
    let index = try #require(sea.world.islands.firstIndex { $0.id == home })
    sea.world.islands[index].climate = .temperate
    sea.addWishingTown()
    #expect(sea.told(within: 5).isEmpty)
}

@Test("scenario: nobody asks in other games")
func scenarioNobodyAsksInOtherGames() {
    var sea = TwoIslands()
    _ = sea.addHomeStore()
    sea.addShip()
    sea.addWishingTown()
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == nil)
    sea.world.tickCount = 3 * CalendarState.ticksPerYear - 1
    #expect(sea.told(within: 2).isEmpty)
}

// MARK: - The first merchants after sailing

@Test("scenario: the ship gets the credit")
func scenarioTheShipGetsTheCredit() throws {
    var sea = TwoIslands.islandGame()
    let colony = try #require(sea.world.colonyIslandID)
    let store = sea.addHomeStore()
    // Without a colony on record, only the route can say where the hops came from.
    sea.world.islandGame = IslandGame(colonyIslandID: nil)
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    #expect(sea.told(within: 1200).isEmpty)
    #expect(sea.stock(.hops, in: sea.homePort) > 0)

    try sea.saveAndLoad()
    sea.store(60, .beer, in: store)
    let house = sea.addCitizens()
    #expect(sea.told(within: 200) == [.shipThankedForLuxury(house: house, from: colony)])
    #expect(sea.world.populations[house]?.tier == .merchants)

    try sea.saveAndLoad()
    let second = sea.addCitizens(at: TileCoordinate(x: 19, y: 5))
    #expect(sea.told(within: 200).isEmpty)
    #expect(sea.world.populations[second]?.tier == .merchants)
}

@Test("The wish is fulfilled once a ship lands the crop")
func theWishEndsWhenTheCropLands() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    sea.addWishingTown()
    sea.run(5)
    #expect(sea.world.luxuryWish != nil)
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(5)
    #expect(sea.world.luxuryWish != nil)
    sea.run(1200)
    #expect(sea.world.luxuryWish == nil)
}

@Test("scenario: cargo the route does not load gives no credit")
func scenarioCargoTheRouteDoesNotLoadGivesNoCredit() throws {
    var sea = TwoIslands.islandGame()
    let colony = try #require(sea.world.colonyIslandID)
    let store = sea.addHomeStore()
    sea.addShip(cargo: [.hops: 5])
    sea.store(1, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    sea.run(1200)
    #expect(sea.stock(.hops, in: sea.homePort) > 0)
    sea.store(60, .beer, in: store)
    let first = sea.addWishingTown()
    #expect(sea.told(within: 200) == [.houseAskedForLuxury(house: first)])
    #expect(sea.world.populations[first]?.tier == .merchants)

    // The next ordinary trip gets the credit.
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(1200)
    let second = sea.addCitizens(at: nextSpot)
    #expect(sea.told(within: 200) == [.shipThankedForLuxury(house: second, from: colony)])
}

@Test("Beer that left home and came back is no beer from the colony")
func beerFromHomeGivesNoCredit() throws {
    var sea = TwoIslands.islandGame()
    let ship = sea.addShip()
    sea.store(1, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    let route = try #require(sea.world.routes.values.first)
    sea.store(5, .beer, in: sea.homePort)
    sea.world.enqueue(.editRoute(id: route.id, waypoints: route.waypoints, manifest: [
        sea.homePort: [.loadUpTo(good: .beer, qty: 5)], sea.colonyPort: [.unloadUpTo(good: .beer, qty: 5)]
    ]))
    for _ in 0 ..< 1200 where sea.world.ships[ship]?.cargo[.beer] == nil {
        sea.run(1)
    }
    #expect(sea.stock(.beer, in: sea.homePort) == 0)

    sea.world.enqueue(.deleteRoute(id: route.id))
    sea.run(1)
    sea.bringHome(.wood)
    sea.run(1200)
    #expect(sea.stock(.beer, in: sea.homePort) == 5)
    #expect(sea.world.islandGame?.luxuryFrom == nil)
    #expect(sea.world.sailingSteps?.met == [.port])
}

@Test("A route that loads beer at home and lands it there gives no credit")
func beerLoadedAtHomeGivesNoCredit() throws {
    var sea = TwoIslands.islandGame()
    let ship = sea.addShip(cargo: [.beer: 5])
    sea.store(1, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    let route = try #require(sea.world.routes.values.first)
    sea.world.enqueue(.editRoute(id: route.id, waypoints: route.waypoints, manifest: [
        sea.homePort: [.unloadUpTo(good: .beer, qty: 5), .loadUpTo(good: .beer, qty: 5)]
    ]))
    for _ in 0 ..< 1200 where sea.world.goalCounters.landedAtHome[.beer] == nil {
        sea.run(1)
    }
    #expect(sea.world.goalCounters.landedAtHome[.beer] == 5)
    #expect(sea.world.ships[ship]?.routeID == route.id)
    #expect(sea.world.islandGame?.luxuryFrom == nil)
}

@Test("The credit goes to the island the route loads on, colony or not")
func theLoadingIslandGetsTheCredit() {
    var sea = TwoIslands.islandGame()
    let loading = sea.world.colonyIslandID
    sea.world.islandGame = IslandGame(colonyIslandID: 99)
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(1200)
    #expect(sea.world.islandGame?.luxuryFrom == loading)
}

@Test("scenario: the ship gets the credit for a beer the citizens keep")
func scenarioTheShipGetsTheCreditForABeerTheCitizensKeep() throws {
    var sea = TwoIslands.islandGame()
    let colony = try #require(sea.world.colonyIslandID)
    let store = sea.addHomeStore(without: [.beer, .bread, .tools, .cloth])
    sea.world.islandGame?.luxuryFrom = colony
    let house = sea.addCitizens()
    #expect(sea.told(within: 5).isEmpty)
    sea.store(2, .beer, in: store)
    #expect(sea.told(within: 5) == [.shipThankedForLuxury(house: house, from: colony)])
    #expect(sea.world.populations[house]?.tier == .citizens)
    sea.addCitizens(at: TileCoordinate(x: 19, y: 5))
    #expect(sea.told(within: 5).isEmpty)
}

@Test("scenario: imported beer gives no credit")
func scenarioImportedBeerGivesNoCredit() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore(without: [])
    let house = sea.addWishingTown()
    #expect(sea.told(within: 200) == [.houseAskedForLuxury(house: house)])
    #expect(sea.world.populations[house]?.tier == .merchants)
}

// MARK: - A ship that waits too long

@Test("scenario: an idle ship speaks up once")
func scenarioAnIdleShipSpeaksUpOnce() throws {
    var sea = TwoIslands.islandGame()
    sea.addShip(9001)
    let ship = sea.addShip(9000)
    sea.world.tickCount = 3 * CalendarState.ticksPerYear - 2
    #expect(sea.told(within: 1).isEmpty)
    #expect(sea.told(within: 1) == [.shipStillIdle(ship: ship)])
    #expect(sea.world.date.year == sea.world.calendar.startYear + 3)
    try sea.saveAndLoad()
    #expect(sea.told(within: 2 * Int(CalendarState.ticksPerSeason)).isEmpty)
}

@Test("scenario: a ship in use stays quiet")
func scenarioAShipInUseStaysQuiet() throws {
    var sea = TwoIslands.islandGame()
    sea.addShip()
    sea.store(12, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    sea.run(1)
    let route = try #require(sea.world.routes.keys.first)
    sea.world.enqueue(.deleteRoute(id: route))
    sea.run(1)
    #expect(sea.world.routes.isEmpty)
    try sea.saveAndLoad()
    sea.world.tickCount = 3 * CalendarState.ticksPerYear - 1
    #expect(sea.told(within: 1).isEmpty)
}

@Test("scenario: the house still asks")
func scenarioTheHouseStillAsks() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    let ship = sea.addShip()
    sea.world.tickCount = 3 * CalendarState.ticksPerYear - 1
    #expect(sea.told(within: 1) == [.shipStillIdle(ship: ship)])
    let house = sea.addWishingTown()
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
}

// MARK: - The test helper for shots

@Test("The seeded wish is asked by the next ticks, not by the seed", arguments: Culture.allCases)
func theSeededWishIsAskedByTheNextTicks(culture: Culture) {
    var world = World.newGame(layout: .archipelago, seed: 0, culture: culture, islandGame: true)
    world.seedLuxuryWish()
    #expect(world.luxuryWish == nil)

    let asked = (0 ..< 5).flatMap { _ in world.tick().events }.filter {
        if case .houseAskedForLuxury = $0 { true } else { false }
    }
    #expect(asked.count == 1)
    #expect(world.luxuryWish?.islandID == world.colonyIslandID)
}

@Test("The seeded wish leaves a game without islands to sail alone")
func theSeededWishNeedsAnIslandGame() {
    var world = World.newGame()
    let buildings = world.buildings.count
    world.seedLuxuryWish()
    #expect(world.buildings.count == buildings)
}

@Test("The seeded wish lays its road where the town center has none")
func theSeededWishLaysItsRoad() {
    var world = World.newGame(layout: .archipelago, seed: 0, islandGame: true)
    for road in world.buildings.values where road.kind == .road {
        world.buildings[road.id] = nil
        world.occupiedTiles[road.anchor] = nil
    }
    world.seedLuxuryWish()
    #expect(world.buildings.values.contains { $0.kind == .road })

    for _ in 0 ..< 5 {
        _ = world.tick()
    }
    #expect(world.luxuryWish != nil)
}
