import CityCore
import SwiftUI

/// A town center's market: the header stays, the rows scroll. Spec: `platform-shells` / The market
/// sheet on iPhone, The market panel on iPad and Mac (open-market-sheet, design D5).
struct MarketView: View {
    let session: GameSession
    /// The panel is no taller than its rows; the sheet fills the screen.
    var hugsContent = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var rowsHeight: CGFloat?

    var body: some View {
        if let market = session.townMarket, let visit = session.marketVisit {
            VStack(spacing: 0) {
                header(market.balance)
                ScrollView {
                    VStack(spacing: 0) {
                        if visit.wished != nil { heading }
                        if !typeSize.isAccessibilitySize { columnHeads }
                        rows(visit.rows(in: market), in: market, followsRows: false)
                        otherGoods(visit, in: market)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { rowsHeight = $0 }
                }
                .frame(maxHeight: hugsContent ? rowsHeight : nil)
            }
            .foregroundStyle(Parchment.ink)
        }
    }

    /// Title, money and Done; the money takes its own line where the three don't fit.
    private func header(_ balance: Int64) -> some View {
        let title = Text(l10n: "market.title").font(Parchment.title(.title3))
            .accessibilityAddTraits(.isHeader)
            .accessibilitySortPriority(3)
        let money = Text(HUDViewModel.formatMoney(balance))
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .accessibilitySortPriority(2)
        let done = Button(action: session.closeMarket) {
            Text(l10n: "common.done")
                .font(.callout.weight(.semibold))
                .foregroundStyle(PortButtonStyle.green)
                .padding(.horizontal, 10)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A hardware keyboard's Esc on iPad; the Mac steps back before this sees it.
        .cancelActionHotkey()
        // VoiceOver reads title, money, Done, though Done's target reaches higher than the title.
        .accessibilitySortPriority(1)
        .accessibilityIdentifier("market.done")
        .marketTarget(.done)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                title.lineLimit(1)
                Spacer(minLength: 0)
                money.lineLimit(1)
                done
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    title
                    Spacer(minLength: 0)
                    done
                }
                money
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(minHeight: 54)
        .accessibilityElement(children: .contain)
    }

    /// It keeps its place once the wish is met, so no row moves.
    private var heading: some View {
        Text(ShipsWords.wishTitle(session.world.culture))
            .font(.subheadline.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.bottom, 6)
            .opacity(session.marketWish == nil ? 0 : 1)
            .accessibilityHidden(session.marketWish == nil)
            .accessibilityAddTraits(.isHeader)
    }

    private var columnHeads: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Text(l10n: "market.column.buy").frame(width: MarketRowView.priceWidth, alignment: .trailing)
            Text(l10n: "market.column.sell").frame(width: MarketRowView.priceWidth, alignment: .trailing)
            Color.clear.frame(width: MarketRowView.chevronWidth, height: 1)
        }
        .font(.caption.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(Parchment.soft)
        .padding(.horizontal, 8)
        .frame(minHeight: 26)
        // Each row says which price is which.
        .accessibilityHidden(true)
    }

    private func rows(_ rows: [TownMarketSection.Row], in market: TownMarketSection, followsRows: Bool) -> some View {
        let delivery = market.delivery
        return ForEach(Array(rows.enumerated()), id: \.element.good) { index, row in
            MarketRowView(
                session: session, row: row, delivery: delivery?.good == row.good ? delivery : nil,
                isSeparated: followsRows || index > 0
            )
        }
    }

    @ViewBuilder
    private func otherGoods(_ visit: MarketVisit, in market: TownMarketSection) -> some View {
        let others = visit.otherRows(in: market)
        let isShown = visit.showsOtherGoods
        if !others.isEmpty {
            Button {
                session.marketVisit?.showsOtherGoods.toggle()
            } label: {
                HStack(spacing: 6) {
                    Text(verbatim: TownMarketSection.otherGoodsTitle(isShown: isShown, count: others.count))
                        .font(.callout.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: isShown ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.bold))
                        .frame(width: 16)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(minHeight: 54)
                .contentShape(Rectangle())
                .overlay(alignment: .top) { MarketRowView.separator }
            }
            .buttonStyle(.plain)
            .marketTarget(.otherGoods)
            if isShown {
                rows(others, in: market, followsRows: true)
            }
        }
    }
}

/// The market's targets, for tests to measure.
enum MarketTarget: Hashable {
    case open, done, row(Good), amount(MarketAmount), buy, sell, delivery, otherGoods
}

struct MarketTargets: PreferenceKey {
    static var defaultValue: [MarketTarget: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [MarketTarget: Anchor<CGRect>], nextValue: () -> [MarketTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

extension View {
    func marketTarget(_ target: MarketTarget) -> some View {
        anchorPreference(key: MarketTargets.self, value: .bounds) { [target: $0] }
    }
}
