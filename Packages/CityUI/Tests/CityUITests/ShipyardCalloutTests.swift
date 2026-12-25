import Testing
@testable import CityCore
@testable import CityUI

// Spec: openspec/changes/build-ships-to-order, `platform-shells` / A port leads to the shipyard
// the player has.

/// A colony whose only ship brings hops home, a second port there, and a shipyard at home.
@MainActor
private struct BusyTown {
    let town = PortTown()
    let yard: EntityID
    let site: TileCoordinate

    init(ordered: Bool) throws {
        town.store(12, .hops)
        town.bring(.hops)
        let second = town.add(.port, at: PortTown.secondPortSpot)
        town.store(5, .wood, in: second)
        site = try #require(town.open(PortTown.secondPortSpot)?.showMe?.site)
        yard = town.add(.shipyard, at: site)
        town.session.world.buildings[yard]?.awaitsShipOrder = !ordered
    }

    var section: PortHomeSection? {
        town.open(PortTown.secondPortSpot)
    }
}

@MainActor
struct ShipyardCalloutTests {
    @Test("scenario: the callout sends the player to order")
    func sendsThePlayerToOrder() throws {
        let busy = try BusyTown(ordered: false)
        let section = try #require(busy.section)
        #expect(section.message == "Your ship is busy with the hops from \(busy.town.colonyName). Order another one at your shipyard.")
        let showMe = try #require(section.showMe)
        #expect(showMe.title == "Show me the shipyard")

        busy.town.session.showSite(showMe, animated: false)
        #expect(busy.town.session.selectedTile == busy.site)
        #expect(busy.town.centre == busy.site)
        #expect(busy.town.session.buildRail.openDrawer == nil)
        #expect(busy.town.session.inspector.shipyard?.title == "Order a ship")
    }

    @Test("scenario: the callout knows of the order")
    func knowsOfTheOrder() throws {
        let busy = try BusyTown(ordered: true)
        #expect(busy.section?.message
            == "Your ship is busy with the hops from \(busy.town.colonyName). Another one is on order at your shipyard.")
        #expect(busy.section?.showMe?.title == "Show me the shipyard")
    }

    @Test("an order that waits while paused counts, though the port's answer is cached")
    func waitingOrderCounts() throws {
        let busy = try BusyTown(ordered: false)
        busy.town.session.isPaused = true
        _ = busy.section
        let asks = busy.town.session.homeCallouts.asks
        busy.town.session.world.enqueue(.orderShip(busy.yard, true))
        #expect(busy.town.session.portHomeSection?.message?.hasSuffix("Another one is on order at your shipyard.") == true)
        #expect(busy.town.session.homeCallouts.asks == asks)
    }

    @Test("a yard still being built has a ship on order")
    func yardBeingBuilt() throws {
        let busy = try BusyTown(ordered: true)
        busy.town.session.world.buildings[busy.yard]?.state = .constructing
        #expect(busy.section?.message?.hasSuffix("Another one is on order at your shipyard.") == true)
    }

    @Test("with several ships, all of them busy")
    func allBusy() throws {
        let busy = try BusyTown(ordered: false)
        let id = EntityID(raw: 9500)
        busy.town.session.world.ships[id] = Ship(
            id: id, position: Fixed2D(TileCoordinate(x: 12, y: 2)), heading: .zero,
            routeID: busy.town.session.world.routes.keys.first, waypointIdx: 0, cargo: [:], state: .sailing, shipClass: .default
        )
        #expect(busy.section?.message == "All ships are busy. Order another one at your shipyard.")
        busy.town.session.world.buildings[busy.yard]?.awaitsShipOrder = false
        #expect(busy.section?.message == "All ships are busy. Another one is on order at your shipyard.")
    }

    @Test("with no ship at all")
    func noShip() throws {
        let busy = try BusyTown(ordered: false)
        busy.town.session.world.ships = [:]
        #expect(busy.section?.message == "You have no ship yet. Order one at your shipyard.")
        #expect(busy.section?.showMe?.title == "Show me the shipyard")
        busy.town.session.world.buildings[busy.yard]?.awaitsShipOrder = false
        #expect(busy.section?.message == "You have no ship yet. One is on order at your shipyard.")
    }

    @Test("a refused order's banner says what the callout says")
    func bannerNamesTheShipyard() throws {
        let busy = try BusyTown(ordered: false)
        let order = HomeRouteState.Pending(port: busy.town.id(at: PortTown.secondPortSpot), good: .wood, joins: false)
        #expect(RouteBanner.answer(to: order, in: busy.town.session.world).text == busy.section?.message)
    }

    @Test("the callout in German")
    func german() throws {
        let busy = try BusyTown(ordered: false)
        try Language.$scoped.withValue(.de) {
            let section = try #require(busy.section)
            #expect(section.message
                == "Dein Schiff holt gerade Hopfen aus \(busy.town.colonyName). Bestelle ein weiteres in deiner Werft.")
            #expect(section.showMe?.title == "Werft zeigen")
        }
        busy.town.session.world.buildings[busy.yard]?.awaitsShipOrder = false
        busy.town.session.world.ships = [:]
        Language.$scoped.withValue(.de) {
            #expect(busy.section?.message == "Du hast noch kein Schiff. Eins ist in deiner Werft bestellt.")
        }
    }
}
