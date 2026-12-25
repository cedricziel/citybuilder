import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / Messages while the market sheet is open, What closes the market
// (openspec/changes/open-market-sheet, design D8).

/// The market open on an iPhone.
@MainActor
private func openPhoneMarket(
    _ change: (inout World, EntityID) -> Void = { _, _ in }
) throws -> (GameSession, EntityID) {
    let (session, center) = try marketSession(change)
    session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
    session.openMarket()
    return (session, center)
}

private let offer = SessionBanner(title: "An order", description: "Bring 20 wood")
private let fire = SessionBanner(title: "Fire!", description: "A house burns")

@MainActor
@Test("scenario: An order offer waits")
func anOrdinaryBannerWaitsForTheSheet() throws {
    let (session, _) = try openPhoneMarket()
    session.show(expiringAt: session.world.tickCount + 500, offer)
    session.step()
    #expect(session.banner == nil)
    #expect(session.marketBanner == nil)
    session.closeMarket()
    #expect(session.banner == offer)
}

@MainActor
@Test("An offer that lapses behind the sheet never shows")
func aLapsedBannerNeverShows() throws {
    let (session, _) = try openPhoneMarket()
    session.show(expiringAt: session.world.tickCount + 3, offer)
    for _ in 0 ..< 5 {
        session.step()
    }
    session.closeMarket()
    #expect(session.banner == nil)
}

@MainActor
@Test("A banner showing as the sheet opens waits and comes back")
func aShownBannerComesBack() throws {
    let (session, _) = try marketSession()
    session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
    session.show(offer)
    #expect(session.banner == offer)
    session.openMarket()
    #expect(session.banner == nil)
    session.closeMarket()
    #expect(session.banner == offer)
}

@MainActor
@Test("scenario: Fire shows at once")
func anUrgentBannerShowsInTheSheet() throws {
    let (session, _) = try openPhoneMarket()
    session.show(offer)
    session.show(fire, isUrgent: true)
    #expect(session.marketBanner == fire)
    for _ in 0 ..< Int(GameSession.bannerTicks) {
        session.step()
    }
    #expect(session.marketBanner == nil, "for its usual time")
    for _ in 0 ..< Int(GameSession.bannerGapTicks) + 2 {
        session.step()
    }
    #expect(session.banner == nil, "the offer still waits")
}

@MainActor
@Test("A fire already burning stays in the sheet that opens over it")
func anUrgentBannerStaysAsTheSheetOpens() throws {
    let (session, _) = try marketSession()
    session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
    session.show(fire, isUrgent: true)
    session.openMarket()
    #expect(session.marketBanner == fire)
}

@MainActor
@Test("A fire up as the sheet opens keeps its time through every opening and closing")
func anUrgentBannerKeepsItsTime() throws {
    let (session, _) = try marketSession()
    session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
    session.show(fire, isUrgent: true)
    let hides = try #require(session.bannerState).hidesAtTick
    for _ in 0 ..< 3 {
        session.openMarket()
        session.step()
        #expect(session.marketBanner == fire)
        session.closeMarket()
        session.step()
        #expect(session.banner == fire)
    }
    #expect(session.bannerState?.hidesAtTick == hides)
    #expect(session.bannerQueue.isEmpty)
}

/// What stops the game while the market is open.
enum Stop: CaseIterable, Sendable {
    case deficit, chapterCard, winSheet, pauseMenu, gameOver, burning, gone, selectionLost

    @MainActor
    func happen(in session: GameSession, at center: EntityID) {
        switch self {
        case .deficit: session.showDeficitHint()
        case .chapterCard: session.chapterCard = .intro
        case .winSheet: session.isWinSheetPresented = true
        case .pauseMenu: session.isPaused = true
        case .gameOver:
            session.world.economy.gameOver = true
            session.step()
        case .burning:
            session.world.buildings[center]?.state = .burning
            session.step()
        case .gone:
            session.world.buildings[center] = nil
            session.step()
        case .selectionLost: session.selectedTile = nil
        }
    }
}

@MainActor
@Test("scenario: What closes the market", arguments: Stop.allCases)
func whatClosesTheMarket(stop: Stop) throws {
    let (session, center) = try openPhoneMarket()
    session.step()
    #expect(session.marketVisit != nil)
    stop.happen(in: session, at: center)
    #expect(session.marketVisit == nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: Bankrupt while trading")
func bankruptcyClosesTheMarket() throws {
    let (session, center) = try openPhoneMarket()
    Stop.gameOver.happen(in: session, at: center)
    #expect(session.marketVisit == nil)
    #expect(session.banner == GameSession.gameOverBanner)
    session.openMarket()
    #expect(session.marketVisit == nil, "nothing can be traded")
}

@MainActor
@Test("scenario: A deficit card")
func theDeficitCardClosesTheMarket() throws {
    let (session, center) = try openPhoneMarket()
    Stop.deficit.happen(in: session, at: center)
    #expect(session.marketVisit == nil)
    #expect(session.heldCard != nil && session.heldCard == session.deficitHint)
}

@MainActor
@Test("The market does not open over what stops the game")
func theMarketDoesNotOpenOverACard() throws {
    let (session, _) = try marketSession()
    session.showDeficitHint()
    session.openMarket()
    #expect(session.marketVisit == nil)
}
