import SwiftUI

/// What the town center's card does for its market: the button on it, and on iPad and Mac the panel
/// that takes its place.
extension InspectorCalloutView {
    /// The selection is the player's town center.
    private var hasMarket: Bool {
        session.world.occupiedTiles[tile].map { session.world.hasMarket(at: $0) } ?? false
    }

    /// The town center's card has the Market button in place of Details; on Apple TV its Details
    /// still list the market. Spec: `platform-shells` / Market button on the town center's card.
    var hasMarketButton: Bool {
        layout.idiom != .tv && hasMarket
    }

    /// The open market stands in the card's place, except on Apple TV, where the card still lists it,
    /// and on iPhone, where it is a sheet over the card.
    var showsMarketPanel: Bool {
        session.marketVisit != nil && !session.showsPhonePanels && layout.idiom != .tv
    }

    /// The panel, opening where the card was `placed`. A banner from the top lies over it; one along
    /// the bottom shortens it.
    func marketPanel(
        in proxy: GeometryProxy, insets: EdgeInsets, banner: SessionBannerFrame?,
        placed: (origin: CGPoint, side: InspectorCalloutLayout.Side)
    ) -> some View {
        let width = InspectorCalloutLayout.portWidth(for: layout.idiom)
        let below = banner?.isAlongBottom == true ? banner?.frame : nil
        let (open, bounds) = freeAreas(in: proxy, insets: insets, width: width, banner: below)
        return MarketPanelView(
            session: session,
            opening: InspectorCalloutLayout.marketPanelOrigin(
                card: CGRect(origin: placed.origin, size: size), side: placed.side, width: width, area: open
            ),
            canvas: proxy.size, bottom: bounds.maxY, width: min(width, open.width)
        )
    }
}
