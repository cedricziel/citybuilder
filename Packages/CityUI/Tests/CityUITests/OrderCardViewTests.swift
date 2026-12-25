#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// The order card as drawn, and the sheets the panels present themselves.
@MainActor
struct OrderCardViewTests {
    private func height(of card: OrdersBoardModel.Card, in session: GameSession) -> CGFloat {
        NSHostingView(
            rootView: OrderCardView(card: card, session: session, isTV: false)
                .frame(width: 268)
                .fixedSize(horizontal: false, vertical: true)
        ).fittingSize.height
    }

    @Test(
        "a closed card is as tall as it was, so no card below it moves",
        arguments: [(OrderState.offered, OrderState.expired), (.offered, .declined), (.accepted, .failed), (.accepted, .fulfilled)]
    )
    func aClosedCardKeepsItsHeight(open: OrderState, closed: OrderState) {
        let session = boardSession([order(1, state: open)])
        session.toggleOrdersBoard()
        let before = height(of: session.ordersBoard.cards[0], in: session)
        session.world.orders.orders[0].state = closed
        #expect(height(of: session.ordersBoard.cards[0], in: session) == before)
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
