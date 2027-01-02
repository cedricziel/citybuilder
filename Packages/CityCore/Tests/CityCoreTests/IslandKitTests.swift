import Testing
@testable import CityCore

// The island sweeps' scripted player, checked without playing a game.

/// The town center eats what it gets, so an import bought in two goes is used
/// up twice and never builds up (`let-a-wood-last` design D11).
@Test("The script takes the whole import in one go", arguments: [Age.medieval, .renaissance, .industrial])
func theScriptTakesTheWholeImportInOneGo(age: Age) throws {
    var world = World.newGame(
        layout: .archipelago, seed: 0, difficulty: .normal, seasonalEvents: false, islandGame: true
    )
    world.age = age
    world.economy.balance = 10000
    var kit = try #require(IslandKit(world, plan: .buys))
    // What else merchants need is there, so the kit buys the luxury too.
    for good in [Good.bread, .tools, .cloth] {
        world.stockpiles[kit.home.id]?.deposit(good, amount: 1)
    }
    _ = kit.takeTurn(&world)
    world.tick()
    let quote = world.marketQuote(world.culture.luxury)
    #expect(quote.buyLimit > 0)
    #expect(quote.buyLeft == 0)
}
