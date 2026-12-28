import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// What the orders screens tell the player: giving up asks first (#840), offers
// wait while the board is read (#847), an empty board says when the crown may
// ask (#848), and an offer's banner is not late (#841).

private let season = CalendarState.ticksPerSeason

@MainActor
private func banners(_ session: GameSession) -> [SessionBanner] {
    (session.banner.map { [$0] } ?? []) + session.bannerQueue.map(\.banner)
}

// MARK: - Giving up an order

@MainActor
@Test("scenario: giving up an order asks first")
func scenarioGivingUpAnOrderAsksFirst() throws {
    let session = boardSession([order(1, quantity: 19, state: .accepted)])
    session.requestAbandon(1)
    let request = try #require(session.abandonRequest)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(request.title == "Give up the order for 19 planks?")
    #expect(request.message == "The Crown's favour falls by 2.")

    session.confirmAbandon(request)
    #expect(session.abandonRequest == nil)
    #expect(session.world.pendingCommands == [.abandonOrder(1)])
}

@MainActor
@Test func theQuestionIsAskedInGerman() {
    let session = boardSession([order(1, quantity: 19, state: .accepted)])
    Language.$scoped.withValue(.de) { session.requestAbandon(1) }
    #expect(session.abandonRequest?.title == "Auftrag über 19 Bretter aufgeben?")
    #expect(session.abandonRequest?.message == "Die Gunst der Krone sinkt um 2.")
}

@MainActor
@Test func theQuestionNamesTheRivalWhoseFavourFalls() {
    let session = boardSession([order(1, issuer: .rival(1), good: .bread, quantity: 24, state: .accepted)]) { world in
        world.rivals = [RivalTown(
            id: 1, name: "Ravenmoor", islandID: 1, culture: .mediterranean, colour: .crimson,
            age: world.age, treasury: 100, townCenterID: EntityID(raw: 9), ai: RivalAIState()
        )]
    }
    session.requestAbandon(1)
    #expect(session.abandonRequest?.message == "Ravenmoor's favour falls by 2.")
}

@MainActor
@Test func closingTheBoardDropsTheQuestion() {
    let session = boardSession([order(1, state: .accepted)])
    session.toggleOrdersBoard()
    session.requestAbandon(1)
    session.toggleOrdersBoard()
    #expect(session.abandonRequest == nil)
}

@MainActor
@Test("scenario: an order given up raises no banner")
func scenarioAnOrderGivenUpRaisesNoBanner() {
    let session = boardSession([order(1, state: .accepted)])
    session.abandonOrder(1)
    session.step()
    #expect(session.world.order(1)?.state == .failed)
    #expect(!banners(session).contains { $0.title.hasPrefix("Order missed") })
}

// MARK: - The town waits for an answer

@MainActor
@Test("scenario: the town waits while an offer is on the open board")
func scenarioTheTownWaitsWhileAnOfferIsOnTheOpenBoard() {
    let session = boardSession([order(1, offerEnds: season)]) { $0.tickCount = season - 1 }
    session.speed = .triple
    session.toggleOrdersBoard()
    for _ in 0 ..< 10 {
        session.timerFired()
    }
    #expect(session.world.tickCount == season - 1)
    #expect(session.world.order(1)?.state == .offered)

    session.toggleOrdersBoard()
    session.timerFired()
    #expect(session.world.order(1)?.state == .expired)
}

@MainActor
@Test("an answer is applied at once, and the town waits for the next one")
func anAnswerIsAppliedAndTheNextOfferWaits() {
    let session = boardSession([order(1), order(2)])
    session.speed = .triple
    session.toggleOrdersBoard()
    session.acceptOrder(1)
    session.timerFired()
    #expect(session.world.order(1)?.state == .accepted)
    #expect(session.world.tickCount == 1)

    session.declineOrder(2)
    session.timerFired()
    #expect(session.world.order(2)?.state == .declined)
    #expect(session.world.tickCount == 4)
}

@MainActor
@Test func aRivalsQueuedMoveDoesNotEndTheWait() {
    let session = boardSession([order(1)]) { $0.enqueue(.rivalMarketSell(1, .wood, 1)) }
    session.toggleOrdersBoard()
    session.step()
    #expect(session.world.tickCount == 0)
}

@MainActor
@Test("at the order limit the town does not wait, so a slot can come free")
func atTheOrderLimitTheTownGoesOn() {
    let session = boardSession([order(1, state: .accepted), order(2, state: .accepted), order(3)])
    session.toggleOrdersBoard()
    session.step()
    #expect(session.world.tickCount == 1)
    #expect(session.ordersBoard.waitNote == nil)
}

/// Two accepted orders and two offers a tick short of their end, on the open board.
@MainActor
private func fullBoardAtTheLastTick() -> GameSession {
    let session = boardSession([
        order(1, state: .accepted), order(2, state: .accepted),
        order(3, offerEnds: season), order(4, offerEnds: season)
    ]) { $0.tickCount = season - 1 }
    session.toggleOrdersBoard()
    return session
}

@MainActor
@Test("scenario: the town waits behind the give-up question")
func scenarioTheTownWaitsBehindTheGiveUpQuestion() {
    let session = fullBoardAtTheLastTick()
    session.requestAbandon(1)
    session.step()
    #expect(session.world.tickCount == season - 1)
    #expect(session.world.order(3)?.state == .offered)

    // Keep: the alert's binding drops the question.
    session.abandonRequest = nil
    session.step()
    #expect(session.world.tickCount == season)
}

@MainActor
@Test func closingTheBoardOnTheQuestionLetsTheTownGoOn() {
    let session = fullBoardAtTheLastTick()
    session.requestAbandon(1)
    session.toggleOrdersBoard()
    session.step()
    #expect(session.world.tickCount == season)
}

@MainActor
@Test("scenario: no offer lapses between giving up and answering")
func scenarioNoOfferLapsesBetweenGivingUpAndAnswering() throws {
    let session = fullBoardAtTheLastTick()
    session.requestAbandon(1)
    try session.confirmAbandon(#require(session.abandonRequest))
    session.step()
    session.step()
    #expect(session.world.order(1)?.state == .failed)
    #expect(session.world.order(3)?.state == .offered)
    #expect(session.world.order(4)?.state == .offered)
    #expect(session.world.tickCount == season)
}

@MainActor
@Test func theBoardSaysThatTheTownWaits() {
    let waiting = boardSession([order(1)])
    #expect(waiting.ordersBoard.waitNote == "The town waits while an offer is open. Accept it, decline it or close the board.")
    Language.$scoped.withValue(.de) {
        #expect(waiting.ordersBoard.waitNote ==
            "Die Stadt wartet, solange ein Angebot offen ist. Nimm an, lehne ab oder schließe die Aufträge.")
    }
    #expect(boardSession([order(1, state: .accepted)]).ordersBoard.waitNote == nil)
}

// MARK: - The empty board

@MainActor
@Test("scenario: an old town's empty board says when the crown may ask")
func scenarioAnOldTownsEmptyBoardSaysWhenTheCrownMayAsk() {
    #expect(boardSession([]).ordersBoard.emptyText.hasPrefix("No orders yet."))
    let old = boardSession([]) { $0.tickCount = UInt64(OrderRules.firstSeason) * season }
    #expect(old.ordersBoard.emptyText ==
        "No orders right now. The Crown may ask in Spring 1202; neighbours ask when they are short.")
    Language.$scoped.withValue(.de) {
        #expect(old.ordersBoard.emptyText ==
            "Gerade keine Aufträge. Im Frühling 1202 fragt vielleicht die Krone; Nachbarstädte fragen, wenn ihnen etwas fehlt.")
    }
}

// MARK: - The offer's banner

@MainActor
@Test("an offer's banner does not wait for a building to be placed on iPhone")
func anOffersBannerDoesNotWaitForThePlacement() {
    let session = boardSession([order(1)])
    session.confirmsBuildingPlacement = true
    session.showsPhonePanels = true
    session.beginPendingPlacement(kind: .house, at: TileCoordinate(x: 3, y: 4))
    #expect(session.isPlacementPending)
    session.noteBannerEvents(in: [.orderOffered(order: 1, issuer: .crown)])
    #expect(session.banner?.title == "The Crown orders 54 planks")
}
