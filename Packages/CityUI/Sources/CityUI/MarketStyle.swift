import SwiftUI

/// The market's type and sizes. A TV is read from across the room, so its panel has its own, from
/// the board `tv-market` (open-market-sheet, design D9).
struct MarketMetrics {
    let title, money, done, wish, columnHead, name, detail, price, chevron: Font
    /// Settable, so that a test on the Mac, whose text does not scale, can stand in the largest size.
    var amount: Font
    let trade, tradeDetail, left, otherGoods, deliveryName, deliveryDetail: Font
    let deliveryInset, deliveryPadding, deliveryHeight, knobScale: CGFloat
    let priceWidth, chevronSide, chevronGap, icon, iconGap: CGFloat
    let rowHeight, rowInset, rowPadding, amountHeight, tradeHeight, tradeRadius: CGFloat
    let headerHeight, headerLeading, headerTrailing, listInset, columnHeadHeight: CGFloat

    var chevronColumn: CGFloat {
        chevronSide + chevronGap
    }

    static let regular = MarketMetrics(
        title: Parchment.title(.title3), money: .subheadline.weight(.semibold), done: .callout.weight(.semibold),
        wish: .subheadline.weight(.semibold), columnHead: .caption.weight(.semibold),
        name: .callout.weight(.semibold), detail: .footnote, price: .callout, chevron: .footnote.weight(.bold),
        amount: .callout.weight(.semibold), trade: .subheadline.weight(.semibold), tradeDetail: .footnote,
        left: .footnote, otherGoods: .callout.weight(.semibold),
        deliveryName: .footnote.weight(.semibold), deliveryDetail: .caption,
        deliveryInset: 10, deliveryPadding: 6, deliveryHeight: 52, knobScale: 1,
        priceWidth: 66, chevronSide: 16, chevronGap: 6, icon: 30, iconGap: 10,
        rowHeight: 54, rowInset: 8, rowPadding: 5, amountHeight: 44, tradeHeight: 52, tradeRadius: 10,
        headerHeight: 54, headerLeading: 16, headerTrailing: 6, listInset: 12, columnHeadHeight: 26
    )

    static let tv = MarketMetrics(
        title: .system(size: 44, weight: .bold, design: .serif), money: .system(size: 31, weight: .semibold),
        done: .system(size: 31, weight: .semibold), wish: .system(size: 29, weight: .semibold),
        columnHead: .system(size: 25, weight: .semibold), name: .system(size: 31, weight: .semibold),
        detail: .system(size: 25), price: .system(size: 31), chevron: .system(size: 22, weight: .bold),
        amount: .system(size: 31, weight: .semibold), trade: .system(size: 31, weight: .semibold),
        tradeDetail: .system(size: 25), left: .system(size: 25),
        otherGoods: .system(size: 31, weight: .semibold),
        deliveryName: .system(size: 31, weight: .semibold), deliveryDetail: .system(size: 27),
        deliveryInset: 20, deliveryPadding: 14, deliveryHeight: 96, knobScale: 1.7,
        priceWidth: 130, chevronSide: 28, chevronGap: 16, icon: 52, iconGap: 18,
        rowHeight: 84, rowInset: 20, rowPadding: 8, amountHeight: 66, tradeHeight: 92, tradeRadius: 16,
        headerHeight: 86, headerLeading: 28, headerTrailing: 24, listInset: 24, columnHeadHeight: 40
    )
}

extension EnvironmentValues {
    @Entry var marketMetrics = MarketMetrics.regular
}

/// What a market target shows under the remote's focus: white paper, a green ring and a lift.
struct MarketFocusLook: ViewModifier {
    let radius: CGFloat
    @Environment(\.isFocused) private var isFocused

    func body(content: Content) -> some View {
        #if os(tvOS)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(
                shape.fill(isFocused ? Color.white : .clear)
                    .shadow(color: .black.opacity(isFocused ? 0.35 : 0), radius: 14, y: 14)
            )
            .overlay(shape.strokeBorder(PortButtonStyle.green, lineWidth: isFocused ? 4 : 0))
            .scaleEffect(isFocused ? 1.05 : 1)
        #else
        content
        #endif
    }
}

#if os(tvOS)
private struct MarketPlainStyle: ButtonStyle {
    let radius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(MarketFocusLook(radius: radius))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
#endif

extension View {
    /// The plain style; on Apple TV with the market's focus look, which a plain button there lacks.
    func marketButtonStyle(radius: CGFloat) -> some View {
        #if os(tvOS)
        buttonStyle(MarketPlainStyle(radius: radius))
        #else
        buttonStyle(.plain)
        #endif
    }
}
