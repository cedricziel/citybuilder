import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The iPad's and the Mac's top bar. Spec: `platform-shells` / Top bar on iPad and Mac.

/// iPad mini and 11-inch in portrait, and the 11-inch in landscape.
private let pads = [CGSize(width: 744, height: 1133), CGSize(width: 834, height: 1210), CGSize(width: 1210, height: 834)]
private struct Town: Sendable {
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

private struct BarParts<Pill: View, Menus: View> {
    let pill: Pill
    let menus: Menus
    let width: CGFloat
}

/// The HUD as each app builds it: the Mac's has no settings button in a game.
@MainActor
private func barRoot(_ session: GameSession, idiom: HUDIdiom) -> CityRootView {
    idiom == .mac
        ? CityRootView(session: session, pauseMenu: nil)
        : CityRootView(session: session, pauseMenu: nil, settings: { EmptyView() })
}

/// The real pill and menu row of a town, and the width the HUD gives them.
@MainActor
private func barParts(
    _ screen: CGSize, town: Town, idiom: HUDIdiom = .pad, date: String = "Herbst 1200",
    prepare: (GameSession) -> Void = { _ in }
) -> BarParts<some View, some View> {
    let session = padSession(island: town.island)
    prepare(session)
    session.hud.money = town.money
    session.hud.dateText = date
    let layout = HUDLayout.make(size: screen, idiom: idiom)
    let root = barRoot(session, idiom: idiom)
    return BarParts(
        pill: StatusPillView(hud: session.hud, session: session, layout: layout) {},
        menus: root.menuButtons(layout: layout), width: screen.width - layout.margin * 2 - layout.railInset
    )
}

/// The size a view takes when offered `width`.
@MainActor
private func size(_ view: some View, offered width: CGFloat) -> CGSize {
    NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 400))
}

/// The bar with those parts, as SwiftUI sizes it at the HUD's width.
@MainActor
private func barSize(
    _ screen: CGSize, town: Town, language: Language, idiom: HUDIdiom = .pad
) -> (size: CGSize, width: CGFloat) {
    Language.$scoped.withValue(language) {
        let parts = barParts(screen, town: town, idiom: idiom)
        let bar = UnfoldedTopBar(idiom: idiom, pill: parts.pill, menus: parts.menus)
        return (size(bar, offered: parts.width), parts.width)
    }
}

@MainActor
@Test("an ipad window just past the iphone's layout holds the whole bar", arguments: [500.0, 514, 572], Language.shipped)
private func narrowestPadBarFits(width: CGFloat, language: Language) {
    let bar = barSize(CGSize(width: width, height: 1000), town: towns[0], language: language)
    #expect(bar.size.width <= bar.width)
    #expect(bar.size.height <= HUDLayout.make(size: CGSize(width: width, height: 1000), idiom: .pad).controlHeight)
}

@MainActor
@Test("scenario: more keeps its face when the bar is short of room")
private func moreKeepsItsFace() {
    let root = barRoot(padSession(island: "Markgrund"), idiom: .pad)
    let more = root.moreMenu(HUDMenu.allCases)
    #expect(size(more, offered: 10) == size(more, offered: 400))
}

@MainActor
@Test("scenario: the orders chip stays on one line and the menus on screen", arguments: pads, towns.indices)
private func topBarFits(screen: CGSize, town: Int) {
    let row = HUDLayout.make(size: screen, idiom: .pad).controlHeight
    for language in Language.shipped {
        let bar = barSize(screen, town: towns[town], language: language)
        #expect(bar.size.width <= bar.width, "\(language): \(bar.size.width) in \(bar.width)")
        #expect(bar.size.height <= row, "\(language): \(bar.size.height) high")
    }
}

/// In an archipelago game the player has town centers on several islands from the start, so the ferry is
/// there before the first port. It folds after the statistics and the standings.
@Test("scenario: a 744 pt ipad holds the ferry after orders and before research", arguments: Language.shipped)
@MainActor
private func ferryOnTheSmallPad(language: Language) {
    let session = padSession(island: "Markgrund")
    let menus = CityRootView(session: session, pauseMenu: nil, settings: { EmptyView() }).hudMenus
    let leading: [HUDMenu] = [.orders, .goals, .routes, .research]
    #expect(menus.contains(.routes))
    #expect(menus.filter(leading.contains) == leading.filter(menus.contains))
    let bar = barSize(pads[0], town: towns[0], language: language)
    #expect(bar.size.width <= bar.width)
    #expect(bar.size.height <= HUDLayout.make(size: pads[0], idiom: .pad).controlHeight)
}

/// The pill and the menus where the bar puts them, and the width the whole pill asks for.
@Test("scenario: an ipad in portrait keeps season and year", arguments: [pads[0], pads[1]], [0, 1])
@MainActor
private func portraitKeepsTheDate(screen: CGSize, town: Int) {
    for language in Language.shipped {
        Language.$scoped.withValue(language) {
            let parts = barParts(screen, town: towns[town])
            let ideal = size(parts.pill, offered: 10000)
            let frames = WideTopBar.frames(width: parts.width) {
                size(parts.pill, offered: $0 ?? 10000)
            } menus: {
                size(parts.menus, offered: $0)
            }
            #expect(frames.pill.width == ideal.width, "\(language): \(frames.pill.width) of \(ideal.width)")
            #expect(frames.menus.minY == 0, "\(language): a second row")
        }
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

#if canImport(AppKit)
/// A long money figure, as in the report.
private let rich = Town(money: 1_000_287, island: "Markgrund")

/// The narrowest width the Mac's pill takes with `date`.
@MainActor
private func narrowestMacPill(date: String, town: Town) -> CGFloat {
    let pill = barParts(CGSize(width: 900, height: 842), town: town, idiom: .mac, date: date).pill
    return size(pill, offered: 0).width
}

@MainActor
private func dateWordsWidth(_ words: String) -> CGFloat {
    size(Text(verbatim: words).font(.system(size: 12, weight: .semibold)), offered: 10000).width
}

@Test("scenario: the mac's date keeps its words", arguments: [900.0, 1200, 1440], [rich, towns[2]])
@MainActor
private func macDateIsNeverCut(windowWidth: Double, town: Town) {
    for language in Language.shipped {
        Language.$scoped.withValue(language) {
            let date = language == .de ? "Frühling 1200" : "Spring 1200"
            // Squeezed as far as it goes, the pill still holds every letter of the date.
            let grown = narrowestMacPill(date: date, town: town) - narrowestMacPill(date: "1", town: town)
            #expect(grown >= dateWordsWidth(date) - dateWordsWidth("1") - 1, "\(language): \(grown)")
            // That pill stands beside the menus, in one row.
            // With First steps open its button is one more, which More takes at 900 points.
            let parts = barParts(
                CGSize(width: windowWidth, height: 842), town: town, idiom: .mac, date: date, prepare: finishFirstSteps
            )
            let beside = parts.width - size(parts.menus, offered: 10000).width - WideTopBar.spacing
            let narrowest = size(parts.pill, offered: 0).width
            #expect(narrowest <= beside, "\(language): \(narrowest) beside \(beside)")
        }
    }
}

/// The guide's menu button leaves once every step is met and no next goal follows.
@MainActor
private func finishFirstSteps(_ session: GameSession) {
    session.world.age = .modern
    session.isFirstStepsDone = true
    session.refreshFirstSteps()
}

/// The most the Mac's row holds: a ship brings the ferry, and a chapter its goals.
@MainActor
private func fillRow(_ session: GameSession) {
    let ship = Ship(
        id: EntityID(raw: 7), position: Fixed2D(x: Fixed(10), y: Fixed(10)), heading: .zero,
        routeID: nil, waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
    )
    session.world.ships[ship.id] = ship
    session.world.goals = [GoalState(goal: .treasury(1500))]
}

/// A Mac window's bar, its menus and the rows they can fold into.
@MainActor
private struct MacBar {
    let width: CGFloat
    let height: CGFloat
    let pillMin: CGFloat
    /// What More leaves the pill: all of it, or its smallest with room for the name.
    let pillKept: CGFloat
    let menus: [HUDMenu]
    let rows: [CGFloat]
    let frames: (pill: CGRect, menus: CGRect)

    init(window: Double, town: Town, date: String, guideDone: Bool = false) {
        let screen = CGSize(width: window, height: 842)
        let prepare = { (session: GameSession) in
            fillRow(session)
            if guideDone { finishFirstSteps(session) }
        }
        let parts = barParts(screen, town: town, idiom: .mac, date: date, prepare: prepare)
        let session = padSession(island: town.island)
        prepare(session)
        let root = barRoot(session, idiom: .mac)
        let layout = HUDLayout.make(size: screen, idiom: .mac)
        let menus = root.hudMenus
        self.menus = menus
        width = parts.width
        height = size(UnfoldedTopBar(idiom: .mac, pill: parts.pill, menus: parts.menus), offered: parts.width).height
        pillMin = size(parts.pill, offered: 0).width
        pillKept = min(size(parts.pill, offered: 10000).width, pillMin + StatusPillView.islandNameRoom)
        rows = (0 ... menus.count).map { size(root.menuRow(menus, showing: $0, layout: layout), offered: 10000).width }
        frames = WideTopBar.frames(width: parts.width, shrinksPillFirst: true) {
            size(parts.pill, offered: $0 ?? 10000)
        } menus: {
            size(parts.menus, offered: $0)
        }
    }
}

@Test("scenario: a 900 pt mac window keeps orders and the ferry in one row", arguments: Language.shipped)
@MainActor
private func narrowMacFolds(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let date = language == .de ? "Frühling 1200" : "Spring 1200"
        for town in [towns[0], rich, towns[2]] {
            let bar = MacBar(window: 900, town: town, date: date)
            #expect(bar.height <= 60, "\(bar.height) high")
            let beside = bar.width - bar.pillKept - WideTopBar.spacing
            let shown = try #require(bar.rows.lastIndex { $0 <= beside })
            #expect(shown < bar.menus.count, "nothing folded")
            #expect(bar.menus.prefix(shown).contains(.orders) && bar.menus.prefix(shown).contains(.routes))
            #expect(bar.frames.menus.width == bar.rows[shown], "folds only what the width demands")
            #expect(bar.frames.pill.maxX <= bar.frames.menus.minX)
        }
    }
}

/// Two bars that differ in the island's name alone look alike only where the name is left out.
@Test("scenario: a 900 pt mac window keeps the island's name", arguments: Language.shipped)
@MainActor
private func narrowMacKeepsTheName(language: Language) throws {
    let names = [("Au", "Io"), ("Neu-Schwarzenberg-Hinterland", "Ober-Schwarzenberg-Hinterland")]
    try Language.$scoped.withValue(language) {
        let date = language == .de ? "Frühling 1200" : "Spring 1200"
        for money: Int64 in [1000, 1_000_287] {
            for (one, other) in names {
                let bar = MacBar(window: 900, town: Town(money: money, island: one), date: date)
                let images = try [one, other].map { name in
                    try pillImage(Town(money: money, island: name), date: date, width: bar.frames.pill.width)
                }
                #expect(images[0] != images[1], "\(money) \(one): the name is left out")
            }
        }
    }
}

/// Two bars that differ in the name's last letter look alike where the name is cut.
@Test("scenario: a narrow mac window shows a long island name whole", arguments: Language.shipped, [900.0, 1000])
@MainActor
private func narrowMacShowsALongNameWhole(language: Language, window: Double) throws {
    let names = [("Eschenwerder", "Eschenwerdet"), ("Schafgarbenmoor", "Schafgarbenmoos")]
    try Language.$scoped.withValue(language) {
        let date = language == .de ? "Frühling 1200" : "Spring 1200"
        for money: Int64 in [1000, 999_800] {
            for (one, other) in names {
                let bar = MacBar(window: window, town: Town(money: money, island: one), date: date)
                let images = try [one, other].map { name in
                    try pillImage(Town(money: money, island: name), date: date, width: bar.frames.pill.width)
                }
                #expect(images[0] != images[1], "\(money) \(one): the name is cut")
            }
        }
    }
}

/// The Mac's pill as drawn at `width`.
@MainActor
private func pillImage(_ town: Town, date: String, width: CGFloat) throws -> Data {
    let parts = barParts(CGSize(width: 900, height: 842), town: town, idiom: .mac, date: date, prepare: fillRow)
    let renderer = ImageRenderer(content: parts.pill.frame(width: width))
    return try #require(renderer.nsImage?.tiffRepresentation)
}

@Test("scenario: a wider mac window folds nothing", arguments: Language.shipped, [1200.0, 1440])
@MainActor
private func wideMacKeepsItsMenus(language: Language, window: Double) {
    Language.$scoped.withValue(language) {
        let date = language == .de ? "Frühling 1200" : "Spring 1200"
        for town in [rich, towns[2]] {
            let bar = MacBar(window: window, town: town, date: date)
            #expect(bar.frames.menus.width == bar.rows[bar.menus.count], "\(town.island)")
            #expect(bar.frames.menus.minY == 0)
        }
    }
}

/// A shortcut belongs to a button, which a folded entry no longer has.
@Test("scenario: M still shows the minimap once it is folded into More", arguments: [1, 99])
@MainActor
private func foldedMinimapKeepsItsKey(shown: Int) throws {
    let root = barRoot(padSession(island: "Au"), idiom: .mac)
    let layout = HUDLayout.make(size: CGSize(width: 900, height: 842), idiom: .mac)
    let menus = root.hudMenus
    let host = NSHostingView(rootView: root.menuRow(menus, showing: min(shown, menus.count), layout: layout))
    host.frame = CGRect(x: 0, y: 0, width: 400, height: 60)
    let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    let key = try #require(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
        context: nil, characters: "m", charactersIgnoringModifiers: "m", isARepeat: false, keyCode: 46
    ))
    let before = root.showsMinimap
    defer { root.showsMinimap = before }
    #expect(window.performKeyEquivalent(with: key))
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    #expect(root.showsMinimap != before)
}

/// The width the menu row takes when the bar offers it `offered` points.
@MainActor
private func menusWidth(_ offered: CGFloat) -> CGFloat {
    size(barParts(pads[1], town: towns[0]).menus, offered: offered).width
}

@Test("scenario: the ipad's menus fold into more where they do not fit", arguments: Language.shipped)
@MainActor
private func padMenusFold(language: Language) {
    Language.$scoped.withValue(language) {
        let all = menusWidth(10000)
        for offered: CGFloat in [250, 180, 100] where offered < all {
            #expect(menusWidth(offered) <= offered, "\(menusWidth(offered)) offered \(offered) of \(all)")
        }
        // Fold only as many as the width demands.
        #expect(menusWidth(all - 1) > all - 100, "\(menusWidth(all - 1)) of \(all)")
        #expect(menusWidth(all) == all)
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
    let frames = WideTopBar.frames(width: 1200, pill: pill) { _ in menus }
    #expect(frames.pill == CGRect(x: 350, y: 0, width: 500, height: 50))
    #expect(frames.menus == CGRect(x: 900, y: 0, width: 300, height: 36))
}

@Test("without room in the middle the pill moves left at full width")
private func pillMovesLeft() {
    let frames = WideTopBar.frames(width: 900, pill: pill) { _ in menus }
    #expect(frames.pill == CGRect(x: 92, y: 0, width: 500, height: 50))
    #expect(frames.menus.maxX == 900)
}

@Test("only then does the pill shrink")
private func pillShrinks() {
    let frames = WideTopBar.frames(width: 700, pill: pill) { _ in menus }
    #expect(frames.pill == CGRect(x: 0, y: 0, width: 392, height: 50))
    #expect(frames.menus.minX - frames.pill.maxX == WideTopBar.spacing)
}

@Test("where the smallest pill cannot sit beside them the menus take a second row")
private func menusDrop() {
    let frames = WideTopBar.frames(width: 620, pill: pill) { _ in menus }
    #expect(frames.pill == CGRect(x: 60, y: 0, width: 500, height: 50))
    #expect(frames.menus == CGRect(x: 320, y: 58, width: 300, height: 36))
}

/// Menus 300 wide that fold down to 44.
private func foldingMenus(_ offered: CGFloat?) -> CGSize {
    CGSize(width: offered.map { min(300, max(44, $0)) } ?? 300, height: 36)
}

@Test("folding menus give way before the pill does")
private func menusFoldBeforeThePillShrinks() {
    let frames = WideTopBar.frames(width: 700, pill: pill, menus: foldingMenus)
    #expect(frames.pill == CGRect(x: 0, y: 0, width: 500, height: 50))
    #expect(frames.menus == CGRect(x: 508, y: 0, width: 192, height: 36))
}

@Test("a mac's menus fold to keep the island's name")
private func macMenusFoldForTheName() {
    let frames = WideTopBar.frames(width: 600, shrinksPillFirst: true, pill: pill, menus: foldingMenus)
    #expect(frames.menus.width == 600 - 350 - StatusPillView.islandNameRoom - WideTopBar.spacing)
    #expect(frames.pill.width == 350 + StatusPillView.islandNameRoom)
}

@Test("a mac's name gives way only where More leaves no room for it")
private func macNameGivesWayLast() {
    let frames = WideTopBar.frames(width: 420, shrinksPillFirst: true, pill: pill, menus: foldingMenus)
    #expect(frames.menus == CGRect(x: 376, y: 0, width: 44, height: 36))
    #expect(frames.pill.width == 368)
}

#if canImport(AppKit)
#endif
