#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// The order card as drawn, and the sheets the panels present themselves.
@MainActor
struct OrderCardViewTests {
    private func height(of card: OrdersBoardModel.Card, in session: GameSession, width: CGFloat = 268) -> CGFloat {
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
            rootView: OrderButtonRow {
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

    @Test("the board's sheet covers the game while it is up")
    func theOrdersSheetCoversTheGame() async throws {
        let session = boardSession([order(1)])
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 600), styleMask: [.borderless], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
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
