import Foundation
import Testing
@testable import CityCore

// Spec: `platform-shells` / A house asks for the luxury, The first merchants
// after sailing, A ship that waits too long.

private extension TwoIslands {
    /// A town center on a road at home that holds what merchants need but `missing`.
    mutating func addHomeStore(without missing: Set<Good> = [.beer]) -> EntityID {
        let store = SignatureFixture.inject(.townCenter, at: TileCoordinate(x: 17, y: 8), in: &world)
        for x in 16 ... 22 {
            add(.road, at: TileCoordinate(x: x, y: 7))
        }
        for good in HouseTier.merchants.needs(in: world.culture) where !missing.contains(good) {
            self.store(60, good, in: store)
        }
        return store
    }

    /// A full citizen house with a stocked larder.
    @discardableResult
    mutating func addCitizens(at anchor: TileCoordinate = TileCoordinate(x: 17, y: 5)) -> EntityID {
        let house = SignatureFixture.inject(.house, at: anchor, in: &world)
        var population = HousePopulation()
        population.tier = .citizens
        population.population = population.capacity
        for good in HouseTier.citizens.needs(in: world.culture) {
            population.addStock(good, amount: 60)
        }
        world.populations[house] = population
        return house
    }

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
}

// MARK: - A house asks for the luxury

@Test("scenario: the house asks once")
func scenarioTheHouseAsksOnce() throws {
    var sea = TwoIslands.islandGame()
    let colony = try #require(sea.world.colonyIslandID)
    _ = sea.addHomeStore()
    #expect(sea.world.luxuryWish == nil)
    let house = sea.addCitizens()
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
    let wish = try #require(sea.world.luxuryWish)
    #expect(wish.chain == sea.world.culture.luxuryChain)
    #expect(wish.islandID == colony)

    sea.addCitizens(at: TileCoordinate(x: 19, y: 5))
    #expect(sea.told(within: 5).isEmpty)
    try sea.saveAndLoad()
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == wish)
}

@Test("scenario: a house that lacks more does not ask")
func scenarioAHouseThatLacksMoreDoesNotAsk() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore(without: [.beer, .cloth])
    sea.addCitizens()
    #expect(sea.told(within: 5).isEmpty)
    #expect(sea.world.luxuryWish == nil)
}

@Test("A house with room for more residents does not ask")
func aHouseWithRoomDoesNotAsk() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore()
    let house = sea.addCitizens()
    sea.world.populations[house]?.population -= 1
    #expect(sea.told(within: 5).isEmpty)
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
    sea.addCitizens()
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
    let house = sea.addCitizens()
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
}

@Test("A house on an island where the crop grows does not ask")
func aHouseWhereTheCropGrowsDoesNotAsk() throws {
    var sea = TwoIslands.islandGame()
    let home = sea.world.homeIslandID(in: sea.world.tileToIslandMap())
    _ = sea.addHomeStore()
    let index = try #require(sea.world.islands.firstIndex { $0.id == home })
    sea.world.islands[index].climate = .temperate
    sea.addCitizens()
    #expect(sea.told(within: 5).isEmpty)
}

@Test("scenario: nobody asks in other games")
func scenarioNobodyAsksInOtherGames() {
    var sea = TwoIslands()
    _ = sea.addHomeStore()
    sea.addShip()
    sea.addCitizens()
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
    sea.addCitizens()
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
    let first = sea.addCitizens()
    #expect(sea.told(within: 200).isEmpty)
    #expect(sea.world.populations[first]?.tier == .merchants)

    // The next ordinary trip gets the credit.
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(1200)
    let second = sea.addCitizens(at: TileCoordinate(x: 19, y: 5))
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

@Test("scenario: imported beer gives no credit")
func scenarioImportedBeerGivesNoCredit() {
    var sea = TwoIslands.islandGame()
    _ = sea.addHomeStore(without: [])
    let house = sea.addCitizens()
    #expect(sea.told(within: 200).isEmpty)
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
    let house = sea.addCitizens()
    #expect(sea.told(within: 5) == [.houseAskedForLuxury(house: house)])
}
