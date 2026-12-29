import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// An iPad window as narrow as a phone takes the iPhone's layout (#585). Spec: `platform-shells` /
// A narrow iPad window uses the iPhone layout.

private let site = TileCoordinate(x: 3, y: 4)
private let narrow: CGFloat = 375
private let wide: CGFloat = 700

private func padLayout(width: CGFloat) -> HUDLayout {
    HUDLayout.make(size: CGSize(width: width, height: 1000), idiom: .pad)
}

@MainActor
private func makeSession(width: CGFloat = wide) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.adopt(padLayout(width: width))
    return session
}

@MainActor
private func resize(_ session: GameSession, to width: CGFloat) {
    session.adopt(padLayout(width: width))
}

/// A house waiting on `site`, picked from the tray or drawer.
@MainActor
private func placeAHouse(in session: GameSession) {
    session.selectTool(.place(.house))
    session.handleTap(at: site)
}

@Test("scenario: a narrow ipad window takes the iphone layout")
func narrowPadWindowTakesThePhoneLayout() {
    for width: CGFloat in [320, 375, 440, 499] {
        #expect(padLayout(width: width).isPhone)
        #expect(padLayout(width: width).isNarrowPad)
    }
    for width: CGFloat in [500, 507, 744, 1180] {
        #expect(padLayout(width: width).idiom == .pad)
        #expect(!padLayout(width: width).isNarrowPad)
    }
    let size = CGSize(width: 375, height: 812)
    #expect(HUDLayout.make(size: size, idiom: .phone).isPhone)
    #expect(!HUDLayout.make(size: size, idiom: .phone).isNarrowPad)
    #expect(HUDLayout.make(size: size, idiom: .mac).idiom == .mac)
    #expect(HUDLayout.make(size: size, idiom: .tv).idiom == .tv)
    #expect(padLayout(width: 0).idiom == .pad)
}

@MainActor
@Test("scenario: an armed tool survives resizing", arguments: [BuildTool.place(.house), .place(.road), .demolish])
private func armedToolSurvivesResizing(tool: BuildTool) {
    let session = makeSession()
    session.selectTool(tool)

    for width in [narrow, wide, narrow] {
        resize(session, to: width)
        #expect(session.selectedTool == tool)
    }
    #expect(session.pendingPlacement == nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: a waiting building survives resizing")
func waitingBuildingSurvivesResizing() {
    let session = makeSession()
    placeAHouse(in: session)

    for width in [narrow, wide, narrow, wide] {
        resize(session, to: width)
        #expect(session.pendingPlacement?.kind == .house)
        #expect(session.pendingPlacement?.anchor == site)
        #expect(session.showsPendingBar)
        #expect(session.world.pendingCommands.isEmpty)
        #expect(session.world.occupiedTiles[site] == nil)
    }
}

@MainActor
@Test("scenario: widening ends choosing another building")
func wideningEndsChoosing() {
    let session = makeSession(width: narrow)
    placeAHouse(in: session)
    session.withBuildRail { $0.chooseAnother(in: session) }
    #expect(session.isChoosingBuilding)

    resize(session, to: wide)

    #expect(!session.isChoosingBuilding)
    #expect(session.pendingPlacement?.anchor == site)
    // Only the bar's picture had opened the tray, so no drawer is left behind.
    #expect(session.buildRail.openDrawer == nil)
}

@MainActor
@Test("scenario: widening with a waiting building keeps the drawer closed")
func wideningOverAWaitingBuildingKeepsTheDrawerClosed() {
    let session = makeSession(width: narrow)
    session.withBuildRail { $0.showTray(at: .town, in: session) }
    placeAHouse(in: session)

    resize(session, to: wide)

    #expect(session.buildRail.openDrawer == nil)
    #expect(session.pendingPlacement?.anchor == site)
    #expect(session.selectedTool == .place(.house))
}

/// What an iPad window's controls take of the top-leading corner, as the system reports it.
private let controls = CGSize(width: 72, height: 44)

@Test("scenario: the window's controls do not cover the top row", arguments: [375.0, 499, 514, 572, 744, 1180])
private func windowControlsStayClear(width: CGFloat) {
    let layout = padLayout(width: width)
    #expect(layout.margin + layout.windowControlsClearance(controls) >= controls.height)
    // Full screen has no controls, and leaves no gap.
    #expect(layout.windowControlsClearance(.zero) == 0)
}

@Test("only an ipad window moves for window controls")
func onlyAnIPadWindowMovesForWindowControls() {
    let size = CGSize(width: 1210, height: 834)
    for idiom in [HUDIdiom.phone, .mac, .tv] {
        #expect(HUDLayout.make(size: size, idiom: idiom).windowControlsClearance(controls) == 0)
    }
}

@Test(
    "scenario: what stands under the top bar moves with it",
    arguments: [CGSize(width: 650, height: 1000), CGSize(width: 1180, height: 820)]
)
private func whatStandsUnderTheBarMovesWithIt(size: CGSize) throws {
    let layout = HUDLayout.make(size: size, idiom: .pad)
    let safeArea = EdgeInsets(top: 0, leading: 0, bottom: 20, trailing: 0)
    let insets = layout.hudInsets(safeArea: safeArea, windowControls: controls)
    let clearance = layout.windowControlsClearance(controls)
    #expect(insets == EdgeInsets(top: clearance, leading: 0, bottom: 20, trailing: 0))
    #expect(layout.hudInsets(safeArea: safeArea, windowControls: .zero) == safeArea)

    func board(_ insets: EdgeInsets) -> CGRect? {
        OrderBoardLayout.frame(in: size, insets: insets, layout: layout, showsMinimap: true, showsFirstSteps: true)
    }
    let moved = try #require(board(insets))
    let still = try #require(board(safeArea))
    #expect(moved.minY == still.minY + clearance)
    #expect(moved.maxY <= still.maxY)
}

@MainActor
@Test("scenario: a waiting building keeps first steps a capsule", arguments: [650.0, 700, 1180])
private func waitingBuildingKeepsTheCapsule(width: CGFloat) {
    let session = makeSession(width: narrow)
    placeAHouse(in: session)
    // Opened on the narrow window, the card must not come along over the building.
    session.expandFirstSteps()
    resize(session, to: width)
    let layout = padLayout(width: width)

    #expect(!session.hud.isFirstStepsExpanded)
    #expect(session.hudLayout(layout, showsBoard: false).collapsesFirstSteps)

    session.cancelPendingPlacement()
    #expect(session.hudLayout(layout, showsBoard: false) == layout)
    #expect(session.hudLayout(layout, showsBoard: true) == layout.withFirstStepsCollapsed)
}

/// A click places nothing on Apple TV until a second one confirms it, and its card has its own column.
@MainActor
@Test("scenario: apple tv and the mac keep first steps open while a building waits", arguments: [HUDIdiom.tv, .mac])
private func onlyTouchLayoutsFoldTheCard(idiom: HUDIdiom) {
    let session = GameSession(world: World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1))
    session.confirmsBuildingPlacement = true
    session.beginPendingPlacement(kind: .house, at: site)
    let layout = HUDLayout.make(size: CGSize(width: 1920, height: 1080), idiom: idiom)

    #expect(session.pendingPlacement != nil)
    #expect(session.hudLayout(layout, showsBoard: false) == layout)
}

@MainActor
@Test("an expanded card closes when a building starts to wait")
func anExpandedCardClosesForAWaitingBuilding() {
    let session = makeSession()
    session.expandFirstSteps()
    placeAHouse(in: session)

    #expect(!session.hud.isFirstStepsExpanded)
}

@MainActor
@Test("scenario: an open drawer becomes the tray", arguments: BuildCategory.allCases)
private func openDrawerBecomesTheTray(category: BuildCategory) {
    let session = makeSession()
    session.withBuildRail { $0.toggle(category) }

    resize(session, to: narrow)
    #expect(session.phonePanel == .tray)
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == category)
    #expect(session.buildRail.leadingTile.flatMap(BuildCategory.of) == category)
    #expect(session.thumbBarItems.first == .done)

    resize(session, to: wide)
    #expect(session.buildRail.openDrawer == category)
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == category)
}

@MainActor
@Test("narrowing keeps an armed road over its drawer", arguments: [BuildTool.place(.road), .demolish])
private func armedPathToolOutlivesTheDrawer(tool: BuildTool) {
    let session = makeSession()
    session.selectTool(tool)
    session.withBuildRail { $0.toggle(.town) }

    resize(session, to: narrow)

    #expect(session.selectedTool == tool)
    #expect(session.phonePanel == .toolStrip)
}

@MainActor
@Test("scenario: a scrolled tray becomes that category's drawer")
func scrolledTrayBecomesThatDrawer() {
    let session = makeSession(width: narrow)
    session.withBuildRail { $0.showTray(at: .town, in: session) }
    session.buildRail.leadingTile = BuildCategory.items(in: .gather, isHidden: session.isHidden).first

    resize(session, to: wide)

    #expect(session.buildRail.openDrawer == .gather)
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == .gather)
}

@MainActor
@Test("scenario: an open sheet survives resizing")
func openSheetSurvivesResizing() {
    let session = makeSession()
    session.isPaused = true
    session.isStatisticsPresented = true
    session.isOrdersPresented = true
    session.withBuildRail { $0.toggle(.town) }

    for width in [narrow, wide, narrow] {
        resize(session, to: width)
        #expect(session.isPaused)
        #expect(session.isStatisticsPresented)
        #expect(session.isOrdersPresented)
    }
}

@MainActor
@Test("a sheet or alert that a resize takes down keeps what it showed")
func dismissalByResizingKeepsTheState() {
    let session = makeSession()
    session.isOrdersPresented = true
    session.ordersSheetBinding(presentation: .column).wrappedValue = false
    #expect(session.isOrdersPresented)
    session.ordersSheetBinding(presentation: .sheet).wrappedValue = false
    #expect(!session.isOrdersPresented)

    let request = DemolishRequest(tiles: [site], kind: .house, refund: 1)
    session.demolishRequest = request
    resize(session, to: narrow)
    #expect(session.asksDemolishInBar)
    session.demolishAlertBinding.wrappedValue = false
    #expect(session.demolishRequest == request)
    resize(session, to: wide)
    session.demolishAlertBinding.wrappedValue = false
    #expect(session.demolishRequest == nil)
}

@MainActor
@Test("scenario: demolish and hint rules follow the layout")
func rulesFollowTheLayout() {
    let session = makeSession()
    #expect(!session.confirmsRoadDemolish)
    #expect(session.panelIdiom == HUDMetrics.idiom)

    resize(session, to: narrow)
    #expect(session.confirmsRoadDemolish)
    #expect(session.panelIdiom == .phone)

    resize(session, to: wide)
    #expect(!session.confirmsRoadDemolish)
    #expect(session.panelIdiom == HUDMetrics.idiom)
}

@MainActor
@Test("narrowing with a callout or the stocks open keeps one panel")
func narrowingKeepsOnePanel() {
    let session = makeSession()
    session.hud.toggleStocksTray()
    resize(session, to: narrow)
    #expect(session.phonePanel == .stocks)

    let other = makeSession()
    other.enqueue(.place(.road, at: site))
    other.step()
    other.hud.toggleStocksTray()
    other.selectedTile = site
    resize(other, to: narrow)
    #expect(other.phonePanel == .callout)
    #expect(other.selectedTile == site)

    let armed = makeSession()
    armed.selectTool(.place(.house))
    armed.hud.toggleStocksTray()
    resize(armed, to: narrow)
    #expect(armed.phonePanel == .toolStrip)
}

@MainActor
@Test("the build keys name the rail's entries")
func buildKeysNameTheRailEntries() {
    let keys = Dictionary(uniqueKeysWithValues: GameSession.buildKeys.map { ($0.key, $0.item) })
    #expect(keys == [
        "1": .category(.town), "2": .category(.gather), "3": .category(.craft), "4": .category(.decor), "r": .road, "x": .demolish
    ])
}

@MainActor
@Test("scenario: the build keys work in a narrow window")
func buildKeysWorkInANarrowWindow() {
    let session = makeSession(width: narrow)

    session.pressBuildKey(.category(.town))
    #expect(session.phonePanel == .tray)
    session.pressBuildKey(.category(.craft))
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == .craft)
    session.pressBuildKey(.category(.craft))
    #expect(session.phonePanel == .none)

    session.pressBuildKey(.road)
    #expect(session.selectedTool == .place(.road))
    session.pressBuildKey(.demolish)
    #expect(session.selectedTool == .demolish)
}

@MainActor
@Test("a build key over a waiting building opens the tray without placing it")
func buildKeyOverAWaitingBuilding() {
    let session = makeSession(width: narrow)
    placeAHouse(in: session)

    session.pressBuildKey(.category(.gather))

    #expect(session.isChoosingBuilding)
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == .gather)
    #expect(session.pendingPlacement?.anchor == site)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("the build keys wait for the demolish question")
func buildKeysWaitForTheQuestion() {
    let session = makeSession(width: narrow)
    session.demolishRequest = DemolishRequest(tiles: [site], kind: .house, refund: 1)

    session.pressBuildKey(.category(.town))
    session.pressBuildKey(.road)

    #expect(session.phonePanel == .none)
    #expect(session.selectedTool == .inspect)
}

#if canImport(AppKit)
@MainActor
@Test("the HUD fits a narrow ipad window", arguments: Language.shipped, [narrow, 499])
private func hudFitsANarrowPadWindow(language: Language, width: CGFloat) {
    Language.$scoped.withValue(language) {
        let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0))
        session.hud.apply(session.world.snapshot())
        let window = CGSize(width: width, height: 834)
        let layout = HUDLayout.make(size: window, idiom: .pad)
        session.adopt(layout)
        session.withBuildRail { $0.showTray(at: .craft, in: session) }
        let available = window.width - layout.margin * 2
        let hud = CityRootView(session: session).hudLayer(
            layout: layout, hudWidth: available, worldViewSize: window, insets: EdgeInsets()
        )
        let width = NSHostingController(rootView: hud).sizeThatFits(in: CGSize(width: available, height: 1000)).width
        #expect(width <= available)
    }
}
#endif
