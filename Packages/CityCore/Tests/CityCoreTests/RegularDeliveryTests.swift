import Foundation
import Testing
@testable import CityCore

// Spec: `town-market` / Regular delivery of the luxury (add-regular-delivery).

private extension MarketFixture {
    static func islands(balance: Int64 = 1000, age: Age = .renaissance, beer: Int = 0, isOn: Bool = true) -> MarketFixture {
        var market = MarketFixture(balance: balance)
        market.world.islandGame = IslandGame(colonyIslandID: nil)
        market.world.age = age
        market.world.stockpiles[market.townCenter]?.deposit(.beer, amount: beer)
        if isOn {
            // Stands for a delivery of an earlier season.
            market.world.islandGame?.lastDelivery = DeliveryReport(amount: 7, bought: 7, shortfall: nil)
        }
        return market
    }

    /// Only what the turn of a season does, so no upkeep blurs the balance.
    @discardableResult
    mutating func beginSeason() -> [WorldEvent] {
        var events: [WorldEvent] = []
        world.tickCount = CalendarState.ticksPerSeason
        world.runCalendarSystem(events: &events)
        return trades(events)
    }

    var last: DeliveryReport? {
        world.regularDelivery?.last
    }
}

@Test("scenario: a delivery comes with the season")
func scenarioADeliveryComesWithTheSeason() {
    var market = MarketFixture.islands()
    let events = market.beginSeason()
    #expect(events == [.marketTraded(good: .beer, quantity: 7, total: 224, direction: .bought)])
    #expect(market.stock(.beer) == 7)
    #expect(market.world.economy.balance == 776)
    #expect(market.last == DeliveryReport(amount: 7, bought: 7, shortfall: nil))
}

@Test("the delivery comes on the first tick of a season and on no other")
func deliveryComesOncePerSeason() {
    var market = MarketFixture.islands()
    market.world.tickCount = CalendarState.ticksPerSeason - 2
    #expect(trades(market.world.tick().events).isEmpty)
    #expect(trades(market.world.tick().events).count == 1)
    #expect(trades(market.world.tick().events).isEmpty)
}

@Test("scenario: switching it on delivers at once")
func scenarioSwitchingItOnDeliversAtOnce() {
    var market = MarketFixture.islands(age: .medieval, isOn: false)
    #expect(market.world.regularDelivery == RegularDelivery(
        townCenter: market.townCenter, good: .beer, amount: 3, price: 32, last: nil
    ))
    #expect(market.world.regularDelivery?.isOn == false)
    #expect(trades(market.run(.setRegularDelivery(true))).count == 1)
    #expect(market.stock(.beer) == 3)
    #expect(market.world.regularDelivery?.isOn == true)
    #expect(trades(market.run(.setRegularDelivery(true))).isEmpty)
    #expect(trades(market.buy(.beer, 5)).isEmpty)
}

@Test("a delivery that is switched off brings nothing more")
func switchedOffBringsNothing() {
    var market = MarketFixture.islands()
    market.run(.setRegularDelivery(false))
    #expect(market.beginSeason().isEmpty)
    #expect(market.world.regularDelivery?.isOn == false)
}

@Test("scenario: a delivery counts against the season's limit")
func scenarioADeliveryCountsAgainstTheSeasonsLimit() {
    var market = MarketFixture.islands(balance: 10000, age: .industrial)
    market.beginSeason()
    let events = trades(market.buy(.beer, 30))
    #expect(events == [.marketTraded(good: .beer, quantity: 17, total: 544, direction: .bought)])
}

@Test("scenario: stores that hold enough get no delivery", arguments: [(5, 2), (7, 0), (12, 0)])
func scenarioStoresThatHoldEnoughGetNoDelivery(held: Int, bought: Int) {
    var market = MarketFixture.islands(beer: held)
    market.beginSeason()
    #expect(market.stock(.beer) == held + bought)
    #expect(market.last == DeliveryReport(amount: 7, bought: bought, shortfall: .storesHadEnough))
}

@Test("scenario: the delivery leaves the treasury its floor")
func scenarioTheDeliveryLeavesTheTreasuryItsFloor() {
    var market = MarketFixture.islands(balance: 570)
    market.beginSeason()
    #expect(market.stock(.beer) == 2)
    #expect(market.world.economy.balance == 506)
    #expect(market.last == DeliveryReport(amount: 7, bought: 2, shortfall: .treasury))
}

@Test("scenario: no delivery at the floor", arguments: [Int64(531), 500, 90, -40])
func scenarioNoDeliveryAtTheFloor(balance: Int64) {
    var market = MarketFixture.islands(balance: balance)
    #expect(market.beginSeason().isEmpty)
    #expect(market.world.economy.balance == balance)
    #expect(market.last == DeliveryReport(amount: 7, bought: 0, shortfall: .treasury))
}

@Test("no balance ends below the floor through a delivery, whether the season or the switch brings it")
func noDeliveryPassesTheFloor() {
    for balance in Int64(500) ... 740 {
        var season = MarketFixture.islands(balance: balance)
        season.beginSeason()
        #expect(season.world.economy.balance >= RegularDelivery.treasuryFloor)
        #expect(season.stock(.beer) == min(7, Int(balance - 500) / 32))

        var events: [WorldEvent] = []
        var switched = MarketFixture.islands(balance: balance, isOn: false)
        switched.world.apply(.setRegularDelivery(true), events: &events)
        #expect(switched.world.economy.balance == season.world.economy.balance)
    }
}

@Test("the town center alone has room for every age's delivery, so room never keeps one short")
func aDeliveryAlwaysFits() throws {
    let room = try #require(World.newStockpile(for: .townCenter)?.room(for: .beer))
    for age in Age.allCases {
        #expect(room >= age.luxuryImport.delivery)
    }
}

@Test("a delivery that finds the import bought by hand says the market had no more")
func importBoughtByHand() {
    var market = MarketFixture.islands(isOn: false)
    market.buy(.beer, 10)
    market.world.stockpiles[market.townCenter]?.withdraw(.beer, amount: 10)
    #expect(trades(market.run(.setRegularDelivery(true))).isEmpty)
    #expect(market.last == DeliveryReport(amount: 7, bought: 0, shortfall: .marketHadNoMore))
}

@Test("without a home town center nothing comes, and the switch keeps its setting")
func withoutATownCenterNothingComes() {
    var market = MarketFixture.islands()
    let center = market.world.buildings.removeValue(forKey: market.townCenter)
    #expect(market.beginSeason().isEmpty)
    #expect(market.world.regularDelivery == nil)
    market.world.buildings[market.townCenter] = center
    #expect(market.beginSeason().count == 1)
}

@Test("scenario: no delivery in other games")
func scenarioNoDeliveryInOtherGames() {
    var market = MarketFixture()
    #expect(market.world.regularDelivery == nil)
    let before = market.world.economy.balance
    #expect(trades(market.run(.setRegularDelivery(true))).isEmpty)
    #expect(market.beginSeason().isEmpty)
    #expect(market.stock(.beer) == 0)
    #expect(market.world.economy.balance == before)
    #expect(market.world.islandGame == nil)
}

@Test("scenario: the delivery survives save and load")
func scenarioTheDeliverySurvivesSaveAndLoad() throws {
    var market = MarketFixture.islands()
    market.world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(market.world))
    #expect(market.beginSeason().count == 1)
    #expect(market.stock(.beer) == 7)
}

@Test("scenario: older saves have no delivery")
func scenarioOlderSavesHaveNoDelivery() throws {
    let saved = Data(#"{"colonyIslandID": 2, "hasThanked": true, "hasHadRoute": true}"#.utf8)
    var market = MarketFixture.islands()
    market.world.islandGame = try JSONDecoder().decode(IslandGame.self, from: saved)
    #expect(market.world.regularDelivery?.isOn == false)
    #expect(market.beginSeason().isEmpty)
}
