import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

#if canImport(AppKit)
import AppKit
#endif

// The way into "Ships & islands" on an iPhone, and the footer under its routes.
// Spec: `platform-shells` / Ships and islands, Top row on iPhone, Assigning a
// ship to a route.

@Test("The idle ships are counted in the singular and the plural")
func idleShipsAreCountedInBothNumbers() {
    let tail = " Or tap a port and choose Route from here."
    #expect(GameText.string("routes.idleShips", 1) == "1 idle ship." + tail)
    #expect(GameText.string("routes.idleShips", 2) == "2 idle ships." + tail)
    Language.$scoped.withValue(.de) {
        let ende = " Oder tippe auf einen Hafen und wähle „Route von hier“."
        #expect(GameText.string("routes.idleShips", 1) == "1 freies Schiff." + ende)
        #expect(GameText.string("routes.idleShips", 0) == "0 freie Schiffe." + ende)
    }
}

@MainActor
@Test("The island's name opens the list once it is offered, and More keeps it while the row names none")
func theIslandsNameOpensTheList() {
    let bare = PortTown(homePort: false, colonyPort: false, ship: false)
    bare.step(1)
    #expect(!bare.session.islandNameOpensList)

    let town = PortTown.islandGame()
    town.step(1)
    #expect(town.session.hud.currentIslandName != nil)
    #expect(town.session.islandNameOpensList)

    town.session.hud.currentIsland = nil
    #expect(!town.session.islandNameOpensList)
}

@MainActor
@Test("scenario: town centers on two islands offer the list, on one island they don't")
func townCentersOnTwoIslandsOfferTheList() {
    let towns = PortTown(homePort: false, colonyPort: false, ship: false)
    towns.inject(.townCenter, at: TileCoordinate(x: 17, y: 8))
    towns.inject(.townCenter, at: TileCoordinate(x: 20, y: 3))
    #expect(!towns.session.showsRoutesButton)
    towns.inject(.townCenter, at: TileCoordinate(x: 3, y: 3))
    #expect(towns.session.showsRoutesButton)
}

@MainActor
@Test("scenario: a list in a one-island game")
func aOneIslandGameHasNoWayIn() {
    let session = GameSession(world: World.newGame(layout: .singleIsland, seed: 0))
    session.step()
    #expect(!session.islandNameOpensList)
    let root = CityRootView(session: session, pauseMenu: nil, settings: { EmptyView() })
    #expect(!root.hudMenus.contains(.routes))
}

@MainActor
@Test("The row's spoken label leaves the island to the button")
func theSpokenRowLeavesTheIslandToTheButton() {
    let town = PortTown.islandGame()
    town.step(1)
    let hud = town.session.hud
    let name = hud.currentIslandName ?? "?"
    #expect(TopRowStat.spokenLabel(for: hud).contains(name))
    let rest = TopRowStat.spokenLabel(for: hud, namesIsland: false)
    #expect(!rest.contains(name))
    #expect(rest.contains(hud.formattedMoney))
}

#if canImport(AppKit)
/// 320 is the narrowest iPad window, which takes this bar too.
@MainActor
@Test("The name's button leaves the row 44 points tall and on screen", arguments: [320.0, 375, 440])
func theButtonKeepsTheRowsSize(screen: Double) {
    let town = PortTown.islandGame()
    town.step(1)
    town.session.hud.money = 999_085
    let layout = HUDLayout.make(size: CGSize(width: screen, height: 800), idiom: .phone)
    let width = screen - 2 * layout.margin
    let bar = PhoneTopBar(
        row: StatusPillView(hud: town.session.hud, session: town.session, layout: layout) {},
        menus: Color.clear.frame(width: 44, height: 44)
    )
    let size = NSHostingController(rootView: bar).sizeThatFits(in: CGSize(width: width, height: 200))
    #expect(size.width <= width)
    #expect(size.height == 44)
}

/// The Mac scales no fonts with the text size, so the height tells where "Stop" sits.
@MainActor
@Test("At accessibility text sizes a ship's Stop sits under its text, not beside it")
func stopSitsUnderTheTextAtAccessibilitySizes() {
    let ship = ShipsList.Vessel(
        id: EntityID(raw: 1), title: "Ship 2", detail: "At anchor",
        stop: ShipsList.Stop(route: EntityID(raw: 2), isStopping: false, spoken: "Stop")
    )
    func height(_ typeSize: DynamicTypeSize) -> CGFloat {
        let row = ShipRow(ship: ship, isGameOver: false, follow: {}, stop: { _ in })
            .environment(\.dynamicTypeSize, typeSize)
        return NSHostingController(rootView: row).sizeThatFits(in: CGSize(width: 343, height: 600)).height
    }
    #expect(height(.xxxLarge) < 88)
    // Two targets of 44 points, one over the other.
    #expect(height(.accessibility1) >= 88)
}

/// The Mac scales no fonts with the text size, so the height tells where "Show" sits.
@MainActor
@Test("At accessibility text sizes the wish's Show sits under its text, not beside it")
func showSitsUnderTheTextAtAccessibilitySizes() {
    let wish = ShipsList.Wish(
        islandID: 1, good: .beer, title: "Your citizens want beer", detail: "Hops grow\non another\nisland",
        spoken: "Show"
    )
    func height(_ typeSize: DynamicTypeSize) -> CGFloat {
        let row = WishRow(wish: wish) {}.environment(\.dynamicTypeSize, typeSize)
        return NSHostingController(rootView: row).sizeThatFits(in: CGSize(width: 343, height: 600)).height
    }
    // A line of its own is some 17 points.
    #expect(height(.accessibility1) >= height(.xxxLarge) + 12)
}

/// Beside the text, "Stop" squeezed it until German words broke. The Mac's
/// fonts don't grow, so only the layout changes the height.
@MainActor
@Test("The port card puts Stop under the line at the largest text sizes")
func theCardStacksStop() {
    let voyage = PortHomeSection.Voyage(
        good: .hops, title: "Hops sail to Ashford", detail: "Waiting: no room for hops in Ashford",
        route: EntityID(raw: 1), isStopping: false, stopSpoken: ""
    )
    let section = PortHomeSection(
        place: "", heading: nil, voyage: voyage, message: nil, main: nil, others: [], showMe: nil
    )
    func height(_ typeSize: DynamicTypeSize) -> CGFloat {
        let view = PortHomeSectionView(section: section, onBring: { _ in }, onStop: { _ in }, onShow: { _ in })
            .environment(\.dynamicTypeSize, typeSize)
        return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 276, height: 800)).height
    }
    // Side by side the button sets the height; on a line of its own it adds most of that again.
    #expect(height(.accessibility1) >= height(.xxxLarge) + PortButtonStyle.minHeight / 2)
}

/// A Mac sheet sizes to its content, and a `List` has none.
@MainActor
@Test("On the Mac the sheet has room for its list")
func theMacSheetShowsItsList() {
    let town = PortTown.islandGame()
    town.step(1)
    let size = NSHostingView(rootView: ShipsListView(session: town.session) {}).fittingSize
    #expect(size.width >= 420)
    #expect(size.height >= 360)
}
#endif
