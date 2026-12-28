import CityCore
import SwiftUI

/// A town center's market: the header stays, the rows scroll. Spec: `platform-shells` / The market
/// sheet on iPhone, The market panel on iPad and Mac, The market on Apple TV (open-market-sheet,
/// design D5).
struct MarketView: View {
    let session: GameSession
    /// The panel is no taller than its rows; the sheet fills the screen.
    var hugsContent = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.marketMetrics) private var metrics
    @FocusState private var focus: MarketTarget?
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
                    .padding(.horizontal, metrics.listInset)
                    .padding(.bottom, metrics.listInset)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { rowsHeight = $0 }
                }
                .frame(maxHeight: hugsContent ? rowsHeight : nil)
            }
            .foregroundStyle(Parchment.ink)
            .tvFocusOnAppear($focus, visit.firstFocus)
        }
    }

    /// Title, money and Done; the money takes its own line where the three don't fit.
    private func header(_ balance: Int64) -> some View {
        let title = Text(l10n: "market.title").font(metrics.title)
            .accessibilityAddTraits(.isHeader)
            .accessibilitySortPriority(3)
        let money = Text(HUDViewModel.formatMoney(balance))
            .font(metrics.money)
            .monospacedDigit()
            .accessibilitySortPriority(2)
        let done = Button(action: session.closeMarket) {
            Text(l10n: "common.done")
                .font(metrics.done)
                .foregroundStyle(PortButtonStyle.green)
                .padding(.horizontal, 10)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .marketButtonStyle(radius: 10)
        .focused($focus, equals: .done)
        // A hardware keyboard's Esc on iPad.
        .panelCancelHotkey()
        // VoiceOver reads title, money, Done, though Done's target reaches higher than the title.
        .accessibilitySortPriority(1)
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
        .padding(.leading, metrics.headerLeading)
        .padding(.trailing, metrics.headerTrailing)
        .frame(minHeight: metrics.headerHeight)
        .accessibilityElement(children: .contain)
    }

    /// It keeps its place once the wish is met, so no row moves.
    private var heading: some View {
        Text(ShipsWords.wishTitle(session.world.culture))
            .font(metrics.wish)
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
            Text(l10n: "market.column.buy").frame(width: metrics.priceWidth, alignment: .trailing)
            Text(l10n: "market.column.sell").frame(width: metrics.priceWidth, alignment: .trailing)
            Color.clear.frame(width: metrics.chevronColumn, height: 1)
        }
        .font(metrics.columnHead)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(Parchment.soft)
        .padding(.horizontal, metrics.rowInset)
        .frame(minHeight: metrics.columnHeadHeight)
        // Each row says which price is which.
        .accessibilityHidden(true)
    }

    private func rows(_ rows: [TownMarketSection.Row], in market: TownMarketSection, followsRows: Bool) -> some View {
        let delivery = market.delivery
        return ForEach(Array(rows.enumerated()), id: \.element.good) { index, row in
            MarketRowView(
                session: session, row: row, delivery: delivery?.good == row.good ? delivery : nil,
                thirst: market.thirst?.good == row.good ? market.thirst?.line : nil,
                isSeparated: followsRows || index > 0, focus: $focus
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
                        .font(metrics.otherGoods)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: isShown ? "chevron.up" : "chevron.down")
                        .font(metrics.chevron)
                        .frame(width: metrics.chevronSide)
                }
                .padding(.horizontal, metrics.rowInset)
                .padding(.vertical, metrics.rowPadding)
                .frame(minHeight: metrics.rowHeight)
                .contentShape(Rectangle())
                .overlay(alignment: .top) { MarketRowView.separator }
            }
            .marketButtonStyle(radius: 12)
            .focused($focus, equals: .otherGoods)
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

    /// What UI tests find it by.
    var identifier: String {
        switch self {
        case .open: "market.button"
        case .done: "market.done"
        case let .row(good): "market.row.\(good.rawValue)"
        case let .amount(amount): "market.amount.\(amount.rawValue)"
        case .buy: "market.buy"
        case .sell: "market.sell"
        case .delivery: "market.delivery"
        case .otherGoods: "market.otherGoods"
        }
    }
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
            .accessibilityIdentifier(target.identifier)
    }
}
