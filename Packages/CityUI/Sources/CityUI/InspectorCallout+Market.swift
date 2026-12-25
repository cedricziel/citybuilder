import SwiftUI

/// What the town center's card does for its market: the button on it, and the panel that takes its
/// place.
extension InspectorCalloutView {
    /// The selection is the player's town center, whose card has the Market button.
    var hasMarketButton: Bool {
        session.world.occupiedTiles[tile].map { session.world.hasMarket(at: $0) } ?? false
    }

    /// The open market is a panel, except on iPhone, where it is a sheet over the card.
    var showsMarketPanel: Bool {
        session.marketVisit != nil && !session.showsPhonePanels
    }

    /// The panel, opening where the card was `placed`; on Apple TV at the right edge, over a dimmed
    /// map. A banner from the top lies over it; one along the bottom shortens it.
    @ViewBuilder
    func marketPanel(
        in proxy: GeometryProxy, insets: EdgeInsets, banner: SessionBannerFrame?,
        placed: (origin: CGPoint, side: InspectorCalloutLayout.Side)
    ) -> some View {
        let isTV = layout.idiom == .tv
        let width = InspectorCalloutLayout.marketPanelWidth(for: layout.idiom)
        let below = banner?.isAlongBottom == true ? banner?.frame : nil
        let (open, bounds) = freeAreas(in: proxy, insets: insets, width: width, banner: below)
        if isTV {
            Color.black.opacity(0.18)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        MarketPanelView(
            session: session,
            opening: InspectorCalloutLayout.marketPanelOrigin(
                card: CGRect(origin: placed.origin, size: size), side: placed.side, width: width, area: open,
                idiom: layout.idiom, tall: typeSize.isAccessibilitySize
            ),
            canvas: proxy.size, bottom: bounds.maxY, width: min(width, open.width)
        )
        .environment(\.marketMetrics, isTV ? .tv : .regular)
    }
}
