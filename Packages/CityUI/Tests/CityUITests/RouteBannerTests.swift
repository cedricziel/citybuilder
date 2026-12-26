import Testing
@testable import CityCore
@testable import CityUI

// The banner of a new home route. Spec: `platform-shells` / A new home route
// is announced.

@MainActor
struct RouteBannerTests {
    private func routeID(_ town: PortTown) throws -> RouteID {
        try #require(town.session.world.homeRoute(from: town.colonyPort)).id
    }

    @Test("scenario: the banner says when the hops arrive")
    func saysWhen() {
        let text = RouteBanner.arrivalText(good: .hops, from: "Kelpwall", to: "Ashford", ticks: 200)
        #expect(text == "Your ship carries hops from Kelpwall to Ashford, again and again. "
            + "First load home in about 20 seconds. To stop it, tap the port.")
    }

    @Test("a voyage of one second is counted as one")
    func oneSecond() {
        let text = RouteBanner.arrivalText(good: .wood, from: "Kelpwall", to: "Ashford", ticks: 3)
        #expect(text.contains("in about 1 second."))
    }

    @Test("a new route is announced once the command has run")
    func announced() throws {
        let town = PortTown()
        town.store(12, .hops)
        _ = town.open()
        town.session.bringHome(.hops)
        #expect(town.session.routeBanner == nil)
        town.session.step()
        let banner = try #require(town.session.routeBanner)
        let ticks = try #require(town.session.world.ticksToNextLanding(on: routeID(town)))
        #expect(banner.title == "Hops are on their way")
        #expect(banner.text == RouteBanner.arrivalText(good: .hops, from: town.colonyName, to: town.homeName, ticks: ticks))
        #expect(banner.ship == EntityID(raw: 9000))
    }

    @Test("scenario: undo takes the route back")
    func undoNewRoute() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let route = try routeID(town)
        town.session.undoHomeRoute()
        #expect(town.session.world.pendingCommands == [.deleteRoute(id: route)])
        #expect(town.session.routeBanner == nil)
    }

    @Test("undo takes an added good off the route and leaves the rest")
    func undoAddedGood() {
        let town = PortTown()
        town.store(12, .hops)
        town.store(20, .wood)
        town.bring(.hops)
        town.bring(.wood)
        #expect(town.session.routeBanner?.title == "Wood is on its way")
        town.session.undoHomeRoute()
        #expect(town.session.world.pendingCommands == [.leaveHomeGood(port: town.colonyPort, good: .wood)])
    }

    @Test("two goods before the next tick: undo takes back the last one only")
    func twoBeforeATick() {
        let town = PortTown()
        town.store(12, .hops)
        town.store(20, .wood)
        _ = town.open()
        town.session.bringHome(.hops)
        _ = town.open()
        town.session.bringHome(.wood)
        town.session.step()
        town.session.undoHomeRoute()
        #expect(town.session.world.pendingCommands == [.leaveHomeGood(port: town.colonyPort, good: .wood)])
    }

    @Test("a banner says what came in the way")
    func somethingCameInTheWay() throws {
        let town = PortTown()
        town.store(12, .hops)
        _ = town.open()
        town.session.world.enqueue(.demolish(at: PortTown.homePortSpot))
        town.session.bringHome(.hops)
        town.session.step()
        let banner = try #require(town.session.routeBanner)
        #expect(banner.title == "Nothing sails yet")
        #expect(banner.text == "\(town.homeName) needs a port first.")
        #expect(banner.undo == nil && banner.ship == nil)
    }

    @Test("another panel puts the banner away for good")
    func yieldsToPanels() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        #expect(town.session.routeBanner != nil)
        town.session.selectedTile = PortTown.colonyPortSpot
        #expect(town.session.routeBanner == nil)
        town.session.timerFired()
        town.session.selectedTile = nil
        #expect(town.session.routeBanner == nil)
    }

    @Test("the banner leaves after 20 seconds of play, not of pause")
    func leaves() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.isPaused = true
        for _ in 0 ..< 300 {
            town.session.timerFired()
        }
        #expect(town.session.routeBanner != nil)
        town.session.isPaused = false
        for _ in 0 ..< 200 {
            town.session.timerFired()
        }
        #expect(town.session.routeBanner == nil)
    }

    @Test("follow ship moves the camera to the ship and keeps it there")
    func follows() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.followShip(now: 100)
        #expect(town.session.routeBanner == nil)
        for frame in 1 ... 120 {
            town.session.frameWillRender(now: 100 + Double(frame) / 60)
        }
        let ship = try #require(town.session.world.ships[EntityID(raw: 9000)])
        #expect(abs(town.session.world.camera.centerX - Double(ship.position.x.raw) / Double(Fixed.scale)) < 0.1)
        #expect(abs(town.session.world.camera.centerY - Double(ship.position.y.raw) / Double(Fixed.scale)) < 0.1)
    }

    @Test("following takes no snapshot, and every frame shows the camera where it is")
    func followKeepsTheSnapshot() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let start = town.session.world.camera
        town.session.followShip(now: 100)
        _ = town.session.frameSnapshot(at: 100)
        let taken = town.session.snapshotsTaken
        for frame in 1 ... 30 {
            let snapshot = town.session.frameSnapshot(at: 100 + Double(frame) / 60)
            #expect(snapshot.camera == town.session.world.camera)
        }
        #expect(town.session.world.camera != start)
        #expect(town.session.snapshotsTaken == taken)
    }

    @Test("scenario: following ends with a touch")
    func endsWithATouch() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let start = town.session.world.camera
        town.session.followShip(now: 100)
        town.session.frameWillRender(now: 100.1)
        #expect(town.session.world.camera != start)
        town.session.handlePanDelta(deltaX: 40, deltaY: 0)
        let left = town.session.world.camera
        town.session.frameWillRender(now: 100.2)
        #expect(town.session.world.camera == left)
    }

    @Test("a tap on the map ends following too")
    func endsWithATap() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.followShip(now: 100)
        #expect(town.session.shipFollow != nil)
        town.session.handleTap(at: TileCoordinate(x: 3, y: 3))
        let left = town.session.world.camera
        town.session.frameWillRender(now: 100.2)
        #expect(town.session.world.camera == left)
    }

    @Test("a finger landing on the map ends following")
    func endsWhenAFingerLands() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.followShip(now: 100)
        #expect(town.session.shipFollow != nil)
        town.session.handleTouchDown()
        #expect(town.session.shipFollow == nil)
    }

    @Test("painting a road ends following too")
    func endsWithADrag() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.followShip(now: 100)
        #expect(town.session.shipFollow != nil)
        town.session.selectTool(.place(.road))
        town.session.handleDrag(at: TileCoordinate(x: 3, y: 3))
        #expect(town.session.shipFollow == nil)
    }

    private static let ship = EntityID(raw: 9000)

    /// A town whose ship is followed from second 100 on.
    private func followed(_ state: ShipState) -> PortTown {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.world.ships[Self.ship]?.state = state
        town.session.followShip(now: 100)
        town.session.frameWillRender(now: 100.1)
        return town
    }

    @Test("scenario: a ship at sea is followed for as long as the trip takes", arguments: [
        ShipState.sailing, .returning
    ])
    func followsTheWholeTrip(state: ShipState) {
        let town = followed(state)
        town.session.frameWillRender(now: 400)
        #expect(town.session.shipFollow != nil)
    }

    @Test("scenario: following ends when the ship reaches port", arguments: [ShipState.docked, .idle])
    func endsInPort(state: ShipState) {
        let town = followed(.sailing)
        town.session.world.ships[Self.ship]?.state = state
        town.session.frameWillRender(now: 130)
        #expect(town.session.shipFollow == nil)
    }

    @Test("scenario: a ship that waits in port is followed for 20 seconds", arguments: [ShipState.docked, .idle])
    func waitsInPort(state: ShipState) {
        let town = followed(state)
        town.session.frameWillRender(now: 119.9)
        #expect(town.session.shipFollow != nil)
        town.session.frameWillRender(now: 120.1)
        #expect(town.session.shipFollow == nil)
    }

    @Test("a ship that puts out while followed is followed to the next port")
    func followsOutOfPort() {
        let town = followed(.docked)
        town.session.world.ships[Self.ship]?.state = .sailing
        town.session.frameWillRender(now: 110)
        town.session.frameWillRender(now: 200)
        #expect(town.session.shipFollow != nil)
        town.session.world.ships[Self.ship]?.state = .docked
        town.session.frameWillRender(now: 200.1)
        #expect(town.session.shipFollow == nil)
    }

    @Test("scenario: opening a panel ends following", arguments: MapPanel.allCases)
    private func endsWithAPanel(panel: MapPanel) {
        let town = followed(.sailing)
        panel.open(town.session)
        town.session.frameWillRender(now: 101)
        #expect(town.session.shipFollow == nil)
    }

    @Test("scenario: a card ends following over a selection of empty ground")
    func endsWithACardAfterAnEmptySelection() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.world.ships[Self.ship]?.state = .sailing
        town.session.selectedTile = TileCoordinate(x: 1, y: 1)
        town.session.follow(Self.ship, now: 100)
        town.session.selectedTile = PortTown.colonyPortSpot
        town.session.frameWillRender(now: 101)
        #expect(town.session.shipFollow == nil)
    }

    @Test("a panel that was open before, or closes, leaves the follow alone", arguments: MapPanel.allCases)
    private func staysWithAClosingPanel(panel: MapPanel) {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.world.ships[Self.ship]?.state = .sailing
        panel.open(town.session)
        town.session.follow(Self.ship, now: 100)
        town.session.frameWillRender(now: 101)
        #expect(town.session.shipFollow != nil)
        panel.close(town.session)
        town.session.frameWillRender(now: 102)
        #expect(town.session.shipFollow != nil)
        panel.open(town.session)
        town.session.frameWillRender(now: 103)
        #expect(town.session.shipFollow == nil)
    }
}

/// What can stand over the map.
private enum MapPanel: CaseIterable {
    case buildDrawer, stocks, tool, buildingCard, orders, ships, sheet, panelSheet

    @MainActor func open(_ session: GameSession) {
        set(session, true)
    }

    @MainActor func close(_ session: GameSession) {
        set(session, false)
    }

    @MainActor private func set(_ session: GameSession, _ isOpen: Bool) {
        switch self {
        case .buildDrawer: session.withBuildRail { isOpen ? $0.toggle(.town) : $0.close() }
        case .stocks: if session.hud.isStocksTrayOpen != isOpen { session.hud.toggleStocksTray() }
        case .tool: session.selectedTool = isOpen ? .place(.road) : .inspect
        case .buildingCard: session.selectedTile = isOpen ? PortTown.colonyPortSpot : nil
        case .orders: session.isOrdersPresented = isOpen
        case .ships: session.isRoutesPresented = isOpen
        case .sheet: session.isUnderSheet = isOpen
        case .panelSheet: session.isUnderPanelSheet = isOpen
        }
    }
}
