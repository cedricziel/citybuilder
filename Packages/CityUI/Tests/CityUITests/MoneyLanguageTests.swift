import Foundation
import Testing
@testable import CityCore
@testable import CityUI

@MainActor
@Suite("Money follows the game's language, not the device's region")
struct MoneyLanguageTests {
    @Test(arguments: [(Language.de, "$1.234"), (Language.en, "$1,234")])
    func moneyIsGroupedAsTheLanguageGroups(language: Language, expected: String) throws {
        try Language.$scoped.withValue(language) {
            var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
            for _ in 0 ..< Int(CalendarState.ticksPerSeason) {
                world.tick()
            }
            world.economy.balance = 1234
            #expect(HUDViewModel(money: 1234, population: 0).formattedMoney == expected)
            #expect(FirstStepsLedger.money(1234) == expected)
            let standing = try #require(StandingsPanelModel(world: world).rows.first)
            #expect(standing.wealth == expected)
            let card = try #require(boardSession([order(1, reward: 1234)]).ordersBoard.cards.first)
            #expect(card.reward == expected)
        }
    }

    @Test(arguments: [(Language.de, "."), (Language.en, ",")])
    func theStatisticsGroupTheirWealthTheSameWay(language: Language, separator: String) throws {
        try Language.$scoped.withValue(language) {
            var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
            world.economy.balance = 1_234_000
            for _ in 0 ..< Int(CalendarState.ticksPerSeason) {
                world.tick()
            }
            let standing = try #require(StatisticsModel(world: world).standings.first)
            #expect(standing.wealth.hasPrefix("$1\(separator)"))
        }
    }
}
