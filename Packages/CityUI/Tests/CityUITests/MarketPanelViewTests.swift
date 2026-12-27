#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / The market panel on iPad and Mac (openspec/changes/open-market-sheet, design D9).

/// The selection's card, or the panel in its place, hosted in a window of `size`.
@MainActor
private func cardHost(
    _ session: GameSession, idiom: HUDIdiom, size: CGSize, typeSize: DynamicTypeSize = .large
) -> TargetHost {
    let layout = HUDLayout.make(size: size, idiom: idiom)
    session.adopt(layout)
    let card = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: session.selectedTile ?? TileCoordinate(x: 0, y: 0),
        layout: layout, showsMinimap: false, isExpanded: .constant(false)
    )
    return TargetHost(card.dynamicTypeSize(typeSize), size: size)
}

private let padSize = CGSize(width: 820, height: 1180)

/// An iPad with the town center's card settled, then its market open.
@MainActor
private func openedPanel(
    idiom: HUDIdiom = .pad, size: CGSize = padSize, typeSize: DynamicTypeSize = .large
) throws -> (GameSession, TargetHost) {
    let (session, _) = try marketSession()
    let host = cardHost(session, idiom: idiom, size: size, typeSize: typeSize)
    _ = host.frames()
    #expect(abs(host.record.card.width - InspectorCalloutLayout.width(for: idiom)) < 1, "the card first")
    session.openMarket()
    _ = host.frames()
    return (session, host)
}

@MainActor
@Test("The panel takes the card's place at 350 points, inside the window", .closesWindows, arguments: [
    (HUDIdiom.pad, padSize), (.pad, CGSize(width: 1180, height: 820)), (.mac, CGSize(width: 900, height: 600))
])
func thePanelTakesTheCardsPlace(idiom: HUDIdiom, size: CGSize) throws {
    let (session, host) = try openedPanel(idiom: idiom, size: size)
    let panel = host.record.card
    #expect(abs(panel.width - 350) < 1)
    #expect(CGRect(origin: .zero, size: size).contains(panel))
    for target in [MarketTarget.done, .row(.wood), .otherGoods] {
        let frame = try #require(host.record.frames[target], "no \(target)")
        #expect(frame.width >= 44 && frame.height >= 44, "\(target) is \(frame.size)")
    }
    session.closeMarket()
    _ = host.frames()
    #expect(abs(host.record.card.width - InspectorCalloutLayout.width) < 1, "back to the card")
}

@MainActor
@Test("At the largest text the open panel starts higher than at the normal size", .closesWindows)
func theLargestTextPanelStartsHigher() throws {
    let (_, regular) = try openedPanel()
    let (_, large) = try openedPanel(typeSize: .accessibility5)
    #expect(large.record.card.minY < regular.record.card.minY, "\(large.record.card) \(regular.record.card)")
}

@MainActor
@Test("The panel's top edge does not move while it is open", .closesWindows)
func theTopEdgeStays() throws {
    let (session, host) = try openedPanel()
    let opened = host.record.card
    session.toggleMarketGood(.wood)
    _ = host.frames()
    #expect(abs(host.record.card.minY - opened.minY) < 0.5)
    #expect(host.record.card.height > opened.height, "the open good grows it downwards")
    session.world.camera.centerX += 3
    session.hud.messageBanner = SessionBannerFrame(
        frame: CGRect(x: 0, y: opened.minY + 200, width: padSize.width, height: 90), isAlongBottom: true
    )
    _ = host.frames()
    #expect(abs(host.record.card.minY - opened.minY) < 0.5)
    #expect(abs(host.record.card.minX - opened.minX) < 0.5)
    #expect(host.record.card.maxY <= opened.minY + 200, "shorter, over the banner")
}

@MainActor
@Test("scenario: A banner from the top lies over the market's panel", .closesWindows)
func aTopBannerLiesOverThePanel() throws {
    let (session, host) = try openedPanel()
    let opened = host.record.card
    let rows = host.record.frames
    session.hud.messageBanner = SessionBannerFrame(
        frame: CGRect(x: 0, y: opened.minY - 20, width: padSize.width, height: 60), isAlongBottom: false
    )
    _ = host.frames()
    #expect(host.record.card == opened)
    #expect(host.record.frames == rows)
}

@MainActor
@Test("On Apple TV the panel stands 820 points wide at the right edge, whatever the card's side", .closesWindows)
func theTelevisionPanelStandsAtTheRightEdge() throws {
    let size = CGSize(width: 1920, height: 1080)
    let (session, host) = try openedPanel(idiom: .tv, size: size)
    let beside = host.record.card
    #expect(beside.maxX < size.width - FirstStepsCardView.width, "clear of the First steps card")
    session.hideFirstSteps()
    session.closeMarket()
    _ = host.frames()
    session.openMarket()
    _ = host.frames()
    let panel = host.record.card
    let margin = HUDLayout.make(size: size, idiom: .tv).margin
    #expect(abs(panel.width - 820) < 1)
    #expect(abs(panel.maxX - (size.width - margin)) < 1)
    #expect(panel.minY >= InspectorCalloutLayout.topBarBottom(topInset: 0, layout: HUDLayout.make(size: size, idiom: .tv)) - 1)
    #expect(CGRect(origin: .zero, size: size).contains(panel))
    session.toggleMarketGood(.wood)
    _ = host.frames()
    #expect(abs(host.record.card.minY - panel.minY) < 0.5)
    session.closeMarket()
    _ = host.frames()
    #expect(abs(host.record.card.width - InspectorCalloutLayout.width(for: .tv)) < 1, "back to the card")
}

private let area = CGRect(x: 16, y: 80, width: 788, height: 1000)

@Test("The panel opens at the card's top, or higher where the card sits low")
func thePanelsOrigin() {
    func origin(cardY: CGFloat, in area: CGRect = area) -> CGPoint {
        InspectorCalloutLayout.marketPanelOrigin(
            card: CGRect(x: 100, y: cardY, width: 220, height: 200), side: .trailing, width: 350, area: area
        )
    }
    #expect(origin(cardY: 200) == CGPoint(x: 100, y: 200))
    #expect(origin(cardY: 900) == CGPoint(x: 100, y: area.maxY - InspectorCalloutLayout.marketPanelMinHeight))
    let short = CGRect(x: 16, y: 80, width: 788, height: 300)
    #expect(origin(cardY: 200, in: short) == CGPoint(x: 100, y: 80))
}

@MainActor
@Test("At accessibility text sizes the panel takes the free area's whole height")
func theLargestTextGetsTheWholeHeight() {
    let origin = InspectorCalloutLayout.marketPanelOrigin(
        card: CGRect(x: 100, y: 600, width: 220, height: 200), side: .trailing, width: 350, area: area, tall: true
    )
    #expect(origin == CGPoint(x: 100, y: area.minY))
}

@Test("A panel left of its building keeps the card's right edge, and stays in the free area")
func thePanelsSide() {
    func x(cardX: CGFloat, side: InspectorCalloutLayout.Side) -> CGFloat {
        InspectorCalloutLayout.marketPanelOrigin(
            card: CGRect(x: cardX, y: 200, width: 220, height: 200), side: side, width: 350, area: area
        ).x
    }
    #expect(x(cardX: 400, side: .leading) == 270)
    #expect(x(cardX: 700, side: .trailing) == area.maxX - 350)
    #expect(x(cardX: 20, side: .leading) == area.minX)
}

@Test("On Apple TV the panel opens at the top right, wherever the card was")
func theTelevisionPanelsOrigin() {
    let card = CGRect(x: 100, y: 900, width: 520, height: 200)
    let origin = InspectorCalloutLayout.marketPanelOrigin(card: card, side: .leading, width: 500, area: area, idiom: .tv)
    #expect(origin == CGPoint(x: area.maxX - 500, y: area.minY))
}
#endif
