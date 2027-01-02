import CityCore
import SwiftUI

/// The measures of the order board on a phone in landscape. Spec: `platform-shells` / Order board
/// layout.
enum ShortOrderBoard {
    /// Around the column's content.
    static let padding: CGFloat = 12
    /// Between the header and the cards.
    static let spacing: CGFloat = 8
    /// Above and below a card's content.
    static let cardPadding: CGFloat = 6
    /// Between a card's lines.
    static let cardSpacing: CGFloat = 6
    static let buttonHeight: CGFloat = 44
}

/// The board's title, and how many offers wait where that fits beside it.
struct ShortOrderBoardTitle: View {
    let offerCount: String?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                title
                if let offerCount {
                    Text(offerCount).font(.caption).foregroundStyle(SecondLine()).lineLimit(1)
                }
            }
            title
        }
    }

    private var title: some View {
        Text(l10n: "orders.title").font(.title3.weight(.bold)).lineLimit(1)
    }
}

/// One order where the screen is short: no title and no room kept for what an accepted order
/// adds, so the first offer's buttons are in view. At accessibility sizes the amount leads and
/// the buttons follow it.
struct ShortOrderCardView: View {
    let card: OrdersBoardModel.Card
    let session: GameSession
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isClosed: Bool {
        card.closedNote != nil
    }

    private var textOpacity: Double {
        isClosed ? 0.8 : 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: ShortOrderBoard.cardSpacing) {
            if typeSize.isAccessibilitySize {
                amount
                actions
                reward
                header
                // An offer's comes last; hidden, not gone, so a closed card keeps its height.
                if !card.isAccepted { status.opacity(isClosed ? 0 : 1).accessibilityHidden(isClosed) }
            } else {
                header
                amount
                actions
            }
        }
        .orderCardFace(card, verticalPadding: ShortOrderBoard.cardPadding)
    }

    private var header: some View {
        OrderHeaderRow {
            OrderIssuerMark(card: card).opacity(isClosed ? 0.45 : 1)
            Text(card.issuerName).font(.caption).foregroundStyle(SecondLine())
            if card.byShip, !card.isAccepted {
                Image(systemName: "ferry.fill").font(.caption).foregroundStyle(SecondLine())
                    .accessibilityLabel(GameText.string("orders.byShip.a11y"))
            }
        } deadline: {
            Text(card.deadline).font(.caption).foregroundStyle(SecondLine())
        }
    }

    /// What is asked for. The reward stands beside it, or below the buttons in large text.
    private var amount: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 8) {
                if !typeSize.isAccessibilitySize {
                    GoodIconLoader.image(for: card.good)
                        .resizable()
                        .interpolation(GoodIconLoader.interpolation)
                        .frame(width: 22, height: 22)
                        .opacity(isClosed ? 0.45 : 1)
                }
                Text(verbatim: "\(card.quantity) \(GameText.inSentence(card.goodName))")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .opacity(textOpacity)
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize { sum }
            }
            // What missing costs shares the favour's line: a line of its own would push the buttons out of view.
            if !typeSize.isAccessibilitySize {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    OrderMissNote(card: card)
                    Spacer(minLength: 0)
                    favour
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.spokenAmount)
    }

    /// The reward and favour on lines of their own; the amount line speaks them.
    private var reward: some View {
        VStack(alignment: .leading, spacing: 2) {
            FittingButtonRow {
                sum
                favour
            }
            OrderMissNote(card: card)
        }
        .accessibilityHidden(true)
    }

    private var sum: some View {
        Text(card.reward).font(.system(.headline, design: .monospaced))
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .opacity(textOpacity)
    }

    /// Keeps its room on a failed order, which takes favour away, so the card doesn't shrink.
    private var favour: some View {
        Text(card.favour).font(.caption2).foregroundStyle(SecondLine())
            .opacity(card.showsFavour ? 1 : 0)
            .accessibilityHidden(!card.showsFavour)
    }

    /// The buttons, with what an accepted order adds; a closed card's note stands over them, so
    /// no card below it moves.
    private var actions: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: ShortOrderBoard.cardSpacing) {
                if card.isAccepted, card.byShip {
                    if let note = card.shipNote { OrderShipNote(text: note, plan: session.routePlanner(for: card)) }
                    ProgressView(value: card.progress).tint(.green)
                    status
                    buttons
                } else {
                    buttons
                    if card.isAccepted { ProgressView(value: card.progress).tint(.green) }
                    // In large text an offer's status comes below the reward instead.
                    if card.isAccepted || !typeSize.isAccessibilitySize { status }
                }
            }
            .opacity(isClosed ? 0 : 1)
            .disabled(isClosed)
            .accessibilityHidden(isClosed)
            if let note = card.closedNote {
                Text(note).font(.subheadline.weight(.semibold))
            }
        }
    }

    private var status: some View {
        Text(card.status).font(.caption).foregroundStyle(SecondLine())
    }

    /// Side by side, so the second is in view as soon as the first is.
    private var buttons: some View {
        HStack(spacing: 8) {
            if card.isAccepted {
                if !card.byShip {
                    Button { session.sendOrder(card.id) } label: { label("orders.send") }
                        .buttonStyle(.borderedProminent)
                        .disabled(!card.canSend)
                }
                Button(role: .destructive) { session.requestAbandon(card.id) } label: {
                    Text(GameText.string("orders.abandon")).frame(minHeight: ShortOrderBoard.buttonHeight)
                }
                .buttonStyle(.borderless)
                .opacity(card.canAbandon ? 1 : 0)
                .disabled(!card.canAbandon)
                .accessibilityHidden(!card.canAbandon)
            } else {
                Button { session.acceptOrder(card.id) } label: { label("orders.accept") }
                    .buttonStyle(.borderedProminent)
                    .disabled(!card.canAccept)
                Button { session.declineOrder(card.id) } label: { label("orders.decline") }
                    .buttonStyle(.bordered)
            }
        }
        .controlSize(.regular)
    }

    private func label(_ key: String) -> some View {
        Text(GameText.string(key))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // A bordered button adds 7 points above and below its label.
            .frame(maxWidth: .infinity, minHeight: ShortOrderBoard.buttonHeight - 14)
    }
}
