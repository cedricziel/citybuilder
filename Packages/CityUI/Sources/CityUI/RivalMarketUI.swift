import CityCore
import Foundation
import SwiftUI

/// One good a rival sells or wants.
public struct RivalMarketRow: Equatable, Sendable {
    public let good: Good
    /// "12 available" or "wants 20".
    public let amount: String
    /// "$5".
    public let price: String
}

/// The Market section of a rival port's inspector. Spec:
/// `platform-shells` / Rival market in the inspector.
public struct RivalMarketSection: Equatable, Sendable {
    public let sells: [RivalMarketRow]
    public let buys: [RivalMarketRow]

    init(_ rival: RivalSummary) {
        sells = rival.sellOffers.map { offer in
            RivalMarketRow(good: offer.good, amount: GameText.string("rivalMarket.available", offer.quantity), price: "$\(offer.price)")
        }
        buys = rival.buyOffers.map { offer in
            RivalMarketRow(good: offer.good, amount: GameText.string("rivalMarket.wants", offer.quantity), price: "$\(offer.price)")
        }
    }

    public var sellsNothing: String {
        GameText.string("rivalMarket.nothingForSale")
    }

    public var buysNothing: String {
        GameText.string("rivalMarket.buyingNothing")
    }
}

/// The rival's offers as rows without buttons.
struct RivalMarketView: View {
    let market: RivalMarketSection

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(l10n: "market.title").font(.caption.bold())
            Text(l10n: "market.sells").font(.caption2.bold())
            list(market.sells, empty: market.sellsNothing)
            Text(l10n: "market.buys").font(.caption2.bold())
            list(market.buys, empty: market.buysNothing)
        }
    }

    @ViewBuilder
    private func list(_ rows: [RivalMarketRow], empty: String) -> some View {
        if rows.isEmpty {
            Text(empty).font(.caption)
        }
        ForEach(rows, id: \.good) { row in
            HStack(spacing: 6) {
                GoodIcon(good: row.good)
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.good.displayName).fontWeight(.semibold)
                    Text(row.amount).font(.caption2)
                }
                Spacer(minLength: 4)
                Text(row.price).monospacedDigit()
            }
            .font(.caption)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }
}

/// A manifest verb as the editor shows it.
public enum ManifestVerb: Hashable, Sendable {
    case load
    case unload
}

/// One good in the manifest editor; `price` and `offer` are set at a
/// rival port only.
public struct ManifestGoodRow: Hashable, Sendable {
    public let good: Good
    /// "$5", nil without an offer.
    public let price: String?
    /// "12", or "no offer".
    public let offer: String?
}

/// Labels and good rows for one port's manifest. At a rival port a load
/// buys and an unload sells, so the editor shows Buy and Sell with the
/// current price and offer. Spec: `platform-shells` / Buy and Sell in
/// the manifest editor.
public struct ManifestEditorModel: Sendable {
    /// The rival owning the port, nil for the player's.
    public let rival: RivalSummary?

    public init(snapshot: WorldSnapshot, port: EntityID) {
        rival = snapshot.buildings[port]?.owner.rivalID.flatMap(snapshot.rival)
    }

    public func label(for verb: ManifestVerb) -> String {
        switch (verb, rival != nil) {
        case (.load, false): GameText.string("manifest.load")
        case (.unload, false): GameText.string("manifest.unload")
        case (.load, true): GameText.string("manifest.buy")
        case (.unload, true): GameText.string("manifest.sell")
        }
    }

    /// Every good in catalog order; goods without an offer stay listed,
    /// since the offer may appear later.
    public func rows(for verb: ManifestVerb) -> [ManifestGoodRow] {
        guard let rival else { return Good.allCases.map { ManifestGoodRow(good: $0, price: nil, offer: nil) } }
        return Good.allCases.map { good in
            let quantity = verb == .load
                ? RivalMarket.sellQuantity(of: good, stock: rival.stock)
                : RivalMarket.buyQuantity(of: good, stock: rival.stock)
            guard quantity > 0 else { return ManifestGoodRow(good: good, price: nil, offer: GameText.string("manifest.noOffer")) }
            return ManifestGoodRow(good: good, price: Self.price(of: good, verb), offer: "\(quantity)")
        }
    }

    /// A rival's price for the player's verb: a load buys, an unload sells.
    static func price(of good: Good, _ verb: ManifestVerb) -> String {
        "$\(good.rivalPrice(verb == .load ? .bought : .sold))"
    }
}
