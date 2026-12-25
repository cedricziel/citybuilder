import CityCore
import SwiftUI

/// One good at the market: its stock and prices, and while open the amounts, Buy, Sell, what is
/// left and the regular delivery. Spec: `platform-shells` / Opening a good does not trade, A trade
/// button says what it does, A grey trade button says why.
struct MarketRowView: View {
    static var separator: some View {
        Rectangle().fill(Parchment.edge.opacity(0.28)).frame(height: 1)
    }

    let session: GameSession
    let row: TownMarketSection.Row
    /// The regular delivery, where it brings this good.
    let delivery: TownMarketSection.Delivery?
    /// What the merchants drink, where this good is the luxury.
    let thirst: String?
    let isSeparated: Bool
    let focus: FocusState<MarketTarget?>.Binding
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.marketMetrics) private var metrics

    private var isOpen: Bool {
        session.marketVisit?.openGood == row.good
    }

    private var choice: MarketAmount {
        session.marketVisit?.amount(for: row.good) ?? .one
    }

    var body: some View {
        if isOpen {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            VStack(spacing: 0) {
                summary
                strip
                if let delivery {
                    Self.separator
                    RegularDeliveryRow(delivery: delivery, isStacked: typeSize.isAccessibilitySize) {
                        session.setRegularDelivery(!delivery.isOn)
                    }
                    .marketTarget(.delivery)
                }
            }
            .background(Parchment.raised, in: shape)
            .overlay(shape.strokeBorder(Parchment.edge.opacity(0.55)))
            .padding(.bottom, 8)
        } else {
            summary
                .overlay(alignment: .top) { if isSeparated { Self.separator } }
        }
    }

    private var summary: some View {
        Button {
            session.toggleMarketGood(row.good)
        } label: {
            HStack(spacing: 0) {
                GoodIcon(good: row.good, size: metrics.icon)
                    .padding(.trailing, metrics.iconGap)
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.good.displayName).font(metrics.name)
                    Group {
                        Text(stockText)
                        // At the largest sizes the prices have no column of their own.
                        if typeSize.isAccessibilitySize {
                            if row.isBuyable { Text(priceText(.bought)) }
                            if row.isSellable { Text(priceText(.sold)) }
                        }
                    }
                    .font(metrics.detail)
                    .foregroundStyle(Parchment.soft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize {
                    price(.bought)
                    price(.sold)
                }
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(metrics.chevron)
                    .frame(width: metrics.chevronSide)
                    .padding(.leading, metrics.chevronGap)
            }
            .padding(.horizontal, metrics.rowInset)
            .padding(.vertical, metrics.rowPadding)
            .frame(minHeight: metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .marketButtonStyle(radius: 12)
        .focused(focus, equals: .row(row.good))
        .accessibilityLabel(spokenRow)
        .accessibilityValue(GameText.string(isOpen ? "a11y.expanded" : "a11y.collapsed"))
        .marketTarget(.row(row.good))
    }

    private var stockText: String {
        row.stock > 0 ? GameText.string("market.stock", row.stock) : GameText.string("market.stock.none")
    }

    private func trades(_ direction: TradeDirection) -> Bool {
        direction == .bought ? row.isBuyable : row.isSellable
    }

    private func priceText(_ direction: TradeDirection) -> String {
        GameText.string(direction == .bought ? "market.buyAt" : "market.sellAt", row.price(direction))
    }

    private func price(_ direction: TradeDirection) -> some View {
        Text(trades(direction) ? HUDViewModel.formatMoney(row.price(direction)) : "–")
            .font(metrics.price.weight(trades(direction) ? .semibold : .regular))
            .monospacedDigit()
            .foregroundStyle(trades(direction) ? Parchment.ink : Parchment.soft)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: metrics.priceWidth, alignment: .trailing)
    }

    /// "Beer, You have none, Buy $32, Sell $8"; a side the market never trades says so.
    private var spokenRow: String {
        let buy = row.isBuyable ? priceText(.bought) : TownMarketSection.Block.notSold.text
        let sell = row.isSellable ? priceText(.sold) : TownMarketSection.Block.notWanted.text
        return [row.good.displayName, stockText, buy, sell].joined(separator: ", ")
    }

    private var strip: some View {
        VStack(alignment: .leading, spacing: 8) {
            amounts
            let buttons = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            buttons {
                tradeButton(.bought)
                tradeButton(.sold)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let thirst {
                Text(thirst)
                    .font(metrics.left.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(row.leftText)
                .font(metrics.left)
                .foregroundStyle(Parchment.soft)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, metrics.rowInset)
        .padding(.top, 2)
        .padding(.bottom, 10)
    }

    private var amounts: some View {
        HStack(spacing: 2) {
            ForEach(MarketAmount.allCases, id: \.self) { amount in
                let isChosen = amount == choice
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                Button {
                    session.chooseMarketAmount(amount, for: row.good)
                } label: {
                    Text(amount == .max ? GameText.string("market.amount.max") : String(amount.most))
                        .font(metrics.amount)
                        // At the largest text "Max." takes its width from the others rather than break.
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .foregroundStyle(isChosen ? Parchment.raised : Parchment.ink)
                        .frame(maxWidth: .infinity, minHeight: metrics.amountHeight, maxHeight: .infinity)
                        .background(isChosen ? Parchment.ink : .clear, in: shape)
                        .contentShape(shape)
                }
                .marketButtonStyle(radius: 8)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
                .marketTarget(.amount(amount))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(2)
        .background(Parchment.edge.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(GameText.string("market.amount"))
    }

    private func tradeButton(_ direction: TradeDirection) -> some View {
        let block = row.block(direction)
        let amount = row.amount(direction, choice)
        let money = HUDViewModel.formatMoney(Int64(amount) * row.price(direction))
        return Button {
            session.trade(direction, row.good, amount)
        } label: {
            VStack(spacing: 0) {
                if let block {
                    Text(block.text).font(metrics.trade)
                } else {
                    Text(GameText.string(direction == .bought ? "market.buyQuantity" : "market.sellQuantity", amount))
                        .font(metrics.trade)
                    Text(direction == .bought ? money : "+" + money)
                        .font(metrics.tradeDetail)
                        .monospacedDigit()
                }
            }
            .multilineTextAlignment(.center)
        }
        .buttonStyle(MarketTradeStyle(direction: direction))
        .disabled(block != nil)
        .focused(focus, equals: direction == .bought ? .buy : .sell)
        .marketTarget(direction == .bought ? .buy : .sell)
    }
}

extension TownMarketSection.Row {
    /// What this season still allows, under an open good.
    var leftText: String {
        switch (isBuyable, isSellable) {
        case (true, true): GameText.string("market.left.both", buyLeft, sellLeft)
        case (true, false): GameText.string("market.left.buy", buyLeft)
        default: GameText.string("market.left.sell", sellLeft)
        }
    }
}

extension TownMarketSection.Block {
    /// What a grey button reads.
    var text: String {
        GameText.string("market.block.\(rawValue)")
    }
}

/// Buy in green, Sell outlined, either grey with its reason when it can't trade.
private struct MarketTradeStyle: ButtonStyle {
    let direction: TradeDirection

    func makeBody(configuration: Configuration) -> some View {
        MarketTradeBody(configuration: configuration, isBuy: direction == .bought)
    }
}

private struct MarketTradeBody: View {
    let configuration: ButtonStyle.Configuration
    let isBuy: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @Environment(\.marketMetrics) private var metrics

    private var ink: Color {
        guard isEnabled else { return Parchment.soft }
        return isBuy && !isFocused ? .white : Parchment.ink
    }

    private var paper: Color {
        guard isEnabled else { return Parchment.sunk }
        if isFocused { return .white }
        return isBuy ? PortButtonStyle.green : Parchment.paper
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.tradeRadius, style: .continuous)
        configuration.label
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: metrics.tradeHeight, maxHeight: .infinity)
            .foregroundStyle(ink)
            .background(paper, in: shape)
            .overlay(shape.strokeBorder(Parchment.edge.opacity(isEnabled && !isBuy ? 0.7 : 0)))
            .contentShape(shape)
            .modifier(MarketFocusLook(radius: metrics.tradeRadius))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
