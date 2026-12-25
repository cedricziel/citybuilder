import Testing
@testable import CityCore
@testable import CityUI

// What a tap in "Ships & islands" does. Spec: `platform-shells` / Ships and
// islands, Sailing steps.

@MainActor
@Test("The wish's button closes the list, goes to the island and shows the steps, also after ✕")
func theWishLeadsToTheIsland() throws {
    let town = PortTown.islandGame()
    town.askForLuxury()
    town.session.dismissNote()
    #expect(town.session.sailingCard == nil)
    var wish = try #require(town.openList().wish)

    town.session.showWish(wish, animated: false)
    #expect(!town.session.isRoutesPresented)
    #expect(town.centre == town.session.world.harbour(on: town.colonyIsland))
    #expect(town.session.sailingCard?.met == [.port])

    town.session.hideSailingCard()
    #expect(town.session.sailingCard == nil)
    town.add(.port, at: PortTown.secondPortSpot)
    wish = try #require(town.openList().wish)
    town.session.showWish(wish, animated: false)
    #expect(town.session.sailingCard?.met == [.port])
}

@MainActor
@Test("scenario: an island is two taps away")
func anIslandIsTwoTapsAway() throws {
    let town = PortTown.islandGame()
    let island = try #require(town.openList().islands.last)
    town.session.showIsland(island, animated: false)
    #expect(!town.session.isRoutesPresented)
    #expect(town.centre == island.focus)
}

@MainActor
@Test("A ship's row follows that ship, not the banner's")
func aShipsRowFollowsThatShip() {
    let town = PortTown.islandGame()
    town.bring(.hops)
    town.store(40, .hops)
    town.bring(.hops)
    let other = EntityID(raw: 9001)
    town.session.world.ships[other] = Ship(
        id: other, position: Fixed2D(TileCoordinate(x: 14, y: 2)), heading: .zero, routeID: nil,
        waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
    )
    #expect(town.openList().ships.map(\.title) == ["Ship 1", "Ship 2"])
    town.session.followFromList(other, now: 100)
    #expect(!town.session.isRoutesPresented)
    #expect(town.session.shipFollow?.ship == other)
    #expect(town.session.routeBanner == nil)
}

@MainActor
@Test("scenario: the list stops a route, and stays open")
func theListStopsARoute() {
    let town = PortTown.islandGame()
    let route = town.sail()
    _ = town.openList()

    town.session.stopFromList(route)
    #expect(town.session.world.pendingCommands == [.deleteRoute(id: route)])
    #expect(town.session.isRoutesPresented)
    // The order waits while the game is paused, and the button says so.
    #expect(town.session.shipsList?.ships.first?.stop?.isStopping == true)

    town.step(1)
    #expect(town.session.world.routes[route] == nil)
    #expect(town.session.shipsList?.ships.first?.stop == nil)
}

@MainActor
@Test("Plan a route yourself closes the list and starts route mode")
func planARouteStartsRouteMode() {
    let town = PortTown.islandGame()
    _ = town.openList()
    town.session.planRoute()
    #expect(!town.session.isRoutesPresented)
    #expect(town.session.routeAuthoring != nil)
}
