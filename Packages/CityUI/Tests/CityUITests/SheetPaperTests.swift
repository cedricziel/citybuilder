#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / Parchment panels, the half-height sheets of a phone.

/// The colour near the upper left corner of `view`, where neither sheet draws anything, in a
/// dark window: the parchment is light whatever the system appearance.
@MainActor
private func ground(of view: some View, idiom: HUDIdiom, name: String) throws -> NSColor {
    let host = NSHostingView(rootView: AnyView(view.environment(\.hudSheetIdiom, idiom)))
    host.frame = CGRect(x: 0, y: 0, width: 375, height: 420)
    host.appearance = NSAppearance(named: .darkAqua)
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    keepShot(host, name)
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    return try #require(bitmap.colorAt(x: 3, y: 3)?.usingColorSpace(.sRGB))
}

/// Compared with paper drawn the same way, so that the bitmap's colour space cancels out.
@MainActor
private func isPaper(_ colour: NSColor) throws -> Bool {
    let paper = try ground(of: Parchment.paper, idiom: .phone, name: "paper")
    return colour.alphaComponent > 0.99
        && abs(colour.redComponent - paper.redComponent) < 0.02
        && abs(colour.greenComponent - paper.greenComponent) < 0.02
        && abs(colour.blueComponent - paper.blueComponent) < 0.02
}

@MainActor
@Test("scenario: research stands on parchment on a phone", .closesWindows, arguments: [HUDIdiom.phone, .pad])
func researchSheetPaper(idiom: HUDIdiom) throws {
    let panel = ResearchPanelView(model: ResearchPanelModel(world: World.newGame()), choose: { _ in }, dismiss: {})
    let colour = try ground(of: panel, idiom: idiom, name: "research-\(idiom)")
    #expect(try isPaper(colour) == (idiom == .phone), "\(colour)")
}

@MainActor
@Test("scenario: the order board stands on parchment on a phone", .closesWindows, arguments: [HUDIdiom.phone, .pad])
func ordersSheetPaper(idiom: HUDIdiom) throws {
    let session = boardSession([order(1), order(2, issuer: .rival(1), good: .food)])
    session.toggleOrdersBoard()
    let colour = try ground(of: OrdersBoardSheet(session: session), idiom: idiom, name: "orders-\(idiom)")
    #expect(try isPaper(colour) == (idiom == .phone), "\(colour)")
}

/// A season with three digits in every figure.
private func planksYear() -> StatisticsModel {
    var flow = GoodFlow()
    flow.made = 128
    flow.usedByProduction = 196
    flow.sold = 240
    flow.bought = 120
    flow.stored = 360
    var record = SeasonStatistics()
    record.storeCapacity = 400
    record.goods = [.planks: flow]
    return StatisticsModel(seasons: [record], calendar: CalendarState(startYear: 1200, isActive: true))
}

/// The statistics sheet is parchment on every device, unlike the two above.
@MainActor
@Test("scenario: a good's statistics page stands on parchment", .closesWindows, arguments: [HUDIdiom.phone, .pad])
func statisticsGoodPagePaper(idiom: HUDIdiom) throws {
    let page = StatisticsGoodScreen(model: planksYear(), good: .planks)
    let colour = try ground(of: page, idiom: idiom, name: "statistics-good-\(idiom)")
    #expect(try isPaper(colour), "\(colour)")
}

@MainActor
@Test("scenario: a good's statistics page keeps its margins on a small phone", arguments: Language.shipped)
func statisticsGoodPageFits(language: Language) {
    // 375 points, less the page's padding on both sides.
    let room: CGFloat = 375 - 32
    Language.$scoped.withValue(language) {
        let page = StatisticsGoodDetailView(model: planksYear(), good: .planks)
        let width = NSHostingController(rootView: page).sizeThatFits(in: CGSize(width: room, height: 2000)).width
        #expect(width <= room)
    }
}
#endif
