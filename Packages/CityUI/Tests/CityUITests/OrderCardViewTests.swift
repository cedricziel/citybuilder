#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// The order card as drawn, and the sheets the panels present themselves.
@MainActor
@Suite(.closesWindows)
struct OrderCardViewTests {
    func height(of card: OrdersBoardModel.Card, in session: GameSession, width: CGFloat = 268) -> CGFloat {
        NSHostingView(
            rootView: OrderCardView(card: card, session: session, isTV: false)
                .frame(width: width)
                .fixedSize(horizontal: false, vertical: true)
        ).fittingSize.height
    }

    @Test(
        "a closed card is as tall as it was, so no card below it moves",
        arguments: [(OrderState.offered, OrderState.expired), (.offered, .declined), (.accepted, .failed), (.accepted, .fulfilled)],
        // The narrow width stacks the buttons, as the largest text sizes do.
        [CGFloat(268), 150]
    )
    func aClosedCardKeepsItsHeight(states: (open: OrderState, closed: OrderState), width: CGFloat) {
        let session = boardSession([order(1, state: states.open)])
        session.toggleOrdersBoard()
        let before = height(of: session.ordersBoard.cards[0], in: session, width: width)
        session.world.orders.orders[0].state = states.closed
        #expect(height(of: session.ordersBoard.cards[0], in: session, width: width) == before)
    }

    @Test("accepting an offer keeps the card's height, so no card below it moves")
    func acceptingKeepsTheHeight() {
        let session = boardSession([order(1)])
        session.toggleOrdersBoard()
        let before = height(of: session.ordersBoard.cards[0], in: session)
        session.world.orders.orders[0].state = .accepted
        #expect(height(of: session.ordersBoard.cards[0], in: session) == before)
    }

    /// The room for an accepted order's words is a screenful there (#831).
    @Test("scenario: an offer says them at the largest text size", arguments: Language.shipped)
    func anOfferSaysTheWordsAtTheLargestSize(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let session = boardSession([order(1, issuer: .rival(1))])
            session.toggleOrdersBoard()
            let offer = session.ordersBoard.cards[0]
            #expect(offer.note(at: .large) == nil)
            let words = try #require(offer.note(at: .accessibility5))

            session.world.orders.orders[0].state = .accepted
            let accepted = session.ordersBoard.cards[0]
            #expect(accepted.note(at: .large) == words)
            #expect(accepted.note(at: .accessibility5) == words)
        }
    }

    @Test("an order without a ship has no words to say", arguments: [DynamicTypeSize.large, .accessibility5])
    func anOrderByLandSaysNothing(typeSize: DynamicTypeSize) {
        let session = boardSession([order(1)])
        session.toggleOrdersBoard()
        #expect(session.ordersBoard.cards[0].note(at: typeSize) == nil)
    }

    @Test("a first delivery keeps the card's height, though it can no longer be given up", arguments: [CGFloat(268), 150])
    func aFirstDeliveryKeepsTheHeight(width: CGFloat) {
        let session = boardSession([order(1, issuer: .rival(1), state: .accepted)])
        session.toggleOrdersBoard()
        let before = height(of: session.ordersBoard.cards[0], in: session, width: width)
        session.world.orders.orders[0].delivered = 8
        #expect(height(of: session.ordersBoard.cards[0], in: session, width: width) == before)
    }

    /// The German labels of an accepted order, at the card's width on a 375 point screen and
    /// narrower, as the largest text sizes make it.
    private func buttonRow(width: CGFloat) -> CGSize {
        NSHostingView(
            rootView: FittingButtonRow {
                Button("Liefern") {}.buttonStyle(.borderedProminent)
                Button("Aufgeben") {}.buttonStyle(.borderless)
            }
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
        ).fittingSize
    }

    @Test("the buttons sit side by side where both fit, and stack where they don't")
    func theButtonsStackInsteadOfCutting() {
        let side = buttonRow(width: 327).height
        #expect(buttonRow(width: 600).height == side)
        #expect(buttonRow(width: 100).height > side * 1.5, "stacked, not squeezed")
    }

    private func size(of view: some View, width: CGFloat) -> CGSize {
        NSHostingView(rootView: view.frame(width: width).fixedSize(horizontal: false, vertical: true)).fittingSize
    }

    /// The German labels of the route panel's buttons. They need about 300 points on one line.
    private func routeButtons(width: CGFloat) -> CGFloat {
        size(
            of: SplitButtonRow {
                Button("Rückgängig", systemImage: "arrow.uturn.backward") {}
            } trailing: {
                Button("Abbrechen") {}
                Button("Übernehmen") {}.buttonStyle(.borderedProminent)
            }
            .buttonStyle(.bordered),
            width: width
        ).height
    }

    @Test("the route panel's undo takes a line of its own before any label breaks")
    func theRouteButtonsStackInsteadOfBreaking() {
        let oneLine = routeButtons(width: 600)
        #expect(routeButtons(width: 240) > oneLine * 1.8)
        #expect(routeButtons(width: 240) < oneLine * 2.6, "two lines: the other two stay side by side")
        #expect(routeButtons(width: 120) > routeButtons(width: 240), "all three stacked")
    }

    /// Short parts, so that only the layout decides the height.
    private func summary(width: CGFloat, reward: String = "$540") -> CGFloat {
        size(
            of: OrderSummaryRow {
                Color.red.frame(width: 32, height: 32)
            } title: {
                Text(verbatim: "Holz").font(.headline)
            } amount: {
                Text(verbatim: "5 Holz").font(.system(.subheadline, design: .monospaced))
            } reward: {
                Text(verbatim: reward).font(.system(.headline, design: .monospaced))
            } favour: {
                Text(verbatim: "+2 Gunst").font(.caption2)
            },
            width: width
        ).height
    }

    @Test("the reward stays on one line, however narrow the card")
    func theRewardNeverBreaks() {
        #expect(summary(width: 100, reward: "$540000000") == summary(width: 100, reward: "$5"))
    }

    @Test("the order's parts stack only where they don't fit side by side")
    func theSummaryStacksOnlyWhereItMust() {
        #expect(summary(width: 268) == summary(width: 600))
        #expect(summary(width: 150) > summary(width: 268) * 1.4)
    }

    private func header(width: CGFloat) -> CGFloat {
        size(
            of: OrderHeaderRow {
                Text(verbatim: "Die Gezeitenfahrer").font(.caption)
            } deadline: {
                Text(verbatim: "bis Herbst 1203").font(.caption)
            },
            width: width
        ).height
    }

    @Test("the deadline goes below the issuer where both don't fit")
    func theHeaderStacks() {
        let oneLine = header(width: 600)
        #expect(header(width: 268) == oneLine)
        #expect(header(width: 110) > oneLine * 1.8)
        #expect(header(width: 110) < oneLine * 2.5, "two lines, neither broken")
    }

    @Test("the board's sheet covers the game while it is up")
    func theOrdersSheetCoversTheGame() async throws {
        let session = boardSession([order(1)])
        let window = testWindow(contentRect: CGRect(x: 0, y: 0, width: 400, height: 600))
        window.contentView = NSHostingView(rootView: OrdersBoardSheet(session: session))
        window.contentView?.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        #expect(session.isUnderPanelSheet)

        window.contentView = nil
        try await Task.sleep(for: .milliseconds(200))
        #expect(!session.isUnderPanelSheet)
    }
}
#endif
