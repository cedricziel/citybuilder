import CityCore
import SwiftUI

/// The market on iPhone: a parchment sheet over the full width, with an urgent banner at its
/// bottom. Spec: `platform-shells` / The market sheet on iPhone, Messages while the market sheet is
/// open.
struct MarketSheet: View {
    let session: GameSession

    var body: some View {
        VStack(spacing: 0) {
            MarketView(session: session)
                .frame(maxHeight: .infinity, alignment: .top)
            // The list gets shorter for it; nothing above moves.
            SessionBannerView(banner: session.marketBanner)
                .padding(.vertical, session.marketBanner == nil ? 0 : 8)
        }
        .panelAnimation(presenceOf: session.marketBanner)
        .tint(Parchment.edge)
        .environment(\.colorScheme, .light)
        .presentationBackground(Parchment.paper)
    }
}

extension View {
    func marketSheet(session: GameSession) -> some View {
        // A window widened past the sheet takes it down, which is not a close: the panel takes over.
        sheet(isPresented: Binding(
            get: { session.showsMarketSheet },
            set: { if !$0, session.showsPhonePanels { session.closeMarket() } }
        )) {
            MarketSheet(session: session)
        }
    }
}

/// The way into the market on the town center's card, naming what the citizens ask for. Spec:
/// `platform-shells` / Market button on the town center's card.
struct MarketButton: View {
    let session: GameSession
    /// On Apple TV the card's first focus, so Back from the market comes back to it.
    @FocusState private var isFocused: Bool

    private var wish: Good? {
        session.isGameOver ? nil : session.world.luxuryWish?.chain.good
    }

    /// The line under "Market": what the citizens ask for, or why the button is off.
    var subtitle: String? {
        if session.isGameOver { return TownMarketSection.Block.gameOver.text }
        return wish == nil ? nil : ShipsWords.wishTitle(session.world.culture)
    }

    var body: some View {
        Button(action: session.openMarket) {
            HStack(spacing: 10) {
                if let wish {
                    GoodIcon(good: wish, size: 28)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(l10n: "market.title")
                    if let subtitle {
                        Text(subtitle).font(.caption)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 40)
        }
        .buttonStyle(PortButtonStyle(isPrimary: true, saysWhyOff: true))
        .disabled(session.isGameOver)
        .focused($isFocused)
        .tvFocusOnAppear($isFocused, true)
        .marketTarget(.open)
    }
}
