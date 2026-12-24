import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The iPhone's build tray. Spec: `platform-shells` / Build tray on iPhone.

@MainActor
private func makeSession(money: Int64 = 100_000, world: World? = nil) -> GameSession {
    // A new game keeps its camera on the town's island; the flat fixture has everything researched.
    var fixture = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    fixture.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    var world = world ?? fixture
    world.economy.balance = money
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    return session
}

@MainActor
private func tile(_ kind: BuildingKind, in session: GameSession) -> BuildTrayTile? {
    session.buildTrayTiles.first { $0.kind == kind }
}

/// A tray opened at the town category with the house picked.
@MainActor
private func houseArmed(in session: GameSession) -> BuildRailModel {
    var rail = BuildRailModel()
    rail.toggleTray(.town, in: session)
    rail.arm(.house, in: session, keepsOpen: true)
    return rail
}

private let at = TileCoordinate(x: 4, y: 4)

// MARK: - Order and category buttons

@MainActor
@Test("scenario: the tray lists every category in order")
func trayListsEveryCategoryInOrder() {
    let session = makeSession(world: .newGame())
    let tiles = session.buildTrayTiles
    #expect(tiles.map(\.kind) == BuildCategory.allCases.flatMap { BuildCategory.kinds(in: $0, isHidden: session.isHidden) })
    #expect(tiles.count == Set(tiles.map(\.kind)).count)
    #expect(tiles.filter(\.startsCategory).map(\.category) == [.gather, .craft])
}

@MainActor
@Test("scenario: a category button jumps to its tiles")
func categoryButtonJumpsToItsTiles() {
    let session = makeSession()
    var rail = BuildRailModel()
    rail.toggleTray(.gather, in: session)
    #expect(rail.openDrawer != nil)
    #expect(rail.leadingTile == session.buildTrayTiles.first { $0.category == .gather }?.kind)
    rail.toggleTray(.craft, in: session)
    #expect(rail.openDrawer != nil)
    #expect(rail.leadingTile == session.buildTrayTiles.first { $0.category == .craft }?.kind)
    #expect(rail.highlightedCategory(armed: session.selectedTool) == .craft)
}

@MainActor
@Test("scenario: scrolling moves the highlight")
func scrollingMovesTheHighlight() {
    let session = makeSession()
    var rail = houseArmed(in: session)
    rail.leadingTile = .sawmill
    #expect(rail.highlightedCategory(armed: session.selectedTool) == .craft)
}

/// A category button scrolls its first tile to the leading edge, so the last
/// category needs more tiles than the widest tray shows.
@MainActor
@Test("the last category fills the tray", arguments: Culture.allCases)
func lastCategoryFillsTheTray(culture: Culture) {
    let session = makeSession(world: .newGame(layout: .singleIsland, seed: 0, culture: culture))
    #expect(session.buildTrayTiles.filter { $0.category == .craft }.count >= 5)
}

@Test("scenario: tile width follows the screen")
func tileWidthFollowsTheScreen() {
    let widths: [CGFloat: CGFloat] = [375: 72, 390: 75, 393: 76, 402: 78, 430: 84, 440: 84]
    for (screen, width) in widths {
        #expect(BuildTrayLayout.tileWidth(screenWidth: screen) == width, "screen \(screen)")
        // After a jump to Gather or Craft the category's separator leads the row and pushes
        // the fifth tile furthest out.
        let separator = 1 + BuildTrayLayout.spacing
        let fifth = BuildTrayLayout.padding + separator + 4 * (width + BuildTrayLayout.spacing)
        let visible = screen - 2 * 8 - fifth
        #expect(visible >= 24 && visible < width, "screen \(screen)")
    }
    #expect(BuildTrayLayout.tileHeight == 80)
    // A layout pass before the screen has a size must not make a negative frame.
    #expect(BuildTrayLayout.tileWidth(screenWidth: 0) == 72)
}

// MARK: - What a tile shows

@MainActor
@Test("scenario: a missing material shows on the tile")
func missingMaterialShowsOnTheTile() throws {
    // A new game stocks 6 wood and 5 planks: a warehouse wants 6 planks.
    let session = makeSession(world: .newGame())
    let warehouse = try #require(tile(.warehouse, in: session))
    #expect(warehouse.isMissingGoods)
    #expect(warehouse.badge == .planks)
    #expect(!warehouse.isUnaffordable)
    #expect(warehouse.spokenLabel.contains(Good.planks.displayName))
}

@MainActor
@Test("scenario: too little money turns the price red")
func tooLittleMoneyTurnsThePriceRed() throws {
    let session = makeSession(money: 20)
    let house = try #require(tile(.house, in: session))
    #expect(house.isUnaffordable)
    #expect(!house.isMissingGoods)
    #expect(house.caption == "$\(BuildingCatalog.spec(for: .house).cost)")
}

@MainActor
@Test("scenario: a tile with missing materials still arms")
func tileWithMissingMaterialsStillArms() {
    let session = makeSession(world: .newGame())
    var rail = houseArmed(in: session)
    rail.arm(.warehouse, in: session, keepsOpen: true)
    #expect(session.selectedTool == .place(.warehouse))
    #expect(rail.openDrawer != nil)
}

@MainActor
@Test("scenario: a locked tray tile names its tech")
func lockedTrayTileNamesItsTech() throws {
    let session = makeSession(world: .newGame())
    let mine = try #require(tile(.mine, in: session))
    #expect(mine.isLocked)
    #expect(mine.caption == "Mining")
    #expect(mine.badge == nil)
    #expect(!mine.isUnaffordable)
    #expect(mine.spokenLabel == "Mine, Needs Mining")
}

@MainActor
@Test("scenario: a locked tray tile does nothing")
func lockedTrayTileDoesNothing() {
    let session = makeSession(world: .newGame())
    var rail = houseArmed(in: session)
    rail.arm(.mine, in: session, keepsOpen: true)
    #expect(session.selectedTool == .place(.house))
    #expect(rail.openDrawer != nil)
}

// MARK: - Staying open and closing

@MainActor
@Test("scenario: a second house takes two taps")
func secondHouseTakesTwoTaps() {
    let session = makeSession()
    let rail = houseArmed(in: session)
    session.handleTap(at: at)
    session.confirmFromPlacementBar()
    // Tap one on the map, tap two on the check: the tray and the tool are still there.
    session.handleTap(at: TileCoordinate(x: 8, y: 8))
    #expect(session.pendingPlacement?.kind == .house)
    #expect(rail.openDrawer != nil)
}

@MainActor
@Test("scenario: cancel brings the tray back")
func cancelBringsTheTrayBack() {
    let session = makeSession()
    var rail = houseArmed(in: session)
    rail.leadingTile = .warehouse
    let tiles = session.buildTrayTiles
    session.handleTap(at: at)
    session.cancelFromPlacementBar()
    #expect(session.buildTrayTiles == tiles)
    #expect(rail.leadingTile == .warehouse)
    #expect(session.selectedTool == .place(.house))
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: the tile menu leaves no tray")
func tileMenuLeavesNoTray() {
    let session = makeSession()
    let rail = BuildRailModel()
    session.applyMenuChoice(.build(.house), at: at)
    #expect(session.selectedTool == .inspect)
    #expect(rail.openDrawer == nil)
}

@MainActor
@Test("scenario: closing drops the tool")
func closingDropsTheTool() {
    let session = makeSession()
    var rail = houseArmed(in: session)
    // The second tap on the highlighted category.
    rail.toggleTray(.town, in: session)
    #expect(rail.openDrawer == nil)
    #expect(session.selectedTool == .inspect)
}

@MainActor
@Test("scenario: road closes the tray and stays armed")
func roadClosesTheTrayAndStaysArmed() {
    let session = makeSession()
    var rail = houseArmed(in: session)
    rail.armPathTool(.place(.road), in: session)
    #expect(rail.openDrawer == nil)
    #expect(session.selectedTool == .place(.road))
    // Neither a sheet nor a later close takes it back.
    rail.sheetOpened(in: session, isPhone: true)
    #expect(session.selectedTool == .place(.road))
}

@MainActor
@Test("scenario: opening the tray puts road and demolish away", arguments: [BuildTool.place(.road), .demolish])
func openingTheTrayPutsRoadAndDemolishAway(tool: BuildTool) {
    let session = makeSession()
    var rail = BuildRailModel()
    rail.armPathTool(tool, in: session)
    rail.toggleTray(.town, in: session)
    #expect(rail.openDrawer == .town)
    #expect(session.selectedTool == .inspect)
    // The next map tap only looks at the tile.
    session.handleTap(at: at)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: pausing keeps a pending placement")
func pausingKeepsAPendingPlacement() {
    let session = makeSession()
    var rail = houseArmed(in: session)
    session.handleTap(at: at)
    rail.sheetOpened(in: session, isPhone: true)
    #expect(session.pendingPlacement?.anchor == at)
    #expect(session.selectedTool == .place(.house))
    #expect(rail.openDrawer != nil)
}

@MainActor
@Test("a sheet closes the phone's tray with its tool, and only the drawer elsewhere", arguments: [true, false])
func sheetClosesTheTray(isPhone: Bool) {
    let session = makeSession()
    var rail = houseArmed(in: session)
    rail.sheetOpened(in: session, isPhone: isPhone)
    #expect(rail.openDrawer == nil)
    #expect(session.selectedTool == (isPhone ? .inspect : .place(.house)))
}

// MARK: - Around the tray

@MainActor
@Test("scenario: the guide keeps the strip")
func guideKeepsTheStrip() {
    let session = makeSession(world: .newGame())
    session.refreshFirstSteps()
    let rail = houseArmed(in: session)
    #expect(BuildTrayLayout.showsToolStrip(
        drawerOpen: rail.openDrawer != nil, isPhone: true, showsGuide: session.firstStepsGuide != nil
    ))
    #expect(session.armedGuideWarning(idiom: .phone) == GameText.string("firstSteps.noFarm"))
}

@MainActor
@Test("scenario: no strip once the guide is gone")
func noStripOnceTheGuideIsGone() {
    let session = makeSession(world: .newGame())
    session.hideFirstSteps()
    #expect(!BuildTrayLayout.showsToolStrip(drawerOpen: true, isPhone: true, showsGuide: session.firstStepsGuide != nil))
    #expect(BuildTrayLayout.showsToolStrip(drawerOpen: false, isPhone: true, showsGuide: false))
    // Elsewhere an open drawer always covers the strip.
    #expect(!BuildTrayLayout.showsToolStrip(drawerOpen: true, isPhone: false, showsGuide: true))
}

@Test("scenario: the deficit hint shows over an open tray", arguments: [CGSize(width: 667, height: 375), CGSize(width: 375, height: 667)])
func deficitHintShowsOverAnOpenTray(size: CGSize) {
    let layout = HUDLayout.make(size: size, idiom: .phone)
    #expect(SessionBannerLayout.showsWide(placement: layout.placement, drawerOpen: true, isPhone: true))
    // Beside the rail the banner starts right of the tray's column; over the dock it sits above it.
    let inset = BuildTrayLayout.columnInset(layout: layout, isOpen: true, screenWidth: size.width)
    switch layout.placement {
    case .leftRail: #expect(inset == BuildTrayLayout.tileWidth(screenWidth: size.width) + 2 * BuildTrayLayout.padding + 8)
    case .bottomDock: #expect(inset == 0)
    }
    #expect(BuildTrayLayout.columnInset(layout: layout, isOpen: false, screenWidth: size.width) == 0)
}

@Test("scenario: phone panels use the panel motion")
func phonePanelsUseThePanelMotion() {
    #expect(PanelMotion.drawerStyle(for: .bottomDock) == .slide(.bottom))
    #expect(PanelMotion.drawerStyle(for: .leftRail) == .slide(.leading))
    #expect(PanelMotion.duration(reduceMotion: false) == 0.3)
    #expect(PanelMotion.style(PanelMotion.drawerStyle(for: .bottomDock), reduceMotion: true) == .fade)
    #expect(PanelMotion.duration(reduceMotion: true) == 0.15)
}

@Test(
    "scenario: the coach mark leaves the build controls free",
    arguments: [CGSize(width: 375, height: 667), CGSize(width: 402, height: 874)]
)
func coachMarkLeavesTheBuildControlsFree(size: CGSize) {
    let margin = HUDLayout.make(size: size, idiom: .phone).margin
    #expect(CoachmarkLayout.bottomInset(idiom: .phone, controlsHeight: 66) > margin + 66)
    // Elsewhere it stays where it was.
    #expect(CoachmarkLayout.bottomInset(idiom: .pad, controlsHeight: 66) == 24)
}

@MainActor
@Test("scenario: the highlighted category jumps back after scrolling")
func highlightedCategoryJumpsBackAfterScrolling() {
    let session = makeSession()
    var rail = houseArmed(in: session)
    let town = session.buildTrayTiles.filter { $0.category == .town }.map(\.kind)
    rail.leadingTile = town[1]

    rail.toggleTray(.town, in: session)
    #expect(rail.openDrawer != nil)
    #expect(rail.leadingTile == town[0])
    #expect(session.selectedTool == .place(.house))

    rail.toggleTray(.town, in: session)
    #expect(rail.openDrawer == nil)
}

@MainActor
@Test("scenario: opening the build tray dismisses the coach mark on iphone")
func openingTheTrayDismissesTheCoachMark() {
    let flags = MemoryFlags()
    let store = CoachmarkStore(flags: flags)
    let session = makeSession()
    var rail = BuildRailModel()
    #expect(!store.noteBuildTray(isOpen: rail.openDrawer != nil))
    #expect(store.shouldShowTouchPlacementHint)
    rail.toggleTray(.town, in: session)
    #expect(store.noteBuildTray(isOpen: rail.openDrawer != nil))
    #expect(flags.values[CoachmarkStore.touchPlacementKey] == true)
}
