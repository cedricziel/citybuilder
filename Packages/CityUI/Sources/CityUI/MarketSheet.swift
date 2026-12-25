import CityCore
import SwiftUI

/// The market on iPhone: a parchment sheet over the full width. Spec: `platform-shells` / The
/// market sheet on iPhone.
struct MarketSheet: View {
    let session: GameSession

    var body: some View {
        MarketView(session: session)
            .frame(maxHeight: .infinity, alignment: .top)
            .tint(Parchment.edge)
            .environment(\.colorScheme, .light)
            .presentationBackground(Parchment.paper)
    }
}

extension View {
    func marketSheet(session: GameSession) -> some View {
        sheet(isPresented: Binding(get: { session.marketVisit != nil }, set: { if !$0 { session.closeMarket() } })) {
            MarketSheet(session: session)
        }
    }
}

/// The way into the market on the town center's card, naming what the citizens ask for. Spec:
/// `platform-shells` / Market button on the town center's card.
struct MarketButton: View {
    let session: GameSession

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
        .buttonStyle(PortButtonStyle(isPrimary: true))
        .disabled(session.isGameOver)
        .accessibilityIdentifier("market.button")
        .marketTarget(.open)
    }
}
