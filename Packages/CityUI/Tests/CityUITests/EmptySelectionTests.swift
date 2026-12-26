import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / One panel at a time on iPhone, The game says why a family moved
// back down. A tap on empty ground selects a tile that shows no card, so it is no panel.

@MainActor private let house = DryTown.houseSpot
private let empty = TileCoordinate(x: 21, y: 5)

/// The town with everything but beer, on an iPhone or a wider screen.
@MainActor
private func tappedTown(phone: Bool) -> DryTown {
    let dry = DryTown(soldOut: false)
    dry.session.showsPhonePanels = phone
    return dry
}

@MainActor
@Test("scenario: empty ground takes no panel's place", arguments: [true, false])
func emptyGroundIsNoPanel(phone: Bool) {
    let dry = tappedTown(phone: phone)
    #expect(dry.session.world.occupiedTiles[empty] == nil)
    dry.session.handleTap(at: house)
    #expect(dry.session.phonePanel == .callout)
    dry.session.handleTap(at: empty)
    #expect(dry.session.phonePanel == .none)
    #expect(!dry.session.isBuildingCardOpen)
}

@MainActor
@Test("scenario: a note held back by a card shows once empty ground closes it", arguments: [true, false])
func noteShowsAfterTappingAway(phone: Bool) {
    let dry = tappedTown(phone: phone)
    dry.session.handleTap(at: house)
    dry.fall()
    #expect(dry.session.shownNote == nil)
    dry.session.handleTap(at: empty)
    dry.town.step()
    #expect(dry.session.shownNote?.title == "A family moved back down")
}

@MainActor
@Test("scenario: every tile with a building keeps the panel's place")
func buildingsStillCount() {
    let dry = tappedTown(phone: true)
    let road = TileCoordinate(x: 18, y: 7)
    for tile in [house, DryTown.centerSpot, road] {
        dry.session.selectedTile = tile
        #expect(dry.session.phonePanel == .callout, "\(tile)")
    }
    // A rival's building and a ruin are read-only cards, but cards.
    dry.session.world.buildings[dry.house]?.owner = .rival(1)
    dry.session.selectedTile = house
    #expect(dry.session.phonePanel == .callout)
    dry.session.world.buildings[dry.house] = Building(
        id: dry.house, kind: .ruins, anchor: house, state: .operational, ruinOf: .house
    )
    #expect(dry.session.phonePanel == .callout)
}

@MainActor
@Test("scenario: Escape pauses at once over empty ground")
func escapeSkipsAnEmptySelection() {
    let dry = tappedTown(phone: false)
    var state = StepBackState(rail: dry.session.buildRail, inspectorExpanded: false)
    dry.session.handleTap(at: house)
    CityRootView.stepBack(session: dry.session, state: &state)
    #expect(dry.session.selectedTile == nil)
    #expect(!dry.session.isPaused)
    dry.session.handleTap(at: empty)
    CityRootView.stepBack(session: dry.session, state: &state)
    #expect(dry.session.isPaused)
}

@MainActor
@Test("scenario: the remote's Back pauses at once over empty ground")
func backSkipsAnEmptySelection() {
    let dry = tappedTown(phone: false)
    var mapper = RemoteInputMapper()
    dry.session.handleTap(at: empty)
    _ = mapper.handle(.back, at: 0, session: dry.session)
    #expect(dry.session.isPaused)
}

@MainActor
@Test("scenario: To the market takes the town center's card over an empty selection", arguments: [true, false])
func marketTakesACardOverEmptyGround(phone: Bool) {
    let dry = tappedTown(phone: phone)
    dry.session.handleTap(at: empty)
    dry.session.follow(.market(dry.center), animated: false)
    #expect(dry.session.selectedTile == DryTown.centerSpot)
    #expect(dry.session.marketVisit != nil)
}

@MainActor
@Test("scenario: an empty selection does not close the stocks as the screen turns into an iPhone's")
func stocksStayOverAnEmptySelection() {
    let dry = tappedTown(phone: false)
    dry.session.handleTap(at: empty)
    dry.session.toggleStocks()
    #expect(dry.session.hud.isStocksTrayOpen)
    dry.session.adopt(HUDLayout(placement: .bottomDock, idiom: .phone))
    #expect(dry.session.hud.isStocksTrayOpen)
}

@MainActor
@Test("scenario: the Undo pill and the route banner show over an empty selection")
func pillAndRouteBannerShow() {
    let dry = tappedTown(phone: true)
    dry.session.undoIdiom = .phone
    dry.session.confirmsBuildingPlacement = false
    dry.session.hud.collapseFirstSteps()
    dry.session.selectedTool = .place(.road)
    dry.session.handleTap(at: TileCoordinate(x: 23, y: 7))
    dry.town.step()
    dry.session.selectedTool = .inspect
    dry.session.homeRoutes.banner = RouteBanner(title: "On its way", text: "", undo: nil, ship: nil)
    #expect(dry.session.visibleUndoPill != nil, "the road offers an undo")
    dry.session.handleTap(at: house)
    #expect(dry.session.visibleUndoPill == nil)
    #expect(dry.session.routeBanner == nil)
    dry.session.handleTap(at: empty)
    #expect(dry.session.visibleUndoPill != nil)
    #expect(dry.session.routeBanner != nil)
    dry.session.ageRouteBanner()
    #expect(dry.session.routeBanner != nil)
}
