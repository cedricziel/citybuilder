import Testing
@testable import CityCore
@testable import CityUI

// platform-shells scenarios of openspec/changes/open-market-sheet: the rows' numbers, amounts,
// reasons and the order of an open market (design D5-D7).

/// The island game of seed 0 whose citizens ask for beer, with $1,000 and the home town center
/// selected.
@MainActor
func beerWishSession(_ change: (inout World, EntityID) -> Void = { _, _ in }) throws -> (GameSession, EntityID) {
    var world = UITestSeed.wishWorld()
    _ = world.tick()
    world.economy.balance = 1000
    let center = try #require(world.regularDelivery?.townCenter)
    change(&world, center)
    let session = GameSession(world: world)
    session.selectedTile = world.buildings[center]?.anchor
    return (session, center)
}

@MainActor
@Test("scenario: Town market rows, as numbers")
func rowsCarryNumbers() throws {
    let (session, _) = try marketSession { world, center in
        world.stockpiles[center] = Stockpile(capacity: 200)
        world.stockpiles[center]?.deposit(.wood, amount: 24)
        world.stockpiles[center]?.deposit(.tools, amount: 30)
    }
    let wood = try marketRow(.wood, in: session)
    #expect((wood.stock, wood.buyPrice, wood.sellPrice) == (24, 6, 2))
    let tools = try marketRow(.tools, in: session)
    #expect((tools.stock, tools.isBuyable, tools.sellPrice) == (30, false, 15))
    #expect(session.townMarket?.balance == 1000)
}

@MainActor
@Test("scenario: Max. for beer")
func maxBuysWhatIsLeftThisSeason() throws {
    let (session, center) = try beerWishSession()
    session.openMarket()
    let beer = try marketRow(.beer, in: session)
    #expect(beer.amount(.bought, .max) == 3)
    #expect(beer.buyPrice * 3 == 96)
    // The island game's neighbours have their own commands waiting.
    let waiting = session.world.pendingCommands
    session.trade(.bought, .beer, beer.amount(.bought, .max))
    #expect(session.world.pendingCommands == waiting + [.marketBuy(center, .beer, 3)])
}

/// Spec: `platform-shells` / A trade button says what it does; task 2.2: for each limit in turn
/// the money changes by exactly the amount times the price.
enum Limit: CaseIterable, Sendable {
    case season, money, room

    var amount: Int {
        switch self {
        case .season: 2
        case .money: 3
        case .room: 4
        }
    }

    func apply(to world: inout World, at center: EntityID) {
        switch self {
        case .season: world.market.record(8, of: .wood, .bought)
        case .money: world.economy.balance = 20
        case .room:
            world.stockpiles[center] = Stockpile(capacity: 4)
        }
    }
}

@MainActor
@Test("scenario: Fewer than chosen", arguments: Limit.allCases)
func aButtonTradesWhatItNames(limit: Limit) throws {
    let (session, center) = try marketSession { limit.apply(to: &$0, at: $1) }
    session.openMarket()
    session.chooseMarketAmount(.five, for: .wood)
    let wood = try marketRow(.wood, in: session)
    #expect(wood.amount(.bought, .five) == limit.amount)
    let before = session.world.economy.balance
    session.trade(.bought, .wood, wood.amount(.bought, .five))
    #expect(session.world.pendingCommands == [.marketBuy(center, .wood, limit.amount)])
    session.step()
    #expect(before - session.world.economy.balance == Int64(limit.amount) * wood.buyPrice)
}

@MainActor
@Test("scenario: A trade button that sells names no more than the stock")
func sellingStopsAtTheStock() throws {
    let (session, center) = try marketSession { world, center in
        world.stockpiles[center] = Stockpile(capacity: 200)
        world.stockpiles[center]?.deposit(.wood, amount: 3)
    }
    session.openMarket()
    session.chooseMarketAmount(.max, for: .wood)
    let named = try marketRow(.wood, in: session).amount(.sold, .max)
    #expect(named == 3)
    session.trade(.sold, .wood, named)
    #expect(session.world.pendingCommands == [.marketSell(center, .wood, 3)])
}

@MainActor
@Test("scenario: Buy disabled at the limit, for every amount")
func noAmountBuysPastTheLimit() throws {
    let (session, _) = try marketSession { world, _ in world.market.record(10, of: .wood, .bought) }
    session.openMarket()
    let wood = try marketRow(.wood, in: session)
    #expect(MarketAmount.allCases.allSatisfy { wood.amount(.bought, $0) == 0 })
    session.trade(.bought, .wood, wood.amount(.bought, .max))
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: Reasons to buy nothing")
func reasonsToBuyNothing() throws {
    let (soldOut, _) = try beerWishSession { world, _ in
        world.market.record(3, of: .beer, .bought)
        world.economy.balance = 0
    }
    #expect(try marketRow(.beer, in: soldOut).block(.bought) == .soldOut, "sold out comes before no money")
    let (full, _) = try marketSession { world, center in
        world.stockpiles[center] = Stockpile(capacity: 1)
        world.stockpiles[center]?.deposit(.tools, amount: 1)
        world.economy.balance = 0
    }
    #expect(try marketRow(.wood, in: full).block(.bought) == .storesFull, "full stores come before no money")
    let (poor, _) = try marketSession { world, _ in world.economy.balance = 5 }
    #expect(try marketRow(.planks, in: poor).block(.bought) == .noMoney)
    #expect(try marketRow(.bread, in: poor).block(.bought) == .notSold)
}

@MainActor
@Test("scenario: Reasons to sell nothing")
func reasonsToSellNothing() throws {
    let (session, _) = try marketSession { world, center in
        world.stockpiles[center]?.deposit(.tools, amount: 5)
        world.market.record(20, of: .tools, .sold)
    }
    #expect(try marketRow(.iron, in: session).block(.sold) == .noStock)
    #expect(try marketRow(.tools, in: session).block(.sold) == .noMoreWanted)
    let quote = MarketQuote(good: .wood, buyPrice: 6, sellPrice: 2, buyLimit: 10, sellLimit: 0, buyLeft: 10, sellLeft: 0)
    let section = TownMarketSection(
        quotes: [quote], reach: MarketReach(room: [:], stock: [:]), balance: 100, isGameOver: false
    )
    #expect(section.rows.first?.block(.sold) == .notWanted, "never bought comes before no stock")
}

@MainActor
@Test("scenario: The market is locked after the game")
func everyReasonIsTheEndAfterIt() throws {
    let (session, _) = try marketSession { world, _ in world.economy.gameOver = true }
    let wood = try marketRow(.wood, in: session)
    #expect((wood.block(.bought), wood.block(.sold)) == (.gameOver, .gameOver))
    session.openMarket()
    #expect(session.marketVisit == nil)
}

@MainActor
@Test("scenario: Beer is first and open")
func theWishedGoodComesFirstAndOpen() throws {
    let (session, center) = try beerWishSession()
    let waiting = session.world.pendingCommands
    session.openMarket()
    let visit = try #require(session.marketVisit)
    #expect(visit.townCenter == center)
    #expect(visit.goods.prefix(2) == [.beer, .wood])
    #expect(visit.openGood == .beer)
    #expect(visit.amount(for: .beer) == .max)
    #expect(visit.amount(for: .wood) == .one)
    #expect(session.marketWish == .beer)
    #expect(session.world.pendingCommands == waiting)
}

@MainActor
@Test("scenario: No wish, nothing open")
func withoutAWishNothingIsOpen() throws {
    let (session, _) = try marketSession()
    session.openMarket()
    let visit = try #require(session.marketVisit)
    #expect(visit.goods.first == .wood)
    #expect(visit.openGood == nil)
    #expect(session.marketWish == nil)
    let quotes = session.world.marketQuotes.map(\.good)
    #expect(visit.goods == visit.goods.sorted { quotes.firstIndex(of: $0) ?? 0 < quotes.firstIndex(of: $1) ?? 0 })
}

@MainActor
@Test("A regular delivery's good comes first, closed, without a wish")
func theDeliveredGoodComesFirstClosed() throws {
    var world = World.newGame(layout: .archipelago, seed: 0, islandGame: true)
    world.economy.balance = 1000
    let center = try #require(world.regularDelivery?.townCenter)
    let session = GameSession(world: world)
    session.selectedTile = world.buildings[center]?.anchor
    session.openMarket()
    #expect(session.marketVisit?.goods.first == .beer)
    #expect(session.marketVisit?.openGood == nil)
    #expect(session.marketWish == nil)
}

@MainActor
@Test("scenario: Rows stay in place")
func theOrderStaysWhenTheWishIsMet() throws {
    let (session, _) = try beerWishSession()
    session.openMarket()
    let order = session.marketVisit?.goods
    let island = session.world.luxuryIslandID
    session.world.islandGame?.luxuryFrom = island
    session.step()
    #expect(session.marketWish == nil, "the heading goes")
    #expect(session.marketVisit?.goods == order)
}

@MainActor
@Test("A good that newly belongs in the list joins at the end, above Other goods")
func aNewGoodJoinsAtTheEnd() throws {
    let (session, center) = try marketSession()
    session.openMarket()
    let before = try #require(session.marketVisit?.goods)
    #expect(!before.contains(.tools))
    session.world.stockpiles[center]?.deposit(.tools, amount: 2)
    session.step()
    #expect(session.marketVisit?.goods == before + [.tools])
    let market = try #require(session.townMarket)
    let others = try #require(session.marketVisit).otherRows(in: market).map(\.good)
    #expect(!others.contains(.tools))
}

@MainActor
@Test("scenario: A tap on a row")
func openingAGoodClosesTheOtherAndTradesNothing() throws {
    let (session, _) = try beerWishSession()
    session.openMarket()
    let waiting = session.world.pendingCommands
    session.toggleMarketGood(.wood)
    #expect(session.marketVisit?.openGood == .wood)
    session.toggleMarketGood(.wood)
    #expect(session.marketVisit?.openGood == nil)
    #expect(session.world.pendingCommands == waiting)
}

@MainActor
@Test("scenario: A choice per good")
func theMarketRemembersAChoicePerGoodUntilItCloses() throws {
    let (session, _) = try marketSession()
    session.openMarket()
    session.toggleMarketGood(.wood)
    session.chooseMarketAmount(.five, for: .wood)
    session.toggleMarketGood(.planks)
    #expect(session.marketVisit?.amount(for: .planks) == .one)
    session.toggleMarketGood(.wood)
    #expect(session.marketVisit?.amount(for: .wood) == .five)
    session.closeMarket()
    #expect(session.marketVisit == nil)
    session.openMarket()
    #expect(session.marketVisit?.amount(for: .wood) == .one)
    #expect(session.marketVisit?.openGood == nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: A new season")
func aNewSeasonRefillsTheMarket() throws {
    let (session, _) = try beerWishSession { world, _ in world.market.record(3, of: .beer, .bought) }
    session.openMarket()
    #expect(try marketRow(.beer, in: session).block(.bought) == .soldOut)
    for _ in 0 ..< Int(CalendarState.ticksPerSeason) where try marketRow(.beer, in: session).block(.bought) != nil {
        session.step()
    }
    #expect(try marketRow(.beer, in: session).amount(.bought, .max) == 3)
    #expect(session.marketVisit?.openGood == .beer)
}

@MainActor
@Test("scenario: A trade shows")
func aTradeShowsAfterOneTick() throws {
    let (session, _) = try beerWishSession()
    session.openMarket()
    try session.trade(.bought, .beer, marketRow(.beer, in: session).amount(.bought, .max))
    session.step()
    let beer = try marketRow(.beer, in: session)
    #expect(beer.stock == 3)
    #expect(beer.block(.bought) == .soldOut)
    #expect(session.townMarket?.balance == 904)
}

@MainActor
@Test("A tap sends what the button named, though the market would allow more by then")
func aTapSendsNoMoreThanTheButtonNamed() throws {
    let (session, center) = try beerWishSession { world, _ in world.market.record(2, of: .beer, .bought) }
    session.openMarket()
    let named = try marketRow(.beer, in: session).amount(.bought, .max)
    #expect(named == 1)
    // A new season refills the market between drawing the button and the tap.
    for _ in 0 ..< Int(CalendarState.ticksPerSeason) where try marketRow(.beer, in: session).amount(.bought, .max) != 3 {
        session.step()
    }
    let waiting = session.world.pendingCommands
    session.trade(.bought, .beer, named)
    #expect(session.world.pendingCommands == waiting + [.marketBuy(center, .beer, 1)])
}
