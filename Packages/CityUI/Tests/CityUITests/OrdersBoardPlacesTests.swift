import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// The open board keeps every card's place (#697), and a missed order is not
// lost behind a sheet or off the board (#701).

private let season = CalendarState.ticksPerSeason

@MainActor
private func openBoard(_ orders: [Order], change: (inout World) -> Void = { _ in }) -> GameSession {
    let session = boardSession(orders, change: change)
    session.toggleOrdersBoard()
    return session
}

@MainActor
private func cards(_ session: GameSession) -> [OrdersBoardModel.Card] {
    session.ordersBoard.cards
}

// MARK: - Cards keep their places

@MainActor
@Test("an offer that ends under the open board holds its place, and the new one goes below")
func anEndedOfferHoldsItsPlace() {
    let boundary = UInt64(OrderRules.firstSeason) * season
    // Two accepted orders: at the limit the town does not wait for the offer.
    let session = boardSession([order(2, state: .accepted), order(3, state: .accepted), order(1, offerEnds: boundary)])
    session.world.tickCount = boundary - 1
    // Spare output, so the Crown has something to ask for.
    session.world.statistics.seasons = (0 ..< 4).map { _ in
        var record = SeasonStatistics()
        for good in [Good.wood, .planks] {
            var flow = GoodFlow()
            flow.made = 30
            record.goods[good] = flow
        }
        return record
    }
    session.toggleOrdersBoard()
    #expect(cards(session).map(\.id) == [2, 3, 1])

    session.step()

    #expect(cards(session).map(\.id) == [2, 3, 1, 4])
    #expect(cards(session)[2].closedNote == "This offer has ended.")
    #expect(cards(session)[2].canAccept == false)
    #expect(cards(session)[3].closedNote == nil)
}

@MainActor
@Test("a declined offer stays where it was")
func aDeclinedOfferStays() {
    let session = openBoard([order(1, deadline: 900), order(2, deadline: 1200)])
    session.declineOrder(1)
    session.step()
    #expect(cards(session).map(\.id) == [1, 2])
    #expect(cards(session).map(\.closedNote) == ["Declined", nil])
}

@MainActor
@Test("accepting an offer doesn't move its card to the top")
func anAcceptedOfferKeepsItsPlace() {
    let session = openBoard([order(1, deadline: 900), order(2, deadline: 1200)])
    session.acceptOrder(2)
    session.step()
    #expect(cards(session).map(\.id) == [1, 2])
    #expect(cards(session).map(\.isAccepted) == [false, true])
}

@MainActor
@Test("offers issued while the board is open stand below, in the order they came")
func newOffersStandBelow() {
    let session = openBoard([order(5, deadline: 5000)])
    session.world.orders.orders.append(order(6, deadline: 4000))
    session.world.orders.orders.append(order(7, deadline: 3000))
    #expect(cards(session).map(\.id) == [5, 6, 7])
}

@MainActor
@Test("opening the board again sorts it and clears the closed cards")
func reopeningSortsAndClears() {
    let session = openBoard([order(1, deadline: 900), order(2, deadline: 1200), order(3, deadline: 1500)])
    session.declineOrder(1)
    session.acceptOrder(3)
    session.step()
    session.toggleOrdersBoard()
    session.toggleOrdersBoard()
    #expect(cards(session).map(\.id) == [3, 2])
}

@MainActor
@Test("an order given up or filled under the open board says so")
func aGivenUpAndAFilledOrderSaySo() {
    let session = openBoard([order(1, state: .accepted, deadline: 900), order(2, state: .accepted, deadline: 1200)])
    session.abandonOrder(1)
    session.step()
    session.world.orders.orders[1].state = .fulfilled
    #expect(cards(session).map(\.id) == [1, 2])
    #expect(cards(session).map(\.closedNote) == ["Abandoned. Favour −2.", "Filled"])
    #expect(cards(session).allSatisfy { !$0.canSend && !$0.canAbandon && !$0.canAccept })
}

@MainActor
@Test("no card moves when the world drops closed orders from its history")
func noCardMovesWhenTheHistoryIsTrimmed() {
    let ids = (1 ... OrderRules.closedOrdersKept + 3).map { OrderID($0) }
    let session = openBoard(ids.map { order($0, deadline: UInt64($0) * 100 + 5000) })
    for id in ids {
        session.declineOrder(id)
        session.step()
    }
    #expect(session.world.orders.orders.count == OrderRules.closedOrdersKept)
    #expect(cards(session).map(\.id) == ids)
    #expect(cards(session).allSatisfy { $0.closedNote == "Declined" })
}

@MainActor
@Test("a missed or given-up order shows no favour to win, and a filled one does")
func onlyAFilledOrderKeepsItsFavour() {
    let session = openBoard([order(1, state: .accepted, deadline: 900), order(2, state: .accepted, deadline: 1200)])
    #expect(cards(session).map(\.showsFavour) == [true, true])
    session.world.orders.orders[0].state = .failed
    session.world.orders.orders[1].state = .fulfilled
    #expect(cards(session).map(\.showsFavour) == [false, true])
}

// MARK: - A missed order

@MainActor
@Test("a missed order stays on the board for one season")
func aMissedOrderStaysForASeason() {
    var missed = order(1, state: .failed, deadline: season - 1)
    missed.closedTick = season
    let session = boardSession([order(2), missed]) { $0.tickCount = 2 * season - 1 }
    #expect(cards(session).map(\.id) == [1, 2])
    #expect(cards(session).first?.closedNote == "Missed. Favour −2.")

    session.world.tickCount = 2 * season
    #expect(cards(session).map(\.id) == [2])
}

@MainActor
@Test("an order given up leaves a fresh board at once")
func aGivenUpOrderIsNotShownAsMissed() {
    let session = boardSession([order(1, state: .failed)]) { $0.tickCount = season }
    #expect(cards(session).isEmpty)
}

// MARK: - Banners behind sheets

@MainActor
private func missAnOrder(_ session: GameSession) {
    session.world.orders.orders[0].state = .failed
    session.world.orders.orders[0].closedTick = spring1203Deadline + 1
    session.noteBannerEvents(in: [.orderFailed(order: 1)])
}

@MainActor
@Test("an order missed behind the Ships sheet is told after it closes")
func aMissedOrderWaitsForTheSheet() {
    let session = boardSession([order(1, state: .accepted)])
    session.isRoutesPresented = true
    session.isUnderSheet = true
    missAnOrder(session)
    for _ in 0 ..< 100 {
        session.step()
    }
    #expect(session.banner == nil)

    session.isRoutesPresented = false
    session.isUnderSheet = false
    #expect(session.banner?.title.hasPrefix("Order missed") == true)
}

@MainActor
@Test("a banner waits behind a sheet a panel presents itself")
func aBannerWaitsBehindAPanelsSheet() {
    let session = boardSession([order(1, state: .accepted)])
    session.isUnderPanelSheet = true
    missAnOrder(session)
    #expect(session.banner == nil)
    session.isUnderPanelSheet = false
    #expect(session.banner?.title.hasPrefix("Order missed") == true)
}

@MainActor
@Test("a banner on screen when a sheet opens shows again after it")
func aShownBannerComesBackAfterTheSheet() {
    let session = boardSession([order(1, state: .accepted)])
    missAnOrder(session)
    session.isUnderSheet = true
    #expect(session.banner == nil)
    session.isUnderSheet = false
    #expect(session.banner?.title.hasPrefix("Order missed") == true)
}

@MainActor
@Test("Fire! waits behind a sheet that can't show it")
func fireWaitsBehindOtherSheets() {
    let session = boardSession([])
    let fire = SessionBanner(title: "Fire!", description: "A house burns.")
    session.isUnderSheet = true
    session.show(fire, isUrgent: true)
    #expect(session.banner == nil)
    session.isUnderSheet = false
    #expect(session.banner == fire)
}
