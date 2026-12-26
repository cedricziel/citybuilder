import Testing
@testable import CityCore
@testable import CityUI

// One panel at a time on iPhone. Spec: `platform-shells` / One panel at a time on iPhone and
// First steps and orders yield to iPhone panels.

private let site = TileCoordinate(x: 3, y: 4)

@MainActor
private func makeSession(phone: Bool = true) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.showsPhonePanels = phone
    return session
}

/// A tray open at the town category with the house picked.
@MainActor
private func armHouse(in session: GameSession) {
    session.withBuildRail {
        $0.showTray(at: .town, in: session)
        $0.arm(.house, in: session, keepsOpen: true)
    }
}

@MainActor
@Test("scenario: stocks close the tray")
func stocksCloseTheTray() {
    let session = makeSession()
    armHouse(in: session)
    session.toggleStocks()
    #expect(session.phonePanel == .stocks)
    #expect(session.buildRail.openDrawer == nil)
    #expect(session.selectedTool == .inspect)
}

@MainActor
@Test("scenario: a selection closes the stocks")
func selectionClosesTheStocks() {
    let session = makeSession()
    session.enqueue(.place(.road, at: site))
    session.step()
    session.toggleStocks()
    session.handleTap(at: site)
    #expect(session.phonePanel == .callout)
    #expect(!session.hud.isStocksTrayOpen)
}

@MainActor
@Test("opening the tray clears the selection and the stocks")
func openingTheTrayClearsTheSelectionAndStocks() {
    let session = makeSession()
    session.handleTap(at: site)
    session.withBuildRail { $0.showTray(at: .town, in: session) }
    #expect(session.phonePanel == .tray)
    #expect(session.selectedTile == nil)

    session.toggleStocks()
    session.withBuildRail { $0.showTray(at: .town, in: session) }
    #expect(session.phonePanel == .tray)
    #expect(!session.hud.isStocksTrayOpen)
}

@MainActor
@Test("arming road closes the stocks")
func armingRoadClosesTheStocks() {
    let session = makeSession()
    session.toggleStocks()
    session.withBuildRail { $0.armPathTool(.place(.road), in: session) }
    #expect(session.phonePanel == .toolStrip)
    #expect(!session.hud.isStocksTrayOpen)
}

@MainActor
@Test("scenario: building collapses the card")
func buildingCollapsesTheCard() {
    let session = makeSession()
    session.expandFirstSteps()
    session.withBuildRail { $0.showTray(at: .town, in: session) }
    #expect(!session.hud.isFirstStepsExpanded)
    #expect(session.phonePanel == .tray)
}

@MainActor
@Test("scenario: the card closes the tray")
func cardClosesTheTray() {
    let session = makeSession()
    armHouse(in: session)
    session.expandFirstSteps()
    #expect(session.hud.isFirstStepsExpanded)
    #expect(session.phonePanel == .none)
    #expect(session.selectedTool == .inspect)
}

@MainActor
@Test("opening the order board closes the open panel")
func openingTheBoardClosesThePanel() {
    let session = makeSession()
    session.expandFirstSteps()
    session.withBuildRail { $0.armPathTool(.demolish, in: session) }
    session.toggleOrdersBoard()
    #expect(session.isOrdersPresented)
    #expect(session.phonePanel == .none)
    #expect(!session.hud.isFirstStepsExpanded)

    session.toggleStocks()
    #expect(!session.isOrdersPresented)
}

@MainActor
@Test("starting a placement collapses the card and closes the board")
func startingAPlacementCollapsesTheCard() {
    let session = makeSession()
    session.expandFirstSteps()
    session.isOrdersPresented = true
    session.beginPendingPlacement(kind: .house, at: site)
    #expect(!session.hud.isFirstStepsExpanded)
    #expect(!session.isOrdersPresented)
}

@MainActor
@Test("a card opened over the choosing tray keeps the pending building")
func cardKeepsThePendingBuilding() {
    let session = makeSession()
    armHouse(in: session)
    session.handleTap(at: site)
    session.withBuildRail { $0.chooseAnother(in: session) }
    session.expandFirstSteps()
    #expect(session.pendingPlacement?.kind == .house)
    #expect(session.showsPendingBar)
}

@MainActor
@Test("panels stay independent off the phone")
func panelsStayIndependentOffThePhone() {
    let session = makeSession(phone: false)
    session.selectTool(.place(.road))
    session.expandFirstSteps()
    session.toggleStocks()
    #expect(session.selectedTool == .place(.road))
    session.toggleOrdersBoard()
    #expect(session.hud.isStocksTrayOpen)
}

// MARK: - Banners wait while a building is placed

private let history = SessionBanner(title: "History", description: "Something happened.")
private let later = SessionBanner(title: "Later", description: "Something else.")

@MainActor
@Test("scenario: a banner waits for the placement")
func bannerWaitsForThePlacement() {
    let session = makeSession()
    session.beginPendingPlacement(kind: .house, at: site)
    session.show(history)
    #expect(session.banner == nil)
    session.cancelPendingPlacement()
    #expect(session.banner == history)
}

@MainActor
@Test("a banner on screen goes back to the front when a placement starts")
func shownBannerGoesBackToTheFront() {
    let session = makeSession()
    session.show(history)
    session.show(later)
    session.beginPendingPlacement(kind: .house, at: site)
    #expect(session.banner == nil)
    session.confirmPendingPlacement()
    #expect(session.banner == history)
    #expect(session.bannerQueue.map(\.banner) == [later])
}

@MainActor
@Test("scenario: the deficit hint does not wait")
func deficitHintDoesNotWait() {
    let session = makeSession()
    session.beginPendingPlacement(kind: .house, at: site)
    session.deficitHint = history
    #expect(session.banner == history)
}

@MainActor
@Test("banners show during a placement off the phone")
func bannersShowDuringAPlacementOffThePhone() {
    let session = makeSession(phone: false)
    session.show(history)
    session.beginPendingPlacement(kind: .house, at: site)
    #expect(session.banner == history)
}

/// A phone game with the fire warned and the first steps open.
@MainActor
private func warnedSession(phone: Bool = true) -> GameSession {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false, seasonalEvents: true)
    world.seasonalEvents.warned = SeasonalEventOnset(event: .fire, season: .autumn)
    let session = GameSession(world: world)
    session.showsPhonePanels = phone
    session.expandFirstSteps()
    return session
}

@MainActor
@Test("scenario: the event chip closes the card and shows the warning")
func eventChipClosesTheCard() {
    let session = warnedSession()
    session.replaySeasonalWarning(animated: false)
    #expect(!session.hud.isFirstStepsExpanded)
    #expect(session.banner?.title == "Dry autumn ahead")
}

@MainActor
@Test("scenario: the touch hint waits while the first steps card is open")
func touchHintWaitsForTheCard() {
    let session = makeSession()
    #expect(!session.hidesTouchHint)
    session.expandFirstSteps()
    #expect(session.hidesTouchHint)
    session.hud.collapseFirstSteps()
    #expect(!session.hidesTouchHint)
}

@MainActor
@Test("an open card that was put away no longer holds the hint back")
func hiddenCardDoesNotHoldTheHint() {
    let session = makeSession()
    session.expandFirstSteps()
    session.hideFirstSteps()
    #expect(!session.hidesTouchHint)
}
