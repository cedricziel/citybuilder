import Testing
@testable import CityCore

// Spec: `town-market` / Luxury import (add-reason-to-sail).

private extension MarketFixture {
    static func islandGame(balance: Int64 = 1000, culture: Culture = .northernEuropean, age: Age = .medieval) -> MarketFixture {
        var market = MarketFixture(balance: balance)
        market.world.islandGame = IslandGame(colonyIslandID: nil)
        market.world.culture = culture
        market.world.age = age
        return market
    }
}

@Test("scenario: beer can be bought in an island game")
func scenarioBeerCanBeBoughtInAnIslandGame() {
    var market = MarketFixture.islandGame(balance: 500)
    let events = market.buy(.beer, 2)
    #expect(market.stock(.beer) == 2)
    #expect(trades(events) == [.marketTraded(good: .beer, quantity: 2, total: 64, direction: .bought)])
    #expect(market.world.economy.balance == 436)
    #expect(market.world.marketQuote(.beer) == MarketQuote(
        good: .beer, buyPrice: 32, sellPrice: 8, buyLimit: 3, sellLimit: 20, buyLeft: 1, sellLeft: 20
    ))
}

@Test("scenario: the import has a seasonal limit")
func scenarioTheImportHasASeasonalLimit() {
    var market = MarketFixture.islandGame()
    market.buy(.beer, 20)
    market.buy(.beer, 1)
    #expect(market.stock(.beer) == 3)
}

@Test("scenario: the import grows with the age", arguments: [(Age.antiquity, 3), (.renaissance, 10), (.industrial, 24), (.modern, 24)])
func scenarioTheImportGrowsWithTheAge(age: Age, units: Int) {
    var market = MarketFixture.islandGame(balance: 10000, age: age)
    market.buy(.beer, 30)
    #expect(market.stock(.beer) == units)
}

@Test("scenario: no import in other games")
func scenarioNoImportInOtherGames() {
    var market = MarketFixture()
    #expect(trades(market.buy(.beer, 1)).isEmpty)
    #expect(market.stock(.beer) == 0)
    #expect(market.world.economy.balance == 1000)
}

@Test("Without an island game every quote is the pack's, in every culture and age", arguments: Culture.allCases)
func quotesOfOtherGames(culture: Culture) {
    var market = MarketFixture()
    market.world.culture = culture
    for age in Age.allCases {
        market.world.age = age
        #expect(market.world.marketQuotes == Good.allCases.map { good in
            let terms = good.marketTerms
            return MarketQuote(
                good: good, buyPrice: good.marketPrice(.bought), sellPrice: good.marketPrice(.sold),
                buyLimit: terms.buyLimit, sellLimit: terms.sellLimit, buyLeft: terms.buyLimit, sellLeft: terms.sellLimit
            )
        })
    }
}

@Test("An island game imports its own culture's luxury and nothing else", arguments: Culture.allCases)
func onlyTheOwnLuxuryIsImported(culture: Culture) {
    let own = MarketFixture.islandGame(culture: culture).world, other = MarketFixture().world
    for good in Good.allCases where good != culture.luxury {
        #expect(own.marketQuote(good) == other.marketQuote(good), "\(good)")
    }
    #expect(own.marketQuote(culture.luxury).buyLimit == 3)
    #expect(other.marketQuote(culture.luxury).buyLimit == 0)
}

@Test("scenario: the import never makes money", arguments: Culture.allCases)
func scenarioTheImportNeverMakesMoney(culture: Culture) throws {
    let luxury = culture.luxury
    let favour = try #require(OrderRules.rivalPriceBonusPercent.max())
    for age in Age.allCases {
        let price = MarketFixture.islandGame(culture: culture, age: age).world.marketQuote(luxury).buyPrice
        for sale in [luxury.marketPrice(.sold), luxury.basePrice, luxury.rivalPrice(.sold, bonusPercent: favour)] {
            #expect(price > sale, "\(age)")
        }
    }
}
