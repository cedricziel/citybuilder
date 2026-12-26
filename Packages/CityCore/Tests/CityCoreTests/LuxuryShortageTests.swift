import Foundation
import Testing
@testable import CityCore

// Spec: `population-and-needs` / The first family that loses the luxury is
// reported, A house can say why it has no luxury, The town knows what its
// merchants drink.

private let secondSpot = TileCoordinate(x: 19, y: 5)

/// A house of merchants at home without beer, whose market has sold out.
private struct DryTown {
    /// Long enough for a house to use up its grace and fall back.
    static let untilTheFall = 500

    var sea = TwoIslands.islandGame()
    let hub: EntityID
    private(set) var house = EntityID(raw: 0)

    init(without missing: Set<Good> = [.beer]) {
        hub = sea.addHomeStore(without: missing)
        house = addMerchants(without: missing)
        sea.world.market.record(sea.world.marketLeft(.beer, .bought), of: .beer, .bought)
    }

    var colony: IslandID? {
        sea.world.colonyIslandID
    }

    var tier: HouseTier? {
        sea.world.populations[house]?.tier
    }

    var shortage: LuxurySupply? {
        sea.world.luxuryShortage(of: house)
    }

    /// A house of merchants with a larder that holds all but `missing`.
    mutating func addMerchants(
        at spot: TileCoordinate = TileCoordinate(x: 17, y: 5), without missing: Set<Good> = [.beer]
    ) -> EntityID {
        let house = sea.addCitizens(at: spot)
        var population = HousePopulation()
        population.tier = .merchants
        population.population = population.capacity
        for good in HouseTier.merchants.needs(in: sea.world.culture) where !missing.contains(good) {
            population.addStock(good, amount: 60)
        }
        sea.world.populations[house] = population
        return house
    }

    /// Runs `ticks` and returns the houses reported for losing the luxury.
    mutating func reported(within ticks: Int = untilTheFall) -> [EntityID] {
        (0 ..< ticks).flatMap { _ in
            sea.world.tick().events.compactMap {
                if case let .familyLostLuxury(house) = $0 { house } else { nil }
            }
        }
    }

    /// Runs until the house has been short of beer once.
    mutating func runUntilShort() {
        sea.run(Int(HousePopulation.consumptionIntervalTicks))
    }

    mutating func growNoHopsAnywhere() {
        for index in sea.world.islands.indices {
            sea.world.islands[index].climate = .tropical
        }
    }
}

// MARK: - The first family that loses the luxury is reported

@Test("The player's stores hold the luxury; a rival's store is not the player's")
func storesHoldTheLuxury() {
    var town = DryTown()
    #expect(!town.sea.world.storesHoldLuxury)
    _ = town.sea.world.stockpiles[town.hub]?.deposit(.beer, amount: 1)
    #expect(town.sea.world.storesHoldLuxury)
    town.sea.world.buildings[town.hub]?.owner = .rival(1)
    #expect(!town.sea.world.storesHoldLuxury)
}

@Test("A card passes the house's hub from the snapshot and reads the same")
func aCardPassesTheHousesHubFromTheSnapshot() {
    var town = DryTown()
    town.runUntilShort()
    let world = town.sea.world
    let hub = world.snapshot().marketServing[town.house]?.hub
    #expect(world.luxuryShortage(of: town.house, servedBy: hub) != nil)
    #expect(world.luxuryShortage(of: town.house, servedBy: hub) == world.luxuryShortage(of: town.house))
}

@Test("scenario: the first family that runs out of beer is reported")
func scenarioTheFirstFamilyThatRunsOutOfBeerIsReported() {
    var town = DryTown()
    #expect(town.reported() == [town.house])
    #expect(town.tier == .citizens)
}

@Test("scenario: a second family is not reported")
func scenarioASecondFamilyIsNotReported() throws {
    var town = DryTown()
    #expect(town.reported().count == 1)
    let second = town.addMerchants(at: secondSpot)
    #expect(town.reported().isEmpty)
    #expect(town.sea.world.populations[second]?.tier == .citizens)

    try town.sea.saveAndLoad()
    let third = town.addMerchants(at: TileCoordinate(x: 21, y: 5))
    #expect(town.reported().isEmpty)
    #expect(town.sea.world.populations[third]?.tier == .citizens)
}

@Test("scenario: hunger is not a lack of beer")
func scenarioHungerIsNotALackOfBeer() {
    var town = DryTown(without: [.bread])
    #expect(town.reported().isEmpty)
    #expect(town.tier == .citizens)

    let second = town.addMerchants(at: secondSpot)
    town.sea.world.stockpiles[town.hub]?.withdraw(.beer, amount: 60)
    #expect(town.reported() == [second])
}

@Test("scenario: sailors need no word about beer")
func scenarioSailorsNeedNoWordAboutBeer() {
    var town = DryTown()
    let colony = town.colony
    town.sea.world.islandGame?.luxuryFrom = colony
    #expect(town.reported().isEmpty)
    #expect(town.tier == .citizens)
}

@Test("A town whose ship is on its way for hops is not told")
func aShipOnItsWayKeepsTheTownUntold() {
    var town = DryTown()
    town.sea.addShip()
    town.sea.store(12, .hops, in: town.sea.colonyPort)
    town.sea.bringHome(.hops)
    #expect(town.sea.world.shipsLuxuryHome)
    #expect(town.reported().isEmpty)
    #expect(town.tier == .citizens)
}

@Test("scenario: a rival's family is not reported")
func scenarioARivalsFamilyIsNotReported() {
    var town = DryTown()
    for id in [town.hub, town.house] {
        town.sea.world.buildings[id]?.owner = .rival(1)
    }
    #expect(town.reported().isEmpty)
    #expect(town.tier == .citizens)
}

@Test("scenario: older island games can still be told")
func scenarioOlderIslandGamesCanStillBeTold() throws {
    var town = DryTown()
    let save = try #require(String(bytes: JSONEncoder().encode(town.sea.world), encoding: .utf8))
    #expect(!save.contains("firstFallen"), "a save without the value is what an older game wrote")
    try town.sea.saveAndLoad()
    #expect(town.reported() == [town.house])
}

@Test("scenario: a town without an island for hops is told too")
func scenarioATownWithoutAnIslandForHopsIsToldToo() {
    var town = DryTown()
    town.growNoHopsAnywhere()
    #expect(town.reported() == [town.house])
}

@Test("Other games report no family")
func otherGamesReportNoFamily() {
    var town = DryTown()
    town.sea.world.islandGame = nil
    #expect(town.reported().isEmpty)
    #expect(town.tier == .citizens)
    #expect(town.shortage == nil)
    #expect(town.sea.world.luxurySupply == nil)
}

// MARK: - A house can say why it has no luxury

@Test("scenario: a house after the fall knows what is missing")
func scenarioAHouseAfterTheFallKnowsWhatIsMissing() throws {
    var town = DryTown()
    let colony = try #require(town.colony)
    #expect(town.shortage == nil, "nobody is short yet")
    town.runUntilShort()
    let answer = LuxurySupply(soldOutUntil: .summer, source: .grows(on: colony))
    #expect(town.tier == .merchants)
    #expect(town.shortage == answer)
    #expect(town.reported(within: 350) == [town.house])
    #expect(town.tier == .citizens)
    #expect(town.shortage == answer)
}

@Test("scenario: card and market turn with the season together")
func scenarioCardAndMarketTurnWithTheSeasonTogether() {
    var town = DryTown()
    #expect(town.reported().count == 1)
    while town.sea.world.date.season == .spring {
        #expect(town.shortage?.soldOutUntil == .summer)
        #expect(town.sea.world.marketLeft(.beer, .bought) == 0)
        town.sea.run(1)
    }
    #expect(town.sea.world.marketLeft(.beer, .bought) == 3)
    #expect(town.shortage != nil)
    #expect(town.shortage?.soldOutUntil == nil)
}

@Test("After winter comes spring")
func afterWinterComesSpring() {
    #expect(Season.allCases.map(\.next) == [.summer, .autumn, .winter, .spring])
}

@Test("scenario: a house that lacks more gives no answer")
func scenarioAHouseThatLacksMoreGivesNoAnswer() {
    var hungry = DryTown(without: [.beer, .bread])
    hungry.runUntilShort()
    #expect(hungry.sea.world.populations[hungry.house]?.shortGoods == [.beer, .bread])
    #expect(hungry.shortage == nil)

    var town = DryTown(without: [.beer, .tools])
    let citizens = town.sea.addCitizens(at: secondSpot)
    town.sea.run(1)
    #expect(town.sea.world.luxuryShortage(of: citizens) == nil)
    town.sea.store(5, .tools, in: town.hub)
    #expect(town.sea.world.luxuryShortage(of: citizens) != nil)
}

@Test("A house gives no answer while its market holds beer, for a rival, or in a fever")
func noAnswerForOtherHouses() throws {
    var town = DryTown()
    let citizens = town.sea.addCitizens(at: secondSpot)
    town.sea.run(1)
    func answers(_ world: World) -> Bool {
        world.luxuryShortage(of: citizens) != nil
    }
    #expect(answers(town.sea.world))
    #expect(town.sea.world.luxuryShortage(of: town.hub) == nil)

    var supplied = town
    supplied.sea.store(1, .beer, in: town.hub)
    #expect(!answers(supplied.sea.world))

    var rival = town
    rival.sea.world.buildings[citizens]?.owner = .rival(1)
    #expect(!answers(rival.sea.world))

    var roomy = town
    roomy.sea.world.populations[citizens]?.population -= 1
    #expect(!answers(roomy.sea.world))

    var sick = town
    let bounds = try #require(sick.sea.world.buildings[citizens]?.bounds)
    sick.sea.world.seasonalEvents.active = ActiveSeasonalEvent(event: .fever, startTick: 0, lastTick: .max)
    sick.sea.world.seasonalEvents.marked = MarkedArea(around: bounds, radius: 0)
    #expect(!answers(sick.sea.world))
}

@Test("scenario: waiting hops are counted")
func scenarioWaitingHopsAreCounted() throws {
    var town = DryTown()
    let colony = try #require(town.colony)
    town.runUntilShort()
    town.sea.store(12, .hops, in: town.sea.colonyPort)
    #expect(town.shortage?.source == .grows(on: colony), "no ship could fetch them")
    let ship = town.sea.addShip()
    #expect(town.shortage?.source == .waits(units: 12, on: colony))

    town.sea.store(5, .wood, in: town.sea.colonyPort)
    town.sea.bringHome(.wood)
    #expect(town.sea.world.ships[ship]?.routeID != nil)
    #expect(town.shortage?.source == .grows(on: colony), "the ship has a route")
}

@Test("scenario: a first trip is not too little")
func scenarioAFirstTripIsNotTooLittle() throws {
    var town = DryTown()
    let colony = try #require(town.colony)
    town.runUntilShort()
    town.sea.addShip()
    town.sea.store(12, .hops, in: town.sea.colonyPort)
    town.sea.bringHome(.hops)
    #expect(town.sea.world.shipsLuxuryHome)
    #expect(town.shortage?.source == .onTheWay)

    town.sea.world.islandGame?.luxuryFrom = colony
    #expect(town.shortage?.source == .tooLittle(from: colony))
    town.sea.store(4, .hops, in: town.sea.homePort)
    #expect(town.shortage?.source == .onTheWay, "these hops wait for the brewery")
}

@Test("scenario: no island grows the crop")
func scenarioNoIslandGrowsTheCrop() {
    var town = DryTown()
    town.growNoHopsAnywhere()
    town.runUntilShort()
    #expect(town.shortage == LuxurySupply(soldOutUntil: .summer, source: .nowhere))
}

@Test("A supply names the island to fetch the crop from, where it has one")
func aSupplyNamesTheIslandToFetchFrom() {
    let island: IslandID = 3
    #expect(LuxurySupply.Source.grows(on: island).island == island)
    #expect(LuxurySupply.Source.waits(units: 12, on: island).island == island)
    #expect(LuxurySupply.Source.tooLittle(from: island).island == island)
    #expect(LuxurySupply.Source.onTheWay.island == nil)
    #expect(LuxurySupply.Source.nowhere.island == nil)
}

// MARK: - The town knows what its merchants drink

@Test("scenario: full houses drink for a whole season")
func scenarioFullHousesDrinkForAWholeSeason() {
    var town = DryTown()
    _ = town.addMerchants(at: secondSpot)
    let empty = town.addMerchants(at: TileCoordinate(x: 21, y: 5))
    town.sea.world.populations[empty]?.population = 0
    town.sea.addCitizens(at: TileCoordinate(x: 20, y: 8))
    #expect(town.sea.world.merchantsLuxuryPerSeason == 12)

    let rival = town.addMerchants(at: TileCoordinate(x: 22, y: 8))
    town.sea.world.buildings[rival]?.owner = .rival(1)
    #expect(town.sea.world.merchantsLuxuryPerSeason == 12)
}
