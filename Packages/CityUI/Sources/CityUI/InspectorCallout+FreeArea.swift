import SwiftUI

/// Where a callout and the market's panel may stand: clear of what the HUD shows.
extension InspectorCalloutView {
    /// The event chip under the top bar, as the HUD layer shows it.
    private var leadingChipsHeight: CGFloat {
        session.hud.eventChip == nil ? 0 : EventChipLayout.height(layout: layout)
    }

    /// The message banner in the callout's own coordinates.
    func localBanner(in proxy: GeometryProxy) -> SessionBannerFrame? {
        session.hud.messageBanner.map {
            SessionBannerFrame(frame: local($0.frame, in: proxy), isAlongBottom: $0.isAlongBottom)
        }
    }

    /// The free area for a card or panel `width` wide, without the message `banner` and clear of it.
    /// `building` is what a card stands by, and nil for a panel.
    func freeAreas(
        in proxy: GeometryProxy, insets: EdgeInsets, width: CGFloat, banner: CGRect?, building: CGRect? = nil
    ) -> (open: CGRect, bounds: CGRect) {
        let open = freeArea(in: proxy, insets: insets, width: width, banner: nil, building: building)
        return (open, banner == nil ? open : freeArea(in: proxy, insets: insets, width: width, banner: banner, building: building))
    }

    /// The free area for a card or panel `width` wide, clear of the HUD's panels and of the message
    /// `banner`.
    private func freeArea(
        in proxy: GeometryProxy, insets: EdgeInsets, width: CGFloat, banner: CGRect?, building: CGRect?
    ) -> CGRect {
        let showsFirstSteps = session.guideCard != nil && !session.guideMakesWay(for: layout)
        let area = InspectorCalloutLayout.freeArea(
            size: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
            showsFirstSteps: showsFirstSteps,
            showsOrdersBoard: session.isOrdersPresented && OrderBoardLayout.presentation(
                in: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
                showsFirstSteps: showsFirstSteps
            ) == .column,
            leadingChipsHeight: leadingChipsHeight,
            panels: session.hud.panelFrames.map { local($0, in: proxy) } + [banner].compactMap(\.self),
            calloutWidth: width,
            guideCard: session.hud.guideCardFrame.map { local($0, in: proxy) },
            building: building,
            calloutHeight: size.height > 0 ? size.height : nil
        )
        // The area ends a margin above the screen's edge, which the footer's targets may use.
        return area.divided(atDistance: max(0, overhang - layout.margin), from: .maxYEdge).remainder
    }

    /// A measured frame in the callout's own coordinates.
    private func local(_ frame: CGRect, in proxy: GeometryProxy) -> CGRect {
        let origin = proxy.frame(in: .global).origin
        return frame.offsetBy(dx: -origin.x, dy: -origin.y)
    }
}
