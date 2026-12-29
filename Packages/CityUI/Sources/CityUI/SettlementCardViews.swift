import CityCore
import SwiftUI

/// What the card of an island to settle says: the part that scrolls on a screen too short for it.
struct SettlementCardBody: View {
    let session: GameSession
    let card: SettlementCard
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            switch card.content {
            case let .offer(offer):
                forest
                payment(offer)
                // At the largest sizes the promise under the button would leave no room above it.
                if !offer.canPay { missing(offer) } else if typeSize.isAccessibilitySize { SettlementPromise() }
            case .noWay:
                forest
                line(card.noWayText)
            case .later:
                line(card.laterText)
            case let .voyage(voyage):
                line(voyage.text)
            case .back:
                line(card.backText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Room above the title for the cross, whose circle is taller than a line of it.
    static let headerLift: CGFloat = 6

    /// The cross hangs over the title's end, so what follows keeps its usual distance.
    private var header: some View {
        // "Good" closes the settlers' return.
        let hasClose = card.backText == nil
        return VStack(alignment: .leading, spacing: 3) {
            Text(card.title).font(Parchment.title()).fixedSize(horizontal: false, vertical: true)
                .calloutPart(.line("title"))
            if let caption = card.caption {
                Text(caption).font(.caption).opacity(0.75).fixedSize(horizontal: false, vertical: true)
                    .calloutPart(.line("caption"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, hasClose ? PortButtonStyle.minHeight : 0)
        .overlay(alignment: .topTrailing) {
            if hasClose { close.offset(y: -Self.headerLift) }
        }
        .padding(.top, Self.headerLift)
        // Above what follows, where the target hangs.
        .zIndex(1)
    }

    private var close: some View {
        Button(action: session.dismissSettlementCard) {
            // One line of the title with the lift above and below it, so the circle sits level
            // with that line; the target reaches down from there.
            Text(verbatim: " ")
                .font(Parchment.title())
                .hidden()
                .padding(.vertical, Self.headerLift)
                .frame(width: PortButtonStyle.minHeight)
                .overlay {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(Parchment.sunk, in: Circle())
                        .calloutPart(.line("circle"))
                }
                .frame(minHeight: PortButtonStyle.minHeight, alignment: .top)
                .contentShape(Rectangle())
                .calloutPart(.line("close"))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("common.close"))
    }

    private var forest: some View {
        HStack(spacing: 10) {
            GoodIcon(good: .wood, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(l10n: "settle.card.forest").font(.subheadline.weight(.semibold))
                Text(l10n: "settle.card.forest.why").font(.footnote)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Parchment.sunk, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// What the price pays for, and what is left after it.
    private func payment(_ offer: SettlementCard.Offer) -> some View {
        VStack(spacing: 5) {
            amount(offer.settlers, offer.priceText)
            if let stays = offer.staysText { amount(GameText.string("settle.card.stays"), stays) }
        }
    }

    private func amount(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value).font(.system(.subheadline, design: .monospaced).weight(.semibold))
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    private func missing(_ offer: SettlementCard.Offer) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            CalloutMeter(fill: offer.fill, label: offer.missingText ?? "")
                .accessibilityHidden(true)
            Text(offer.missingText ?? "").font(.subheadline.weight(.semibold))
            Text(offer.reserveText).font(.footnote)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func line(_ text: String?) -> some View {
        Text(text ?? "").font(.subheadline).fixedSize(horizontal: false, vertical: true)
            .calloutPart(.line("text"))
    }
}

/// The card's buttons, which stay in place under what scrolls.
struct SettlementCardFooter: View {
    let session: GameSession
    let card: SettlementCard
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch card.content {
            case let .offer(offer):
                if let title = offer.sendTitle {
                    button(title, isPrimary: true, action: session.sendSettlers)
                        .disabled(!offer.canSend || session.isGameOver)
                        .calloutPart(.action)
                    if !typeSize.isAccessibilitySize { SettlementPromise() }
                }
            case let .voyage(voyage):
                // Side by side while both fit on a line.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { voyageButtons(voyage) }
                    VStack(spacing: 8) { voyageButtons(voyage) }
                }
            case .back:
                button(GameText.string("settle.back.ok"), isPrimary: true, action: session.dismissSettlementCard)
            case .noWay, .later:
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private func voyageButtons(_ voyage: SettlementCard.Voyage) -> some View {
        button(GameText.string("routeBanner.follow"), isPrimary: true) { session.followSettlers() }
            .calloutPart(.action)
        button(GameText.string("settle.voyage.callBack"), isPrimary: false, action: session.recallSettlers)
            .disabled(voyage.isCallingBack || session.isGameOver)
    }

    private func button(_ title: String, isPrimary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
        .buttonStyle(PortButtonStyle(isPrimary: isPrimary))
    }
}

/// What calling back returns.
private struct SettlementPromise: View {
    var body: some View {
        Text(l10n: "settle.card.promise").font(.footnote).fixedSize(horizontal: false, vertical: true)
    }
}
