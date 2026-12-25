/// How one regular delivery of the luxury went. Spec: `town-market` /
/// Regular delivery of the luxury.
public struct DeliveryReport: Codable, Hashable, Sendable {
    /// What kept a delivery below its amount.
    public enum Shortfall: String, Codable, Sendable {
        case storesHadEnough
        /// More would have taken the treasury below its floor.
        case treasury
        case marketHadNoMore
    }

    /// Units a full delivery brings in the age it came in.
    public let amount: Int
    public let bought: Int
    /// Nil when all of it came.
    public let shortfall: Shortfall?
}

/// The regular delivery as the market of the home town center offers it.
public struct RegularDelivery: Equatable, Sendable {
    /// A delivery never takes the treasury below this.
    public static let treasuryFloor: Int64 = 500

    /// The only town center that has it.
    public let townCenter: EntityID
    public let good: Good
    /// Units a season it brings at most in this age.
    public let amount: Int
    /// What one unit costs.
    public let price: Int64
    /// The last delivery; nil while it is switched off.
    public let last: DeliveryReport?

    public var isOn: Bool {
        last != nil
    }
}

public extension World {
    /// Nil outside island games, and while the home town has no operational
    /// town center.
    var regularDelivery: RegularDelivery? {
        guard let islandGame, let center = homeTownCenter, hasMarket(at: center) else { return nil }
        let quote = marketQuote(culture.luxury)
        return RegularDelivery(
            townCenter: center, good: quote.good, amount: age.luxuryImport.delivery, price: quote.buyPrice,
            last: islandGame.lastDelivery
        )
    }
}

extension World {
    /// Switching it on delivers at once, for the season under way.
    mutating func applyRegularDelivery(on: Bool, events: inout [WorldEvent]) {
        guard let islandGame, on != (islandGame.lastDelivery != nil) else { return }
        if on {
            deliverLuxury(events: &events)
        } else {
            self.islandGame?.lastDelivery = nil
        }
    }

    /// Runs on the first tick of a season, after the market's limits reset.
    mutating func runRegularDelivery(events: inout [WorldEvent]) {
        guard islandGame?.lastDelivery != nil else { return }
        deliverLuxury(events: &events)
    }

    private var homeTownCenter: EntityID? {
        let map = tileToIslandMap()
        return homeIslandID(in: map).flatMap { townCenter(onIsland: $0, tileToIsland: map)?.id }
    }

    /// Buys the luxury up to the age's amount, as far as the stores need it and
    /// the treasury's floor and the season's limit let it. Room is no limit: the
    /// town center alone holds more of a good than a delivery brings.
    private mutating func deliverLuxury(events: inout [WorldEvent]) {
        let amount = age.luxuryImport.delivery
        guard let center = homeTownCenter, let reach = marketReach(at: center) else { return }
        let quote = marketQuote(culture.luxury)
        let affordable = Self.unitsPaidFor(by: economy.balance - RegularDelivery.treasuryFloor, at: quote.buyPrice)
        let limits: [(units: Int, shortfall: DeliveryReport.Shortfall)] = [
            (amount - reach.stock[quote.good, default: 0], .storesHadEnough),
            (affordable, .treasury),
            (quote.buyLeft, .marketHadNoMore)
        ]
        var units = amount
        var shortfall: DeliveryReport.Shortfall?
        for limit in limits where limit.units < units {
            (units, shortfall) = (max(0, limit.units), limit.shortfall)
        }
        applyMarketTrade(.bought, quote.good, units, at: center, events: &events)
        islandGame?.lastDelivery = DeliveryReport(amount: amount, bought: units, shortfall: shortfall)
    }
}
