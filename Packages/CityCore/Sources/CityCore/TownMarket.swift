import Foundation

/// A good's seasonal limits at the town market, from its pack. Spec:
/// `town-market` / Market terms are content (design D3).
public struct MarketTerms: Equatable, Sendable {
    /// Units the market sells to the player per season; 0 means the
    /// good cannot be bought.
    public let buyLimit: Int
    /// Units the market buys from the player per season.
    public let sellLimit: Int

    public init(buyLimit: Int, sellLimit: Int) {
        self.buyLimit = buyLimit
        self.sellLimit = sellLimit
    }

    /// The good's limit for trades in `direction`, from the player's side.
    public func limit(_ direction: TradeDirection) -> Int {
        direction == .bought ? buyLimit : sellLimit
    }
}

/// What the town market of an island game sells of the player's luxury in an
/// age, from its pack. Spec: `town-market` / Luxury import.
public struct LuxuryImport: Equatable, Sendable {
    /// Units a season, in place of the good's own buy limit.
    public let limit: Int
    /// The price in percent of the good's base price.
    public let pricePercent: Int
    /// Units a season the regular delivery brings at most.
    public let delivery: Int
}

/// Units the player bought and sold at the market this season, across
/// all their town centers. Spec: `town-market` / Seasonal limits reset
/// and persist (design D4).
public struct MarketLedger: Codable, Hashable, Sendable {
    public internal(set) var bought: [Good: Int] = [:]
    public internal(set) var sold: [Good: Int] = [:]

    public init() {}

    /// Units of `good` traded in `direction` this season.
    public func traded(_ good: Good, _ direction: TradeDirection) -> Int {
        (direction == .bought ? bought : sold)[good, default: 0]
    }

    /// Units of `good` still to trade in `direction` this season, out of
    /// `limit` or else the good's own limit.
    public func left(_ good: Good, _ direction: TradeDirection, of limit: Int? = nil) -> Int {
        max(0, (limit ?? good.marketTerms.limit(direction)) - traded(good, direction))
    }

    mutating func record(_ units: Int, of good: Good, _ direction: TradeDirection) {
        switch direction {
        case .bought: bought[good, default: 0] += units
        case .sold: sold[good, default: 0] += units
        }
    }
}

extension KeyedDecodingContainer {
    /// Saves written before the market have no ledger; they start the
    /// season with fresh limits. `World`'s synthesized decoder picks this
    /// overload for its `market` field.
    func decode(_ type: MarketLedger.Type, forKey key: Key) throws -> MarketLedger {
        try decodeIfPresent(type, forKey: key) ?? MarketLedger()
    }
}

/// One good's line at the market: prices, the limits in force for the player
/// and what is left of them this season.
/// Spec: `town-market` / Market trades are reported (design D6).
public struct MarketQuote: Hashable, Sendable {
    public let good: Good
    /// What the player pays per unit.
    public let buyPrice: Int64
    /// What the player earns per unit.
    public let sellPrice: Int64
    /// Units a season the player may buy; 0 when the market sells none.
    public let buyLimit: Int
    public let sellLimit: Int
    public let buyLeft: Int
    public let sellLeft: Int

    public init(
        good: Good, buyPrice: Int64, sellPrice: Int64, buyLimit: Int, sellLimit: Int, buyLeft: Int, sellLeft: Int
    ) {
        self.good = good
        self.buyPrice = buyPrice
        self.sellPrice = sellPrice
        self.buyLimit = buyLimit
        self.sellLimit = sellLimit
        self.buyLeft = buyLeft
        self.sellLeft = sellLeft
    }

    func price(_ direction: TradeDirection) -> Int64 {
        direction == .bought ? buyPrice : sellPrice
    }

    func left(_ direction: TradeDirection) -> Int {
        direction == .bought ? buyLeft : sellLeft
    }
}
