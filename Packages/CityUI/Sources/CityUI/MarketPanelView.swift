import SwiftUI

/// The market on iPad, Mac and Apple TV: a panel in the town center's card's place, its top edge
/// held where it opened. Spec: `platform-shells` / The market panel on iPad and Mac, The market on
/// Apple TV (open-market-sheet, design D9).
struct MarketPanelView: View {
    let session: GameSession
    /// Where it would open now; it keeps to where it did until the window changes.
    let opening: CGPoint
    let canvas: CGSize
    /// The free area's bottom edge, which the panel ends above.
    let bottom: CGFloat
    let width: CGFloat
    @State private var held: Held?

    private struct Held {
        let canvas: CGSize
        let origin: CGPoint
    }

    var body: some View {
        let origin = held.flatMap { $0.canvas == canvas ? $0.origin : nil } ?? opening
        MarketView(session: session, hugsContent: true)
            .frame(width: width)
            .parchmentPanel()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("market.panel")
            .anchorPreference(key: CalloutCardFrame.self, value: .bounds) { $0 }
            .frame(maxHeight: max(InspectorCalloutLayout.minHeight, bottom - origin.y), alignment: .top)
            .offset(x: origin.x, y: origin.y)
            .onChange(of: canvas, initial: true) { held = Held(canvas: canvas, origin: opening) }
    }
}
