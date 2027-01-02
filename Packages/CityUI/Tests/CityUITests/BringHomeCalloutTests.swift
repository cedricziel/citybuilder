import Testing
@testable import CityCore
@testable import CityUI

// The port's callout. Spec: `platform-shells` / Bring home from a port, A port
// shows and stops its home route, A port leads past what stands in the way,
// Show me lands where a port can stand.

@MainActor
struct BringHomeCalloutTests {
    @Test("a port that starts in the sea still names its island")
    func portOnAWestShore() {
        let town = PortTown()
        town.add(.port, at: TileCoordinate(x: 1, y: 4))
        #expect(town.open(TileCoordinate(x: 2, y: 4))?.place == "\(town.colonyName), your island")
    }

    @Test("scenario: two taps bring hops home")
    func twoTaps() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.session.handleTap(at: PortTown.colonyPortSpot)
        let section = try #require(town.session.portHomeSection)
        #expect(section.heading == "Bring home to \(town.homeName)")
        let main = try #require(section.main)
        #expect(main.title == "Bring hops home")
        #expect(main.waiting == "12 waiting")
        #expect(main.spoken == "Bring hops home to \(town.homeName), 12 waiting")
        town.session.bringHome(main.good)
        #expect(town.session.world.pendingCommands == [.bringHome(port: town.colonyPort, good: .hops)])
        #expect(town.session.selectedTile == nil)
    }

    @Test("scenario: the button names what is there")
    func namesWhatIsThere() throws {
        let town = PortTown()
        town.store(20, .wood)
        let section = try #require(town.open())
        #expect(section.main?.title == "Bring wood home")
        #expect(section.others.isEmpty)
    }

    @Test("more goods are listed beside the main button, the luxury first")
    func otherGoods() throws {
        let town = PortTown()
        town.store(20, .wood)
        town.store(12, .hops)
        let section = try #require(town.open())
        #expect(section.main?.good == .hops)
        #expect(section.others.map(\.good) == [.wood])
        #expect(section.others.first?.menuTitle == "Wood · 20 waiting")
    }

    @Test("scenario: a port at home keeps its callout")
    func homePort() {
        let town = PortTown()
        town.store(12, .hops)
        #expect(town.open(PortTown.homePortSpot) == nil)
    }

    @Test("a port on another island names its island")
    func placeLine() {
        let town = PortTown()
        #expect(town.open()?.place == "\(town.colonyName), your island")
    }

    @Test("scenario: the port says what sails")
    func whatSails() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.world.ships[EntityID(raw: 9000)]?.cargo = [.hops: 40]
        let section = try #require(town.open())
        let voyage = try #require(section.voyage)
        #expect(voyage.title == "Hops sail to \(town.homeName)")
        #expect(voyage.detail == "Ship 1 · 40 hops on board")
        #expect(voyage.stopSpoken == "Stop bringing hops to \(town.homeName)")
        #expect(section.main?.good != .hops)
        #expect(section.others.allSatisfy { $0.good != .hops })
        #expect(section.heading == nil)
    }

    @Test("scenario: the port says that home has no room")
    func noRoomAtHome() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let home = town.id(at: PortTown.homePortSpot)
        town.store(10000, .hops, in: home)
        let ship = EntityID(raw: 9000)
        town.session.world.ships[ship]?.cargo = [.hops: 40]
        town.session.world.ships[ship]?.state = .docked
        let route = try #require(town.session.world.routes.values.first)
        town.session.world.ships[ship]?.waypointIdx = try #require(route.waypoints.firstIndex(of: .port(id: home)))
        town.session.step()
        #expect(town.open()?.voyage?.detail == "Waiting: no room for hops in \(town.homeName)")
    }

    @Test("an empty ship says so")
    func emptyShip() {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.session.world.ships[EntityID(raw: 9000)]?.cargo = [:]
        #expect(town.open()?.voyage?.detail == "Ship 1 · nothing on board")
    }

    @Test("scenario: stop ends the route")
    func stop() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let voyage = try #require(town.open()?.voyage)
        town.session.stopHomeRoute(voyage.route)
        #expect(town.session.world.pendingCommands == [.deleteRoute(id: voyage.route)])
        town.session.step()
        let after = try #require(town.session.portHomeSection)
        #expect(after.voyage == nil)
        #expect(after.main?.title == "Bring hops home")
    }

    @Test("stop stays pressed until its order runs, so a tap shows while paused")
    func stopWaitsForItsOrder() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let voyage = try #require(town.open()?.voyage)
        #expect(!voyage.isStopping)
        town.session.stopHomeRoute(voyage.route)
        #expect(town.session.portHomeSection?.voyage?.isStopping == true)
        town.session.step()
        #expect(town.session.portHomeSection?.voyage == nil)
    }

    @Test("scenario: more goods join the ship")
    func joins() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        town.store(28, .wood)
        let section = try #require(town.open())
        #expect(section.main?.title == "Bring wood home too")
        #expect(section.main?.waiting == "28 waiting")
        #expect(section.message == nil)
    }

    @Test("scenario: a busy ship is no error")
    func busyShip() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let second = town.add(.port, at: PortTown.secondPortSpot)
        town.store(5, .wood, in: second)
        let section = try #require(town.open(PortTown.secondPortSpot))
        #expect(section.message == "Your ship is busy with the hops from \(town.colonyName). A shipyard at home builds you another one.")
        #expect(section.showMe?.title == "Show me a place for a shipyard")
        #expect(section.showMe?.kind == .shipyard)
        #expect(section.main == nil)
        // The ship adds no error: the fixture's second port only has no road.
        #expect(town.session.inspector.problem == "No road: connect it to a road")
    }

    @Test("all ships busy and no ship at all read differently")
    func shipLines() {
        let none = PortTown(ship: false)
        none.store(12, .hops)
        #expect(none.open()?.message == "You have no ship yet.")

        let busy = PortTown()
        busy.store(12, .hops)
        busy.bring(.hops)
        let id = EntityID(raw: 9500)
        busy.session.world.ships[id] = Ship(
            id: id, position: Fixed2D(TileCoordinate(x: 12, y: 2)), heading: .zero,
            routeID: busy.session.world.routes.keys.first, waypointIdx: 0, cargo: [:], state: .sailing, shipClass: .default
        )
        busy.add(.port, at: PortTown.secondPortSpot)
        #expect(busy.open(PortTown.secondPortSpot)?.message == "All ships are busy. A shipyard at home builds you another one.")
    }

    @Test("scenario: a missing home port is one tap away")
    func missingHomePort() throws {
        let town = PortTown(homePort: false)
        town.store(12, .hops)
        let section = try #require(town.open())
        #expect(section.message == "\(town.homeName) needs a port first.")
        let showMe = try #require(section.showMe)
        #expect(showMe.title == "Show me")
        town.session.showSite(showMe, animated: false)
        let centre = town.centre
        #expect(centre == showMe.site)
        #expect(town.session.world.canPlace(.port, at: centre) == .allowed)
        #expect(town.session.buildRail.openDrawer == BuildCategory.of(.port))
        #expect(town.session.buildRail.leadingTile == .building(.port))
        #expect(town.session.selectedTile == nil)
    }

    @Test("scenario: no shipyard before the ship is full")
    func noShipyardForOwnRoute() throws {
        let town = PortTown()
        town.store(12, .hops)
        town.bring(.hops)
        let section = try #require(town.open())
        #expect(section.showMe == nil)
        #expect(section.message == nil)
    }

    @Test("scenario: kelpwall opens at the shore")
    func opensAtTheShore() throws {
        let town = PortTown()
        town.session.world.enqueue(.demolish(at: PortTown.colonyPortSpot))
        town.session.step()
        let colony = try #require(town.session.world.islandID(at: TileCoordinate(x: 3, y: 7)))
        town.session.showHarbour(on: colony, animated: false)
        let centre = town.centre
        #expect(town.session.world.canPlace(.port, at: centre) == .allowed)
    }

    @Test("scenario: an existing port is shown")
    func showsThePort() throws {
        let town = PortTown()
        let colony = try #require(town.session.world.islandID(at: TileCoordinate(x: 3, y: 7)))
        town.session.showHarbour(on: colony, animated: false)
        let centre = town.centre
        #expect(town.session.world.occupiedTiles[centre] == town.colonyPort)
    }

    @Test("the sea is not searched again while nothing changes")
    func cached() {
        let town = PortTown()
        town.store(12, .hops)
        _ = town.open()
        let asks = town.session.homeCallouts.asks
        for _ in 0 ..< 20 {
            _ = town.session.portHomeSection
        }
        #expect(town.session.homeCallouts.asks == asks)
    }

    @Test("the port is asked again when a ship changes")
    func refreshesOnShips() {
        let town = PortTown(ship: false)
        town.store(12, .hops)
        #expect(town.open()?.message == "You have no ship yet.")
        let id = EntityID(raw: 9000)
        town.session.world.ships[id] = Ship(
            id: id, position: Fixed2D(TileCoordinate(x: 12, y: 2)), heading: .zero, routeID: nil,
            waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
        )
        #expect(town.session.portHomeSection?.main?.title == "Bring hops home")
    }

    @Test("the waiting amount follows the stores within a second of play")
    func refreshesAmounts() {
        let town = PortTown()
        town.store(12, .hops)
        _ = town.open()
        town.store(3, .hops)
        for _ in 0 ..< 10 {
            town.session.step()
        }
        #expect(town.session.portHomeSection?.main?.waiting == "15 waiting")
    }
}
