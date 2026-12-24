import Testing
@testable import CityCore

// Spec: `population-and-needs` / A house moves up with its first luxury.

private let houseSpots = [(17, 5), (19, 5), (21, 5), (20, 8), (22, 8)].map { TileCoordinate(x: $0.0, y: $0.1) }

/// Citizen houses at home that lack only beer, around a town center.
private struct ReadyHouses {
    var sea = TwoIslands.islandGame()
    let hub: EntityID
    var houses: [EntityID] = []

    init(_ count: Int = houseSpots.count, beer: Int, owner: Owner = .player, isIslandGame: Bool = true) {
        if !isIslandGame { sea.world.islandGame = nil }
        hub = sea.addHomeStore()
        sea.store(beer, .beer, in: hub)
        houses = houseSpots.prefix(count).map { sea.addCitizens(at: $0) }
        for id in [hub] + houses {
            sea.world.buildings[id]?.owner = owner
        }
    }

    var merchants: [EntityID] {
        houses.filter { sea.world.populations[$0]?.tier == .merchants }
    }

    /// Runs until the first house moves up, a season at most.
    mutating func runUntilOneMovesUp() {
        for _ in 0 ..< CalendarState.ticksPerSeason where merchants.isEmpty {
            sea.run(1)
        }
    }
}

@Test("scenario: two beers raise two houses")
func scenarioTwoBeersRaiseTwoHouses() {
    var town = ReadyHouses(beer: 2)
    town.runUntilOneMovesUp()
    #expect(town.merchants == Array(town.houses.prefix(2)))
    for house in town.merchants {
        #expect(town.sea.world.populations[house]?.stock(of: .beer) == 1)
    }
    #expect(town.sea.stock(.beer, in: town.hub) == 0)
}

@Test("scenario: the next beer raises the next house")
func scenarioTheNextBeerRaisesTheNextHouse() {
    var town = ReadyHouses(beer: 2)
    town.runUntilOneMovesUp()
    town.sea.run(30)
    #expect(town.merchants.count == 2)
    // Porters serve merchants first, so theirs is full before a beer is left for the next house.
    for house in town.merchants {
        town.sea.world.populations[house]?.addStock(.beer, amount: 60)
    }
    town.sea.store(1, .beer, in: town.hub)
    town.sea.run(1)
    #expect(town.merchants == Array(town.houses.prefix(3)))
    #expect(town.sea.stock(.beer, in: town.hub) == 0)
}

@Test("scenario: other games let every ready house move up")
func scenarioOtherGamesLetEveryReadyHouseMoveUp() {
    var town = ReadyHouses(beer: 2, isIslandGame: false)
    town.runUntilOneMovesUp()
    #expect(town.merchants == town.houses)
}

@Test("A rival's houses move up together, as before")
func rivalHousesMoveUpTogether() {
    var town = ReadyHouses(beer: 2, owner: .rival(1))
    town.runUntilOneMovesUp()
    #expect(town.merchants == town.houses)
}

@Test("A house with a full larder of beer leaves the hub's beer alone")
func fullLarderTakesNothing() {
    var town = ReadyHouses(1, beer: 1)
    town.sea.world.populations[town.houses[0]]?.addStock(.beer, amount: 60)
    town.runUntilOneMovesUp()
    #expect(town.merchants.count == 1)
    #expect(town.sea.stock(.beer, in: town.hub) == 1)
}

@Test("A house that waits for beer still falls back when it went hungry for too long")
func waitingHouseStillDeclines() {
    var town = ReadyHouses(1, beer: 0)
    let house = town.houses[0]
    for _ in 0 ..< 20 {
        town.sea.world.populations[house]?.recordConsumption(of: .food, short: true)
    }
    town.sea.world.populations[house]?.ticksAtTierCondition = HousePopulation.tierChangeTicks - 1
    town.sea.world.tickCount = HousePopulation.consumptionIntervalTicks + 1
    town.sea.run(1)
    #expect(town.sea.world.populations[house]?.tier == .peasants)
}
