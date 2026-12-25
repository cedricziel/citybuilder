import Testing
@testable import CityCore

// Spec: `population-and-needs` / A house moves up with its first luxury,
// Citizens keep one of their luxury.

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

// MARK: - Citizens keep one of their luxury

/// Citizens' houses at home whose store lacks bread, tools and cloth.
private func citizens(_ count: Int, beer: Int) -> (sea: TwoIslands, hub: EntityID, houses: [EntityID]) {
    var sea = TwoIslands.islandGame()
    let hub = sea.addHomeStore(without: [.beer, .bread, .tools, .cloth])
    sea.store(beer, .beer, in: hub)
    let houses = houseSpots.prefix(count).map { sea.addCitizens(at: $0) }
    return (sea, hub, houses)
}

private extension TwoIslands {
    func beer(in houses: [EntityID]) -> [Int] {
        houses.map { world.populations[$0]?.stock(of: .beer) ?? 0 }
    }

    func tax(of house: EntityID) -> Int64 {
        world.populations[house].map { world.houseTax(house: house, population: $0, sources: []) } ?? 0
    }
}

@Test("scenario: each house of citizens keeps one beer")
func scenarioEachHouseOfCitizensKeepsOneBeer() {
    var (sea, hub, houses) = citizens(3, beer: 2)
    sea.run(1)
    #expect(sea.beer(in: houses) == [1, 1, 0])
    #expect(sea.stock(.beer, in: hub) == 0)
    sea.store(5, .beer, in: hub)
    sea.run(Int(CalendarState.ticksPerSeason))
    #expect(sea.beer(in: houses) == [1, 1, 1])
    #expect(sea.stock(.beer, in: hub) == 4)
}

@Test("scenario: a house that keeps a beer pays more")
func scenarioAHouseThatKeepsABeerPaysMore() {
    var (sea, _, houses) = citizens(2, beer: 1)
    #expect(sea.tax(of: houses[0]) == 12)
    sea.run(1)
    #expect(houses.map { sea.tax(of: $0) } == [14, 12])
    sea.world.populations[houses[0]]?.population = 0
    #expect(sea.tax(of: houses[0]) == 0)
}

@Test("scenario: the beer it keeps takes the house up")
func scenarioTheBeerItKeepsTakesTheHouseUp() {
    var (sea, hub, houses) = citizens(1, beer: 1)
    sea.run(1)
    for good in [Good.bread, .tools, .cloth] {
        sea.store(60, good, in: hub)
    }
    sea.run(Int(HousePopulation.tierChangeTicks) + 1)
    #expect(sea.world.populations[houses[0]]?.tier == .merchants)
    #expect(sea.stock(.beer, in: hub) == 0)
}

@Test("scenario: a ready house comes first")
func scenarioAReadyHouseComesFirst() {
    var (sea, hub, houses) = citizens(3, beer: 1)
    for good in [Good.bread, .tools, .cloth] {
        sea.store(60, good, in: hub)
    }
    // The first two have room for a resident, so only the last one is ready.
    for house in houses.prefix(2) {
        sea.world.populations[house]?.population -= 1
        sea.world.populations[house]?.ticksAtCurrentSatisfaction = 0
    }
    sea.run(1)
    #expect(sea.beer(in: houses) == [0, 0, 0])
    #expect(sea.stock(.beer, in: hub) == 1)
    sea.world.populations[houses[2]]?.ticksAtTierCondition = HousePopulation.tierChangeTicks - 1
    sea.run(1)
    #expect(sea.beer(in: houses) == [0, 0, 1])
    #expect(sea.world.populations[houses[2]]?.tier == .merchants)
}

@Test("scenario: a hub with merchants keeps its beer for them")
func scenarioAHubWithMerchantsKeepsItsBeerForThem() {
    var (sea, hub, houses) = citizens(2, beer: 0)
    sea.world.populations[houses[1]]?.tier = .merchants
    sea.world.populations[houses[1]]?.addStock(.beer, amount: 60)
    sea.store(1, .beer, in: hub)
    sea.run(1)
    #expect(sea.beer(in: houses)[0] == 0)
    #expect(sea.stock(.beer, in: hub) == 1)
}

@Test("scenario: other games leave the beer in store")
func scenarioOtherGamesLeaveTheBeerInStore() {
    var (sea, hub, houses) = citizens(2, beer: 2)
    sea.world.islandGame = nil
    sea.run(5)
    #expect(sea.beer(in: houses) == [0, 0])
    #expect(sea.stock(.beer, in: hub) == 2)
    sea.world.populations[houses[0]]?.addStock(.beer, amount: 1)
    #expect(sea.tax(of: houses[0]) == 12)
}

@Test("A rival's citizens leave the beer in store")
func rivalCitizensLeaveTheBeerInStore() {
    var (sea, hub, houses) = citizens(1, beer: 1)
    for id in [hub, houses[0]] {
        sea.world.buildings[id]?.owner = .rival(1)
    }
    sea.run(5)
    #expect(sea.beer(in: houses) == [0])
}
