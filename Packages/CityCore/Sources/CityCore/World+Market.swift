import Foundation

/// What a town center's market can move right now: room to buy into and
/// goods on its island to sell. Spec: `platform-shells` / Town center
/// market panel (design D6).
public struct MarketReach: Equatable, Sendable {
    /// Room for each good across the operational player goods buffers
    /// on the town center's island: what a purchase of it can fill.
    public let room: [Good: Int]
    /// Goods across the operational player goods buffers on its island.
    public let stock: [Good: Int]

    public init(room: [Good: Int], stock: [Good: Int]) {
        self.room = room
        self.stock = stock
    }
}

/// The town center market. Spec: `town-market` (design D1, D4, D5).
public extension World {
    /// Every good the market trades, in catalog order.
    var marketQuotes: [MarketQuote] {
        Good.allCases.map(marketQuote).filter { $0.buyLimit > 0 || $0.sellLimit > 0 }
    }

    /// The prices and limits in force for the player: the good's own, with a
    /// blight's relief, or in an island game the import of the culture's luxury.
    func marketQuote(_ good: Good) -> MarketQuote {
        var buyLimit = good.marketTerms.buyLimit, buyPrice = good.marketPrice(.bought)
        if isIslandGame, good == culture.luxury {
            buyLimit = age.luxuryImport.limit
            buyPrice = max(1, good.basePrice * Int64(age.luxuryImport.pricePercent) / 100)
        }
        buyLimit += marketRelief(good, .bought)
        let sellLimit = good.marketTerms.sellLimit + marketRelief(good, .sold)
        return MarketQuote(
            good: good, buyPrice: buyPrice, sellPrice: good.marketPrice(.sold), buyLimit: buyLimit, sellLimit: sellLimit,
            buyLeft: market.left(good, .bought, of: buyLimit), sellLeft: market.left(good, .sold, of: sellLimit)
        )
    }

    /// Units of `good` the player can still trade in `direction` this season.
    func marketLeft(_ good: Good, _ direction: TradeDirection) -> Int {
        marketQuote(good).left(direction)
    }

    /// True when `id` is an operational player town center, so it trades.
    func hasMarket(at id: EntityID) -> Bool {
        marketTownCenter(id) != nil
    }

    /// The island's town center, where its market sells; nil while it has no market.
    func marketCenter(onIsland island: IslandID, tileToIsland: [TileCoordinate: IslandID]) -> Building? {
        townCenter(onIsland: island, tileToIsland: tileToIsland).flatMap { hasMarket(at: $0.id) ? $0 : nil }
    }

    /// The reach of the market at `townCenter`; nil unless it is an
    /// operational player town center.
    func marketReach(at townCenter: EntityID) -> MarketReach? {
        guard let center = marketTownCenter(townCenter) else { return nil }
        var stock: [Good: Int] = [:]
        var room: [Good: Int] = [:]
        for buffer in marketBuffers(of: center) {
            guard let pile = stockpiles[buffer.id] else { continue }
            for (good, amount) in pile.contents where amount > 0 {
                stock[good, default: 0] += amount
            }
            for good in Good.allCases {
                room[good, default: 0] += pile.room(for: good)
            }
        }
        return MarketReach(room: room, stock: stock)
    }
}

extension World {
    /// Buys into or sells from the island of `townCenter`, an operational
    /// player town center, as much of `quantity` as the limit, money,
    /// space or stock allow. Moves nothing and reports nothing otherwise.
    mutating func applyMarketTrade(
        _ direction: TradeDirection,
        _ good: Good,
        _ quantity: Int,
        at townCenter: EntityID,
        events: inout [WorldEvent]
    ) {
        guard quantity > 0, let center = marketTownCenter(townCenter) else { return }
        let quote = marketQuote(good)
        let price = quote.price(direction)
        let wanted = min(quantity, quote.left(direction))
        let units = switch direction {
        case .bought:
            depositAffordable(good, upTo: wanted, at: price, into: purchaseBuffers(of: center))
        case .sold:
            drain(good, upTo: wanted, from: Self.granariesLast(marketBuffers(of: center)))
        }
        guard units > 0 else { return }
        let total = Int64(units) * price
        economy.credit(direction == .bought ? -total : total)
        market.record(units, of: good, direction)
        events.append(.marketTraded(good: good, quantity: units, total: total, direction: direction))
    }

    /// `id` when it is an operational player town center.
    private func marketTownCenter(_ id: EntityID) -> Building? {
        guard let center = buildings[id], center.kind == .townCenter, center.owner == .player,
              center.state == .operational
        else { return nil }
        return center
    }

    /// The operational player goods buffers on `center`'s island, lowest
    /// entity ID first: what the market sells from.
    private func marketBuffers(of center: Building) -> [Building] {
        let tileToIsland = tileToIslandMap()
        guard let island = tileToIsland[center.anchor] else { return [] }
        return goodsBuffers(of: .player).filter {
            $0.state == .operational && buildingIsOnIsland($0, islandID: island, tileToIsland: tileToIsland)
        }
    }

    /// The market buffers in the order a purchase fills them: the town
    /// center, then stores on its road network before the rest, ports
    /// after warehouses, each by entity ID (`market-buys-use-island-stores` D2).
    private func purchaseBuffers(of center: Building) -> [Building] {
        let centerRoads = accessRoads(of: center)
        let others = marketBuffers(of: center).filter { $0.id != center.id }.map { buffer in
            let reached = joinedRoads(centerRoads, accessRoads(of: buffer)) != nil
            return (buffer, rank: (reached ? 0 : 1, buffer.kind == .port ? 1 : 0, buffer.id.raw))
        }
        return [center] + others.sorted { $0.rank < $1.rank }.map(\.0)
    }

    /// Puts as many of `amount` units into `buffers`, in order, as fit and
    /// the player's balance pays for at `price`.
    private mutating func depositAffordable(_ good: Good, upTo amount: Int, at price: Int64, into buffers: [Building]) -> Int {
        fill(good, upTo: min(amount, Self.unitsPaidFor(by: economy.balance, at: price)), into: buffers)
    }
}
