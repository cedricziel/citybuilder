import CityCore

/// A player town center's market. Spec: `platform-shells` / Town center market panel (design D6).
public struct TownMarketSection: Equatable, Sendable {
    /// Why one side of a row trades nothing, each side's in the order it is checked.
    public enum Block: String, Sendable {
        case gameOver, notSold, soldOut, storesFull, noMoney, notWanted, noStock, noMoreWanted
    }

    /// One good: its prices, what is left and what one trade can move.
    public struct Row: Equatable, Sendable {
        public let good: Good
        public let buyPrice, sellPrice: Int64
        public let buyLeft, sellLeft: Int
        /// The units on the island.
        public let stock: Int
        /// The market sells this good at all, so the row offers Buy.
        public let isBuyable, isSellable: Bool
        public let buyBlock, sellBlock: Block?
        /// The most one trade moves now: the season's limit, and the money and the room or the stock.
        private let buyMost, sellMost: Int

        public var canBuy: Bool {
            buyBlock == nil
        }

        public var canSell: Bool {
            sellBlock == nil
        }

        public func block(_ direction: TradeDirection) -> Block? {
            direction == .bought ? buyBlock : sellBlock
        }

        public func price(_ direction: TradeDirection) -> Int64 {
            direction == .bought ? buyPrice : sellPrice
        }

        /// What a Buy or Sell of `choice` moves; 0 when it is blocked.
        public func amount(_ direction: TradeDirection, _ choice: MarketAmount) -> Int {
            min(choice.most, direction == .bought ? buyMost : sellMost)
        }

        init(_ quote: MarketQuote, reach: MarketReach, balance: Int64, isGameOver: Bool) {
            let room = reach.room[quote.good, default: 0]
            let affordable = Int(max(0, balance) / max(1, quote.buyPrice))
            good = quote.good
            (buyPrice, sellPrice) = (quote.buyPrice, quote.sellPrice)
            (buyLeft, sellLeft) = (quote.buyLeft, quote.sellLeft)
            stock = reach.stock[quote.good, default: 0]
            (isBuyable, isSellable) = (quote.buyLimit > 0, quote.sellLimit > 0)
            buyBlock = if isGameOver {
                .gameOver
            } else if quote.buyLimit <= 0 {
                .notSold
            } else if quote.buyLeft <= 0 {
                .soldOut
            } else if room <= 0 {
                .storesFull
            } else if affordable <= 0 {
                .noMoney
            } else {
                nil
            }
            sellBlock = if isGameOver {
                .gameOver
            } else if quote.sellLimit <= 0 {
                .notWanted
            } else if stock <= 0 {
                .noStock
            } else if quote.sellLeft <= 0 {
                .noMoreWanted
            } else {
                nil
            }
            buyMost = buyBlock == nil ? min(quote.buyLeft, room, affordable) : 0
            sellMost = sellBlock == nil ? min(quote.sellLeft, stock) : 0
        }
    }

    /// Only the home town center of an island game has it; under the luxury's row.
    public var delivery: Delivery?
    /// What the merchants drink, under the luxury's row.
    var thirst: Thirst?

    /// The line that compares what the market sells with what the town drinks.
    struct Thirst: Equatable, Sendable {
        let good: Good
        let line: String
    }

    /// The goods the market sells, the goods the island holds or
    /// produces, and any good traded this season, in catalog order.
    public let rows: [Row]
    /// Goods the market only buys and the island can do nothing with,
    /// such as another culture's luxuries; collapsed under "Other goods".
    public let otherRows: [Row]
    /// The player's money.
    public let balance: Int64

    var allRows: [Row] {
        rows + otherRows
    }

    func row(_ good: Good) -> Row? {
        allRows.first { $0.good == good }
    }

    static func otherGoodsTitle(isShown: Bool, count: Int) -> String {
        isShown ? GameText.string("market.hideOtherGoods") : GameText.string("market.otherGoods", count)
    }

    init(quotes: [MarketQuote], reach: MarketReach, balance: Int64, isGameOver: Bool, produced: Set<Good> = []) {
        let all = quotes.map { Row($0, reach: reach, balance: balance, isGameOver: isGameOver) }
        let tradedThisSeason = Set(quotes.filter {
            $0.buyLeft < $0.buyLimit || $0.sellLeft < $0.sellLimit
        }.map(\.good))
        let isUsable = { (row: Row) in
            row.isBuyable || row.stock > 0 || produced.contains(row.good)
                || tradedThisSeason.contains(row.good)
        }
        rows = all.filter(isUsable)
        otherRows = all.filter { !isUsable($0) }
        self.balance = balance
    }
}

public extension GameSession {
    /// The town center whose market is open, else the selected building.
    internal var marketCenter: EntityID? {
        marketVisit?.townCenter ?? selectedTile.flatMap { world.occupiedTiles[$0] }
    }

    /// The market of the open or selected town center; nil unless it is the
    /// player's and operational.
    var townMarket: TownMarketSection? {
        marketCenter.flatMap(market(at:))
    }

    internal func market(at id: EntityID) -> TownMarketSection? {
        guard let reach = world.marketReach(at: id), let anchor = world.buildings[id]?.anchor else {
            return nil
        }
        let tileToIsland = world.tileToIslandMap()
        let produced = tileToIsland[anchor].map { island in
            Set(Good.allCases.filter { world.producesGood(onIsland: island, good: $0, tileToIsland: tileToIsland) })
        } ?? []
        var section = TownMarketSection(
            quotes: world.marketQuotes, reach: reach, balance: world.economy.balance, isGameOver: isGameOver,
            produced: produced
        )
        let drinks = world.isIslandGame ? world.merchantsLuxuryPerSeason : 0
        if drinks > 0 {
            let luxury = world.culture.luxury
            let sells = world.marketQuote(luxury).buyLimit
            let line = ShortageWords.drinks(sells: sells, drinks: drinks, culture: world.culture)
            section.thirst = TownMarketSection.Thirst(good: luxury, line: line)
        }
        if let offer = world.regularDelivery, offer.townCenter == id {
            let pending = world.pendingCommands.compactMap { command in
                if case let .setRegularDelivery(on) = command { on } else { nil }
            }.last
            section.delivery = TownMarketSection.Delivery(offer, pending: pending, isGameOver: isGameOver)
        }
        return section
    }

    func setRegularDelivery(_ on: Bool) {
        guard !isGameOver else { return }
        enqueue(.setRegularDelivery(on))
    }

    /// Buy or sell `quantity` of `good` at the open or selected town center.
    func tradeAtMarket(_ direction: TradeDirection, _ good: Good, _ quantity: Int) {
        guard let id = marketCenter, world.hasMarket(at: id) else { return }
        enqueue(direction == .bought ? .marketBuy(id, good, quantity) : .marketSell(id, good, quantity))
    }
}
