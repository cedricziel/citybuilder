import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The iPad's and the Mac's top bar. Spec: `platform-shells` / Top bar on iPad and Mac.

/// iPad mini and 11-inch in portrait, and the 11-inch in landscape.
private let pads = [CGSize(width: 744, height: 1133), CGSize(width: 834, height: 1210), CGSize(width: 1210, height: 834)]
private struct Town {
    let money: Int64
    let island: String
}

private let towns = [
    Town(money: 1000, island: "Markgrund"), Town(money: 999_800, island: "Markgrund"),
    Town(money: 999_800, island: "Neu-Schwarzenberg-Hinterland")
]

#if canImport(AppKit)
/// A new game whose pill names `island`.
@MainActor
private func padSession(island: String) -> GameSession {
    let world = World.newGame(layout: .archipelago, seed: 0)
    let session = GameSession(world: world)
    session.hud.apply(world.snapshot())
    session.hud.currentIsland = IslandSummary(
        id: 1, name: island, bounds: TileBoundingBox(minX: 0, minY: 0, maxX: 4, maxY: 4), stockpile: [:], capacity: [:]
    )
    return session
}

/// The bar with the real pill and menu row, as SwiftUI sizes it at the HUD's width.
@MainActor
private func barSize(
    _ screen: CGSize, town: Town, language: Language, idiom: HUDIdiom = .pad
) -> (size: CGSize, width: CGFloat) {
    Language.$scoped.withValue(language) {
        let session = padSession(island: town.island)
        session.hud.money = town.money
        let layout = HUDLayout.make(size: screen, idiom: idiom)
        let root = CityRootView(session: session, pauseMenu: nil, settings: { EmptyView() })
        let bar = UnfoldedTopBar(
            idiom: idiom, pill: StatusPillView(hud: session.hud, session: session, layout: layout) {},
            menus: root.menuButtons(layout: layout)
        )
        let width = screen.width - layout.margin * 2 - layout.railInset
        let size = NSHostingController(rootView: bar).sizeThatFits(in: CGSize(width: width, height: 400))
        return (size, width)
    }
}

@Test("scenario: the orders chip stays on one line and the menus on screen", arguments: pads, towns.indices)
@MainActor
private func topBarFits(screen: CGSize, town: Int) {
    let row = HUDLayout.make(size: screen, idiom: .pad).controlHeight
    for language in Language.shipped {
        let bar = barSize(screen, town: towns[town], language: language)
        #expect(bar.size.width <= bar.width, "\(language): \(bar.size.width) in \(bar.width)")
        #expect(bar.size.height <= row, "\(language): \(bar.size.height) high")
    }
}

/// A width that changes with the sun moves a full bar between one and two rows.
@Test("scenario: the pill is as wide by night as by day")
@MainActor
private func pillKeepsItsWidthAllDay() {
    let world = World.newGame(layout: .archipelago, seed: 0)
    let session = GameSession(world: world)
    session.hud.apply(world.snapshot())
    let layout = HUDLayout.make(size: pads[1], idiom: .pad)
    let widths = [TimeOfDay.Phase.night, .dawn, .day, .dusk].map { phase in
        session.hud.timeOfDaySymbol = HUDViewModel.symbol(for: phase)
        let pill = NSHostingController(rootView: StatusPillView(hud: session.hud, session: session, layout: layout) {})
        return [0, 10000].map { pill.sizeThatFits(in: CGSize(width: $0, height: 400)).width }
    }
    #expect(Set(widths).count == 1, "night, dawn, day, dusk: \(widths)")
}

/// The pill alone, as an 11-inch iPad's bar proposes it.
@MainActor
private func pillWidths(date: String, island: String, population: UInt64, offered: (CGFloat) -> [CGFloat]) -> [CGFloat] {
    let session = padSession(island: island)
    session.hud.dateText = date
    session.hud.population = population
    let layout = HUDLayout.make(size: pads[1], idiom: .pad)
    let pill = NSHostingController(rootView: StatusPillView(hud: session.hud, session: session, layout: layout) {})
    let ideal = pill.sizeThatFits(in: CGSize(width: 10000, height: 400)).width
    return [ideal] + offered(ideal).map { pill.sizeThatFits(in: CGSize(width: $0, height: 400)).width }
}

/// A part that truncates at the pill's own width leaves the pill narrower than it asked to be.
@Test("scenario: the date keeps its words where the pill has room", arguments: ["Markgrund", "Au"])
@MainActor
private func dateIsWholeAtTheIdealWidth(island: String) {
    for language in Language.shipped {
        Language.$scoped.withValue(language) {
            let widths = pillWidths(date: "Herbst 1200", island: island, population: 0) { [$0] }
            #expect(widths[1] == widths[0], "\(language): \(widths)")
        }
    }
}

/// A row squeezes what can shrink, even at its own ideal width, so the speed
/// labels would turn into dots.
@Test("scenario: the speed labels are never shortened", arguments: [HUDIdiom.pad, .mac])
@MainActor
private func speedLabelsStayWhole(idiom: HUDIdiom) {
    let session = padSession(island: "Au")
    let layout = HUDLayout.make(size: pads[1], idiom: idiom)
    let control = NSHostingController(rootView: SpeedControlView(session: session, layout: layout) {})
    let widths = [0, 10000].map { control.sizeThatFits(in: CGSize(width: $0, height: 400)).width }
    #expect(widths[0] == widths[1], "\(widths)")
}

@Test("scenario: the smallest pill still holds the whole population")
@MainActor
private func populationFigureNeverShrinks() {
    let one = pillWidths(date: "Herbst 1200", island: "Markgrund", population: 8) { _ in [0] }[1]
    let five = pillWidths(date: "Herbst 1200", island: "Markgrund", population: 88888) { _ in [0] }[1]
    #expect(five - one >= 24, "one digit \(one), five digits \(five)")
}
#endif

#if canImport(AppKit)
/// The narrowest window, one as wide as the report's and a wide one.
@Test("scenario: the mac orders entry stays on one line", arguments: [900.0, 1200, 1440], towns.indices)
@MainActor
private func macTopBarFits(windowWidth: Double, town: Int) {
    for language in Language.shipped {
        let bar = barSize(CGSize(width: windowWidth, height: 842), town: towns[town], language: language, idiom: .mac)
        #expect(bar.size.width <= bar.width, "\(language): \(bar.size.width) in \(bar.width)")
        #expect(bar.size.height <= 60, "\(language): \(bar.size.height) high")
    }
}
#endif

// MARK: - Where the two go

private let menus = CGSize(width: 300, height: 36)

/// A pill 500 wide that shrinks to 350.
private func pill(_ offered: CGFloat?) -> CGSize {
    CGSize(width: offered.map { min(500, max(350, $0)) } ?? 500, height: 50)
}

@Test("the pill stays centred while the menus leave room")
private func pillCentred() {
    let frames = WideTopBar.frames(width: 1200, menus: menus, pill: pill)
    #expect(frames.pill == CGRect(x: 350, y: 0, width: 500, height: 50))
    #expect(frames.menus == CGRect(x: 900, y: 0, width: 300, height: 36))
}

@Test("without room in the middle the pill moves left at full width")
private func pillMovesLeft() {
    let frames = WideTopBar.frames(width: 900, menus: menus, pill: pill)
    #expect(frames.pill == CGRect(x: 92, y: 0, width: 500, height: 50))
    #expect(frames.menus.maxX == 900)
}

@Test("only then does the pill shrink")
private func pillShrinks() {
    let frames = WideTopBar.frames(width: 700, menus: menus, pill: pill)
    #expect(frames.pill == CGRect(x: 0, y: 0, width: 392, height: 50))
    #expect(frames.menus.minX - frames.pill.maxX == WideTopBar.spacing)
}

@Test("where the smallest pill cannot sit beside them the menus take a second row")
private func menusDrop() {
    let frames = WideTopBar.frames(width: 620, menus: menus, pill: pill)
    #expect(frames.pill == CGRect(x: 60, y: 0, width: 500, height: 50))
    #expect(frames.menus == CGRect(x: 320, y: 58, width: 300, height: 36))
}

#if canImport(AppKit)
@MainActor
struct LegibleOrHiddenTests {
    private func width(of text: String, offered: CGFloat) -> CGFloat {
        let view = LegibleOrHidden(minimumWidth: 40) { Text(verbatim: text).lineLimit(1) }
        return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: offered, height: 100)).width
    }

    @Test func aSliverIsHidden() {
        #expect(width(of: "Markgrund", offered: 12) == 0)
    }

    @Test func aReadableWidthTruncates() {
        let shown = width(of: "Neu-Schwarzenberg-Hinterland", offered: 60)
        #expect(shown > 0 && shown <= 60)
    }

    @Test func aShortNameStaysWhereItFits() {
        #expect(width(of: "Au", offered: 30) > 0)
    }
}
#endif
