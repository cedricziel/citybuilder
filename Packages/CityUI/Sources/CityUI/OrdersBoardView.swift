import CityCore
import SwiftUI

/// One order as a card: issuer, title, good, reward, progress and the
/// buttons its state allows. Spec: `platform-shells` / Order board.
struct OrderCardView: View {
    let card: OrdersBoardModel.Card
    let session: GameSession
    let isTV: Bool

    private var isClosed: Bool {
        card.closedNote != nil
    }

    /// A closed card's icon and dot.
    private var markOpacity: Double {
        isClosed ? 0.45 : 1
    }

    /// A closed card's order, still 3:1 or better on the board: the player has to read which it was.
    private var textOpacity: Double {
        isClosed ? 0.8 : 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            summary
            // The note stands over the hidden status and buttons: the card keeps its height,
            // and no card below it moves.
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(card.status).font(.caption).foregroundStyle(.secondary)
                    buttons
                }
                .opacity(isClosed ? 0 : 1)
                .disabled(isClosed)
                .accessibilityHidden(isClosed)
                if let note = card.closedNote {
                    Text(note).font(.subheadline.weight(.semibold))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            card.isFestival && !isClosed ? Color.orange.opacity(0.12) : Color.primary.opacity(isClosed ? 0.03 : 0.06),
            in: RoundedRectangle(cornerRadius: 10)
        )
        .overlay {
            if card.isAccepted, !isClosed {
                RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor, lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            [
                "\(card.issuerName): \(card.title), \(card.quantity) \(card.goodName), \(card.deadline), \(card.reward)",
                card.closedNote
            ].compactMap(\.self).joined(separator: ", ")
        )
    }

    /// Who asks, for what and for how much.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Group {
                    if card.isFestival {
                        Image(systemName: "party.popper.fill").font(.caption).foregroundStyle(.orange)
                    } else {
                        Circle().fill(Color(hex: card.issuerColourHex)).frame(width: 10, height: 10)
                    }
                }
                .opacity(markOpacity)
                Text(card.issuerName).font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(card.deadline).font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                GoodIconLoader.image(for: card.good)
                    .resizable()
                    .interpolation(GoodIconLoader.interpolation)
                    .frame(width: 32, height: 32)
                    .opacity(markOpacity)
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title).font(.headline)
                    Text(verbatim: "\(card.quantity) \(GameText.inSentence(card.goodName))")
                        .font(.system(.subheadline, design: .monospaced))
                }
                .opacity(textOpacity)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(card.reward).font(.system(.headline, design: .monospaced)).opacity(textOpacity)
                    // Its space stays, so the card keeps its height.
                    Text(card.favour).font(.caption2).foregroundStyle(.secondary)
                        .opacity(card.showsFavour ? 1 : 0)
                        .accessibilityHidden(!card.showsFavour)
                }
            }
            // An offer keeps the bar's space, so accepting it moves no card below.
            ProgressView(value: card.progress).tint(.green)
                .opacity(card.isAccepted && !isClosed ? 1 : 0)
                .accessibilityHidden(!card.isAccepted || isClosed)
        }
    }

    private var buttons: some View {
        OrderButtonRow {
            if card.isAccepted {
                if !card.byShip {
                    Button { session.sendOrder(card.id) } label: { label("orders.send", height: Self.borderedLabelHeight) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!card.canSend)
                } else {
                    Label(GameText.string("orders.unloadAtPort"), systemImage: "ferry.fill")
                        .font(.caption).foregroundStyle(.secondary)
                }
                // Its space stays once something is delivered, so the card keeps its height.
                Button(role: .destructive) { session.abandonOrder(card.id) } label: {
                    label("orders.abandon", height: Self.plainLabelHeight)
                }
                .buttonStyle(.borderless)
                .opacity(card.canAbandon ? 1 : 0)
                .disabled(!card.canAbandon)
                .accessibilityHidden(!card.canAbandon)
            } else {
                Button { session.acceptOrder(card.id) } label: { label("orders.accept", height: Self.borderedLabelHeight) }
                    .buttonStyle(.borderedProminent)
                    .disabled(!card.canAccept)
                Button { session.declineOrder(card.id) } label: { label("orders.decline", height: Self.borderedLabelHeight) }
                    .buttonStyle(.bordered)
            }
        }
        .controlSize(isTV ? .large : Self.controlSize)
    }

    private func label(_ key: String, height: CGFloat?) -> some View {
        Text(GameText.string(key)).frame(minHeight: height)
    }

    /// Touch screens need 44 points: a bordered button adds 7 above and below its label.
    #if os(iOS)
        private static let borderedLabelHeight: CGFloat? = 30
        private static let plainLabelHeight: CGFloat? = 44
        private static let controlSize = ControlSize.regular
    #else
        private static let borderedLabelHeight: CGFloat? = nil
        private static let plainLabelHeight: CGFloat? = nil
        private static let controlSize = ControlSize.small
    #endif
}

/// A card's buttons, each at its own width: side by side where they fit, stacked where they
/// don't, as at the largest text sizes.
struct OrderButtonRow<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { buttons }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 6) { buttons }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The favour of each issuer as pills, with the perk in the help text.
struct FavourPillsView: View {
    let rows: [OrdersBoardModel.FavourRow]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(rows) { row in
                HStack(spacing: 5) {
                    Circle().fill(Color(hex: row.colourHex)).frame(width: 9, height: 9)
                    Text(row.name.replacingOccurrences(of: "The ", with: "")).font(.caption).lineLimit(1)
                    Text(verbatim: "\(row.value)").font(.system(.caption, design: .monospaced)).fontWeight(.semibold)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.06), in: Capsule())
                .help(row.perk)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(GameText.string("orders.a11y.favour", row.name, row.value))
                .accessibilityValue(row.perk)
            }
        }
    }
}

/// The cards and the favour readout, shared by the column and the sheet.
struct OrdersBoardContent: View {
    let session: GameSession
    let isTV: Bool

    var body: some View {
        let board = session.ordersBoard
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                FavourPillsView(rows: board.favour)
                if board.cards.isEmpty {
                    Text(l10n: "orders.empty")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(board.cards) { card in
                    OrderCardView(card: card, session: session, isTV: isTV)
                }
                ForEach(board.favour.filter { $0.step > 0 || $0.value != 0 }) { row in
                    Text(verbatim: "\(row.name): \(row.perk)").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)
        }
        .tvScrollFocus()
    }
}

/// The board as a glass column on the trailing edge. Spec: `platform-shells`
/// / Order board layout.
struct OrdersBoardColumn: View {
    let session: GameSession
    let frame: CGRect
    let isTV: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(l10n: "orders.title").font(.title3.weight(.bold))
                Spacer(minLength: 0)
                Button {
                    session.isOrdersPresented = false
                } label: {
                    Image(systemName: "xmark").imageScale(.medium).padding(8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(GameText.string("orders.close"))
                .cancelActionHotkey()
            }
            OrdersBoardContent(session: session, isTV: isTV)
        }
        .padding(14)
        .frame(width: frame.width, height: frame.height, alignment: .topLeading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .tvFocusSection()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(GameText.string("orders.title"))
    }
}

/// The board as a sheet, where there is no room for the column.
struct OrdersBoardSheet: View {
    let session: GameSession

    var body: some View {
        NavigationStack {
            OrdersBoardContent(session: session, isTV: false)
                .padding(.horizontal)
                .navigationTitle(GameText.string("orders.title"))
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(GameText.string("common.done")) { session.isOrdersPresented = false }.cancelActionHotkey()
                    }
                }
        }
        .coversTheGame(of: session)
    }
}

extension View {
    /// Tells the session that this sheet, which a panel presents itself, covers the game.
    func coversTheGame(of session: GameSession) -> some View {
        onAppear { session.isUnderPanelSheet = true }
            .onDisappear { session.isUnderPanelSheet = false }
    }
}

/// The HUD entry: a capsule with the open count, or on a phone and Apple TV
/// a round button. A dot marks a waiting offer.
struct OrdersChipView: View {
    let chip: OrdersChipModel
    let layout: HUDLayout
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if layout.showsRoundOrdersEntry {
                Image(systemName: "scroll.fill")
                    .hudIconFont()
                    .hudRoundButtonFace()
                    .overlay(alignment: .topTrailing) { badge }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "scroll.fill")
                    Text(l10n: "orders.title").fontWeight(.semibold)
                    Text(verbatim: "\(chip.accepted)/\(OrderRules.maxAccepted)").monospacedDigit()
                }
                .font(.subheadline)
                .padding(.horizontal, 12)
                .frame(minHeight: layout.focusableHeight(32))
                .background(.thinMaterial, in: Capsule())
                .overlay(alignment: .topTrailing) { badge }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(chip.accessibilityLabel)
        .accessibilityIdentifier("hud.ordersChip")
    }

    @ViewBuilder
    private var badge: some View {
        if chip.hasOffer { OrdersOfferDot() }
    }
}

/// The mark of a waiting offer.
struct OrdersOfferDot: View {
    var body: some View {
        Circle().fill(Color.red).frame(width: 10, height: 10)
            .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

extension CityRootView {
    /// The chip at the left of the menu buttons; nil without an active calendar.
    @ViewBuilder
    func ordersChip(layout: HUDLayout) -> some View {
        if let chip = session.ordersChip {
            OrdersChipView(chip: chip, layout: layout) { session.toggleOrdersBoard() }
        }
    }
}

extension View {
    /// The board as a sheet where it has no column. Spec: `platform-shells`
    /// / Order board layout.
    func ordersSheet(session: GameSession, presentation: OrderBoardLayout.Presentation) -> some View {
        sheet(isPresented: session.ordersSheetBinding(presentation: presentation)) {
            OrdersBoardSheet(session: session).hudSheetDetents()
        }
    }
}
