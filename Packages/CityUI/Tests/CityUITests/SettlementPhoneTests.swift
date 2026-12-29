#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: the offer and the goal card's line on a small iPhone, the whole HUD
// around them.

private final class Screen {
    var parts: [CalloutPart: CGRect] = [:]
    var offer = CGRect.zero
    var goal = CGRect.zero
    var rail = CGRect.zero
}

/// A view of its own, so the HUD is drawn again once it has measured the bar.
private struct HUDLayer: View {
    let session: GameSession
    let layout: HUDLayout
    let phone: CalloutPhone

    var body: some View {
        CityRootView(session: session, pauseMenu: nil)
            .hudLayer(
                layout: layout, hudWidth: phone.size.width - phone.side * 2 - layout.margin * 2, worldViewSize: phone.size,
                insets: EdgeInsets(top: phone.top, leading: phone.side, bottom: phone.bottom, trailing: phone.side)
            )
            .padding(layout.margin)
    }
}

/// The offer's card, while a selection has one, under the HUD, as the root view stacks them.
@MainActor
private func show(_ session: GameSession, on phone: CalloutPhone) -> (Screen, NSWindow) {
    let record = Screen()
    let layout = HUDLayout.make(size: phone.size, idiom: .phone)
    let safe = CGSize(width: phone.size.width - phone.side * 2, height: phone.size.height - phone.top - phone.bottom)
    let root = CityRootView(session: session, pauseMenu: nil)
    let view = ZStack(alignment: .top) {
        if session.isBuildingCardOpen {
            InspectorCalloutView(
                session: session, viewModel: session.inspector, tile: session.cardTile ?? TileCoordinate(x: 0, y: 0),
                layout: session.hudLayout(layout, showsBoard: false), showsMinimap: root.showsCornerMinimap,
                isExpanded: .constant(false)
            )
        }
        HUDLayer(session: session, layout: layout, phone: phone)
    }
    .overlayPreferenceValue(CalloutPartsKey.self) { anchors in
        GeometryReader { proxy in
            let parts = anchors.mapValues { proxy[$0] }
            Color.clear.allowsHitTesting(false).onChange(of: parts, initial: true) { record.parts = parts }
        }
    }
    .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
        GeometryReader { proxy in
            let frame = anchor.map { proxy[$0] } ?? .zero
            Color.clear.allowsHitTesting(false).onChange(of: frame, initial: true) { record.offer = frame }
        }
    }
    .overlayPreferenceValue(GuideCardBounds.self) { anchor in
        GeometryReader { proxy in
            let frame = anchor.map { proxy[$0] } ?? .zero
            Color.clear.allowsHitTesting(false).onChange(of: frame, initial: true) { record.goal = frame }
        }
    }
    .onPreferenceChange(HUDFocusSectionFramesKey.self) { record.rail = $0[.buildRail] ?? .zero }
    .environment(\.calloutTouchMinimum, 44)
    .scrollIndicators(.never)
    .frame(width: safe.width, height: safe.height)
    let host = NSHostingView(rootView: AnyView(view))
    host.frame = CGRect(origin: .zero, size: phone.size)
    host.additionalSafeAreaInsets = phone.insets
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    // Clicks reach only a window that is in the window list: far off every screen, and behind.
    window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
    window.orderBack(nil)
    var before: [CGRect] = []
    for turn in 0 ..< 60 {
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
        let now = [record.offer, record.goal]
        if turn > 6, now == before { break }
        before = now
    }
    keepShot(host, "phone-\(phone.name)-\(record.offer == .zero ? "goal" : "offer")-\(Language.current.rawValue)")
    return (record, window)
}

/// The town can pay, and the goal card is open with its line, on an iPhone of `phone`'s size.
@MainActor
private func readyTown(on phone: CalloutPhone) throws -> SettlingGame {
    let game = try SettlingGame()
    game.session.tickTimer?.invalidate()
    game.session.adopt(HUDLayout.make(size: phone.size, idiom: .phone))
    game.knowsTheBasics()
    game.session.hud.expandFirstSteps()
    return game
}

/// A tap on the island, which folds the goal card.
@MainActor
private func openOffer(_ game: SettlingGame) throws {
    try game.tap(game.first)
    game.session.cameraGlide = nil
}

/// The iPhone shows one panel at a time: the open goal card and the offer take turns, and beside
/// the offer the goal card is its capsule.
@MainActor
@Test("scenario: everything fits a small iPhone", .closesWindows, arguments: Language.shipped)
func scenarioEverythingFitsASmallIPhone(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let phone = CalloutPhone.all[0]
        let game = try readyTown(on: phone)
        let height = phone.size.height - phone.top

        let (open, first) = show(game.session, on: phone)
        first.close()
        let bar = game.session.hud.bottomControlsHeight
        #expect(bar > 0)
        #expect(open.goal.height > 0 && open.goal.maxY <= height - bar, "goal \(open.goal), \(bar)")
        let foot = try #require(open.parts[.line("foot")], "no line")
        #expect(open.goal.insetBy(dx: -0.5, dy: -0.5).contains(foot), "\(foot) in \(open.goal)")
        #expect(foot.height >= 44, "\(foot)")

        try openOffer(game)
        let (screen, window) = show(game.session, on: phone)
        defer { window.close() }
        #expect(screen.goal == .zero, "\(screen.goal)")
        #expect(screen.offer.height > 0 && screen.offer.maxY <= height - bar, "\(screen.offer), \(bar)")
        for (part, frame) in screen.parts {
            #expect(screen.offer.insetBy(dx: -0.5, dy: -6.5).contains(frame), "\(part): \(frame) in \(screen.offer)")
        }
        let button = try #require(screen.parts[.action], "no button")
        let close = try #require(screen.parts[.line("close")], "no close")
        #expect(button.height >= 44 && close.height >= 44, "\(button) \(close)")

        // Nothing covers the button, the close button or the capsule over the card.
        try click(CGPoint(x: button.midX, y: button.midY + phone.top), in: window)
        #expect(game.orders(.settleIsland(game.first)) == 1, "the tap on the button did not arrive")
        try click(CGPoint(x: close.midX, y: close.midY + phone.top), in: window)
        #expect(game.session.selectedTile == nil, "the tap on the close button did not arrive")

        try openOffer(game)
        let (again, second) = show(game.session, on: phone)
        defer { second.close() }
        let layout = HUDLayout.make(size: phone.size, idiom: .phone)
        let minimap = MinimapLayout.frame(
            in: phone.size, insets: EdgeInsets(top: phone.top, leading: 0, bottom: 0, trailing: 0), layout: layout
        )
        // The capsule stands under the minimap, clear of the card.
        let capsule = CGPoint(x: phone.size.width - layout.margin - 40, y: minimap.maxY + 30)
        #expect(again.offer.minY + phone.top >= capsule.y + 22, "\(again.offer) under the capsule at \(capsule)")
        try click(capsule, in: second)
        #expect(game.session.hud.isFirstStepsExpanded, "the tap on the capsule did not arrive")
    }
}

@MainActor
@Test("scenario: the button on an iPhone SE on its side", .closesWindows, arguments: Language.shipped)
func scenarioTheButtonOnAnIPhoneSEOnItsSide(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let phone = CalloutPhone.all[3]
        let game = try readyTown(on: phone)
        try openOffer(game)
        let (screen, window) = show(game.session, on: phone)
        defer { window.close() }
        let button = try #require(screen.parts[.action], "no button")
        let margin = HUDLayout.make(size: phone.size, idiom: .phone).margin

        // No room for both: the goal card and its capsule make way.
        #expect(screen.goal == .zero, "\(screen.goal)")
        #expect(screen.offer.insetBy(dx: -0.5, dy: -0.5).contains(button), "\(button) in \(screen.offer)")
        #expect(screen.offer.minY >= margin + 44, "\(screen.offer) under the top row")
        // On its side the bar is the rail on the left.
        #expect(screen.rail.width > 0 && !screen.offer.intersects(screen.rail), "\(screen.offer), rail \(screen.rail)")
        #expect(screen.offer.maxY <= phone.size.height, "\(screen.offer) off the screen")
        #expect(button.height >= 44)
        try click(CGPoint(x: button.midX, y: button.midY), in: window)
        #expect(game.orders(.settleIsland(game.first)) == 1, "the tap did not arrive")
    }
}
#endif
