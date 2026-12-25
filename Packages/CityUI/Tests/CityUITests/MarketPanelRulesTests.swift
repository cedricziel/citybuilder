import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / The market panel on iPad and Mac (openspec/changes/open-market-sheet,
// design D8, D9).

/// The market open beside the map, on an iPad.
@MainActor
private func openPanel() throws -> (GameSession, TileCoordinate) {
    let (session, _) = try marketSession()
    session.adopt(HUDLayout.make(size: CGSize(width: 820, height: 1180), idiom: .pad))
    let center = try #require(session.selectedTile)
    session.openMarket()
    #expect(session.marketVisit != nil)
    return (session, center)
}

@MainActor
@Test("scenario: Esc steps back once")
func escapeClosesOnlyTheMarketFirst() throws {
    let (session, center) = try openPanel()
    var state = StepBackState()
    CityRootView.stepBack(session: session, state: &state)
    #expect(session.marketVisit == nil)
    #expect(session.selectedTile == center)
    CityRootView.stepBack(session: session, state: &state)
    #expect(session.selectedTile == nil)
    #expect(!session.isPaused)
}

@MainActor
@Test("scenario: A tap on a house beside the panel")
func aTapOnAHouseSelectsItAndNothingElse() throws {
    let (session, _) = try openPanel()
    let house = TileCoordinate(x: 0, y: 0)
    placeOperational(.house, at: house, in: &session.world)
    let waiting = session.world.pendingCommands
    session.handleTap(at: house)
    #expect(session.marketVisit == nil)
    #expect(session.selectedTile == house)
    #expect(session.world.pendingCommands == waiting)
}

@MainActor
@Test("scenario: A map tap closes the town market")
func aMapTapClosesTheMarketWhereverItLands() throws {
    let (session, center) = try openPanel()
    let road = TileCoordinate(x: center.x - 1, y: center.y)
    let grass = TileCoordinate(x: 0, y: 0)
    let waiting = session.world.pendingCommands
    for tile in [grass, road, center] {
        session.selectedTile = center
        session.openMarket()
        session.handleTap(at: tile)
        #expect(session.marketVisit == nil, "tap on \(tile)")
        #expect(session.selectedTile == tile)
    }
    #expect(session.world.pendingCommands == waiting)
}

/// The card and its panel are hidden while a tool is armed or a route is drawn, so a market left
/// open there would come back by surprise.
@MainActor
@Test("Arming a tool closes the market", arguments: [BuildTool.place(.road), .place(.house), .demolish])
func armingAToolClosesTheMarket(_ tool: BuildTool) throws {
    let (session, center) = try openPanel()
    session.selectedTool = tool
    #expect(session.marketVisit == nil)
    session.selectedTool = .inspect
    #expect(session.marketVisit == nil)
    #expect(session.selectedTile == center)
}

@MainActor
@Test("Drawing a route closes the market")
func drawingARouteClosesTheMarket() throws {
    let (session, _) = try openPanel()
    session.beginRouteAuthoring()
    #expect(session.marketVisit == nil)
}

@MainActor
@Test("A narrowed window keeps the market open, as its sheet, and holds its messages")
func aResizedWindowKeepsTheMarket() throws {
    let (session, _) = try openPanel()
    let offer = SessionBanner(title: "An order", description: "Bring 20 wood")
    session.show(offer)
    #expect(session.banner == offer, "beside the panel")
    session.adopt(HUDLayout.make(size: CGSize(width: 390, height: 844), idiom: .pad))
    #expect(session.marketVisit != nil)
    #expect(session.banner == nil, "behind the sheet")
    session.adopt(HUDLayout.make(size: CGSize(width: 820, height: 1180), idiom: .pad))
    #expect(session.marketVisit != nil)
    #expect(session.banner == offer)
}

#if os(macOS)
@MainActor
@Test("The Mac's game commands keep working while the panel is open")
func theGameMenuKeepsWorking() throws {
    let (session, _) = try openPanel()
    let root = CityRootView(session: session)
    #expect(!root.isAnySheetPresented)
    for command in GameMenuCommand.allCases {
        #expect(command.isEnabled(hasSession: true, hasSheet: root.isAnySheetPresented), "\(command)")
    }
    GameMenuCommand.zoomIn.perform(on: session)
    #expect(session.marketVisit != nil)
    GameMenuCommand.togglePause.perform(on: session)
    #expect(session.isPaused)
    #expect(session.marketVisit == nil, "the pause menu takes its place")
}

@MainActor
@Test("An open sheet still counts as one")
func theSheetCountsAsASheet() throws {
    let (session, _) = try marketSession()
    session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
    session.openMarket()
    #expect(CityRootView(session: session).isAnySheetPresented)
}

#endif

/// platform-shells / The market on Apple TV.
@MainActor
@Test("With nothing wished for, the remote's focus starts on the first row")
func focusStartsOnTheFirstRow() throws {
    let (session, _) = try marketSession()
    session.openMarket()
    let visit = try #require(session.marketVisit)
    let market = try #require(session.townMarket)
    let first = try #require(visit.rows(in: market).first?.good)
    #expect(visit.firstFocus == .row(first))
}

@MainActor
@Test("scenario: Focus starts on Buy")
func focusStartsOnTheWantedBuy() throws {
    for balance in [Int64(1000), 0] {
        let (session, _) = try beerWishSession { world, _ in world.economy.balance = balance }
        session.openMarket()
        let visit = try #require(session.marketVisit)
        let market = try #require(session.townMarket)
        let first = try #require(visit.rows(in: market).first?.good)
        #expect(market.row(.beer)?.canBuy == (balance > 0))
        #expect(visit.firstFocus == (balance > 0 ? .buy : .row(first)))
    }
}
