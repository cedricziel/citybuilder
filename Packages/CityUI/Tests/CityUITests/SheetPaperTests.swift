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
#endif
