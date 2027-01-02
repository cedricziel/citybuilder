import CityCore
import SwiftUI

/// One order as a card: issuer, title, good, reward, progress and the
/// buttons its state allows. Spec: `platform-shells` / Order board.
struct OrderCardView: View {
    let card: OrdersBoardModel.Card
    let session: GameSession
    let isTV: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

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
                // An offer by ship with the longest words an accepted one has, unseen: every
                // state of the card is as tall, so accepting it moves no card below.
                if let room = card.shipRoom {
                    VStack(alignment: .leading, spacing: 6) {
                        statusLine(room.offerStatus)
                        FittingButtonRow { offerButtons }.controlSize(buttonSize)
                        OrderShipNote(text: room.note)
                    }
                    .hidden()
                }
                VStack(alignment: .leading, spacing: 6) {
                    statusLine(card.status)
                    if let note = card.shipNote { OrderShipNote(text: note, plan: session.routePlanner(for: card)) }
                    buttons
                    if !card.isAccepted, let note = card.note(at: typeSize) { OrderShipNote(text: note) }
                }
                .opacity(isClosed ? 0 : 1)
                .disabled(isClosed)
                .accessibilityHidden(isClosed)
                if let note = card.closedNote {
                    Text(note).font(.subheadline.weight(.semibold))
                }
            }
        }
        .orderCardFace(card, verticalPadding: 8)
    }

    /// Who asks, for what and for how much.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            OrderHeaderRow {
                OrderIssuerMark(card: card).opacity(markOpacity)
                Text(card.issuerName).font(.caption).foregroundStyle(SecondLine())
            } deadline: {
                Text(card.deadline).font(.caption).foregroundStyle(SecondLine())
            }
            OrderSummaryRow {
                GoodIconLoader.image(for: card.good)
                    .resizable()
                    .interpolation(GoodIconLoader.interpolation)
                    .frame(width: 32, height: 32)
                    .opacity(markOpacity)
            } title: {
                Text(card.title).font(.headline).opacity(textOpacity)
            } amount: {
                Text(verbatim: "\(card.quantity) \(GameText.inSentence(card.goodName))")
                    .font(.system(.subheadline, design: .monospaced))
                    .opacity(textOpacity)
            } reward: {
                Text(card.reward).font(.system(.headline, design: .monospaced)).opacity(textOpacity)
            } favour: {
                // Its space stays, so the card keeps its height.
                Text(card.favour).font(.caption2).foregroundStyle(SecondLine())
                    .opacity(card.showsFavour ? 1 : 0)
                    .accessibilityHidden(!card.showsFavour)
            }
            // On its own line: beside the reward it would squeeze the title on a small phone.
            OrderMissNote(card: card)
                .frame(maxWidth: .infinity, alignment: .trailing)
            // An offer keeps the bar's space, so accepting it moves no card below.
            ProgressView(value: card.progress).tint(.green)
                .opacity(card.isAccepted && !isClosed ? 1 : 0)
                .accessibilityHidden(!card.isAccepted || isClosed)
        }
    }

    private var buttons: some View {
        FittingButtonRow {
            if card.isAccepted {
                if !card.byShip {
                    Button { session.sendOrder(card.id) } label: { label("orders.send", height: Self.borderedLabelHeight) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!card.canSend)
                }
                // Its space stays once something is delivered, so the card keeps its height.
                Button(role: .destructive) { session.requestAbandon(card.id) } label: {
                    label("orders.abandon", height: Self.plainLabelHeight)
                }
                .buttonStyle(.borderless)
                .opacity(card.canAbandon ? 1 : 0)
                .disabled(!card.canAbandon)
                .accessibilityHidden(!card.canAbandon)
            } else {
                offerButtons
            }
        }
        .controlSize(buttonSize)
    }

    @ViewBuilder
    private var offerButtons: some View {
        Button { session.acceptOrder(card.id) } label: { label("orders.accept", height: Self.borderedLabelHeight) }
            .buttonStyle(.borderedProminent)
            .disabled(!card.canAccept)
        Button { session.declineOrder(card.id) } label: { label("orders.decline", height: Self.borderedLabelHeight) }
            .buttonStyle(.bordered)
    }

    private var buttonSize: ControlSize {
        isTV ? .large : Self.controlSize
    }

    private func statusLine(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(SecondLine()).fixedSize(horizontal: false, vertical: true)
    }

    private func label(_ key: String, height: CGFloat?) -> some View {
        Text(GameText.string(key)).frame(minHeight: height)
    }

    // Touch screens need 44 points: a bordered button adds 7 above and below its label.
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

extension OrdersBoardModel.Card {
    /// What the card says about a ship. At an accessibility text size the room kept for it is a
    /// screenful, so an offer says it too.
    func note(at typeSize: DynamicTypeSize) -> String? {
        shipNote ?? (typeSize.isAccessibilitySize ? shipHint : nil)
    }
}

/// What missing the order costs. Its room stays on a closed card, so no card below it moves.
struct OrderMissNote: View {
    let card: OrdersBoardModel.Card

    var body: some View {
        if let note = card.missNote {
            Text(note).font(.caption2).foregroundStyle(SecondLine())
                .fixedSize(horizontal: false, vertical: true)
                .opacity(card.showsMissNote ? 1 : 0)
                .accessibilityHidden(!card.showsMissNote)
        }
    }
}

/// What an accepted order by ship says to do, whole on as many lines as it takes.
struct OrderShipNote: View {
    let text: String
    /// Set where the words ask for a route: they then lead to where it is planned.
    var plan: (() -> Void)?

    var body: some View {
        if let plan {
            // Borderless, as Abandon is. Its target takes the words' place in the layout and
            // grows upwards, over text, clear of the buttons below.
            Button(action: plan) { words }
                .buttonStyle(CalloutFooterButtonStyle(reach: CalloutTouchReach(grows: .top, nearGap: 0)))
                .foregroundStyle(.primary)
        } else {
            words.foregroundStyle(SecondLine())
        }
    }

    /// A link shows by its underline and blue ferry: caption text in the accent colour is too
    /// faint on a card.
    private var words: some View {
        Label {
            Text(text).underline(plan != nil)
        } icon: {
            Image(systemName: "ferry.fill")
                .foregroundStyle(plan == nil ? AnyShapeStyle(SecondLine()) : AnyShapeStyle(Color.accentColor))
        }
        .font(.caption)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Who asks: the issuer's dot, or the town's party popper.
struct OrderIssuerMark: View {
    let card: OrdersBoardModel.Card

    var body: some View {
        if card.isFestival {
            Image(systemName: "party.popper.fill").font(.caption).foregroundStyle(.orange)
        } else {
            Circle().fill(Color(hex: card.issuerColourHex)).frame(width: 10, height: 10)
        }
    }
}

extension View {
    /// A card's ground, its accepted outline and what VoiceOver calls it.
    func orderCardFace(_ card: OrdersBoardModel.Card, verticalPadding: CGFloat) -> some View {
        let isClosed = card.closedNote != nil
        return padding(.horizontal, 12)
            .padding(.vertical, verticalPadding)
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
}

/// The favour of each issuer as pills, with the perk in the help text.
struct FavourPillsView: View {
    let rows: [OrdersBoardModel.FavourRow]
    /// What favour is for, under the pills.
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            pills
            if let note {
                Text(note).font(.caption2).foregroundStyle(SecondLine()).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var pills: some View {
        // Each chip is as wide as its name, so a name is never cut to fit a column.
        FlowLayout {
            ForEach(rows) { row in
                HStack(spacing: 5) {
                    Circle().fill(Color(hex: row.colourHex)).frame(width: 9, height: 9)
                    Text(row.name.replacingOccurrences(of: "The ", with: ""))
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: "\(row.value)").font(.system(.caption, design: .monospaced)).fontWeight(.semibold)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                // A capsule on one line, and still a tidy shape on two.
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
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
    let board: OrdersBoardModel
    let isTV: Bool
    var isShort = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // A short board starts with the offers; the favour follows them.
                if !isShort { FavourPillsView(rows: board.favour, note: board.favourNote) }
                if board.cards.isEmpty {
                    Text(verbatim: board.emptyText)
                        .font(.caption).foregroundStyle(SecondLine())
                }
                ForEach(board.cards) { card in
                    if isShort {
                        ShortOrderCardView(card: card, session: session)
                    } else {
                        OrderCardView(card: card, session: session, isTV: isTV)
                    }
                }
                // Below the cards, so that none moves when it goes.
                if let note = board.waitNote {
                    Label(note, systemImage: "pause.circle")
                        .font(.caption).foregroundStyle(SecondLine())
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isShort { FavourPillsView(rows: board.favour, note: board.favourNote) }
                ForEach(board.favour.filter { $0.step > 0 || $0.value != 0 }) { row in
                    Text(verbatim: "\(row.name): \(row.perk)").font(.caption2).foregroundStyle(SecondLine())
                }
            }
            .padding(.vertical, 2)
        }
        .tvScrollFocus()
        .abandonConfirmation(session: session)
    }
}

private extension View {
    /// The question before an order is given up, on the board, so that it shows over its sheet too.
    func abandonConfirmation(session: GameSession) -> some View {
        alert(
            session.abandonRequest?.title ?? "",
            isPresented: Binding(
                get: { session.abandonRequest != nil },
                set: { if !$0 { session.abandonRequest = nil } }
            ),
            presenting: session.abandonRequest
        ) { request in
            Button(GameText.string("orders.abandon"), role: .destructive) { session.confirmAbandon(request) }
            Button(GameText.string("common.cancel"), role: .cancel) {}
        } message: { request in
            Text(request.message)
        }
    }
}

/// The board as a glass column on the trailing edge. Spec: `platform-shells`
/// / Order board layout.
struct OrdersBoardColumn: View {
    let session: GameSession
    let frame: CGRect
    let isTV: Bool
    var isShort = false

    var body: some View {
        let board = session.ordersBoard
        return VStack(alignment: .leading, spacing: isShort ? ShortOrderBoard.spacing : 10) {
            HStack {
                if isShort {
                    ShortOrderBoardTitle(offerCount: board.offerCountText)
                } else {
                    title
                }
                Spacer(minLength: 0)
                Button {
                    session.isOrdersPresented = false
                } label: {
                    Image(systemName: "xmark").imageScale(.medium).padding(8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(GameText.string("orders.close"))
                .panelCancelHotkey()
            }
            OrdersBoardContent(session: session, board: board, isTV: isTV, isShort: isShort)
        }
        // A short board has no room to grow with the largest text sizes.
        .dynamicTypeSize(...(isShort ? DynamicTypeSize.accessibility1 : .accessibility5))
        .padding(isShort ? ShortOrderBoard.padding : 14)
        .frame(width: frame.width, height: frame.height, alignment: .topLeading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .tvFocusSection()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(GameText.string("orders.title"))
    }

    private var title: some View {
        Text(l10n: "orders.title").font(.title3.weight(.bold))
    }
}

/// The board as a sheet, where there is no room for the column.
struct OrdersBoardSheet: View {
    let session: GameSession

    var body: some View {
        NavigationStack {
            OrdersBoardContent(session: session, board: session.ordersBoard, isTV: false)
                .padding(.horizontal)
                .sheetPaperGround()
                .navigationTitle(GameText.string("orders.title"))
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(GameText.string("common.done")) { session.isOrdersPresented = false }.cancelActionHotkey()
                    }
                }
        }
        .sheetPaper()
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
                .hudBarGlass()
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
