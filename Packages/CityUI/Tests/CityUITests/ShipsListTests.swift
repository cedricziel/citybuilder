import Testing
@testable import CityCore
@testable import CityUI

// The rows of "Ships & islands". Spec: `platform-shells` / Ships and islands,
// Routes button and route list. CityCore's `ShipsAndIslandsTests` proves the
// islands' order and every errand.

@MainActor
@Test("The list is read only while it is open, and again after a tick")
func theListIsReadWhileOpen() {
    let town = PortTown.islandGame()
    #expect(town.session.shipsList == nil)
    _ = town.openList()
    town.sail(.docked, next: 0)
    town.step(1)
    #expect(town.session.shipsList?.ships.first?.detail == "Waiting for hops")
    let read = town.session.shipsList
    town.session.isRoutesPresented = false
    town.session.world.ships[town.ship]?.state = .returning
    town.step(1)
    #expect(town.session.shipsList == read)
}

@MainActor
@Test("An island's row names it and says who lives there")
func islandRows() {
    let town = PortTown.islandGame()
    var rows = town.openList().islands
    #expect(rows.map(\.name) == [town.homeName, town.colonyName])
    #expect(rows.map(\.detail) == ["Home · 0 residents", "Your island · hops grow here"])
    #expect(rows.map(\.rivalColour) == [nil, nil])

    town.addCitizens()
    let lodge = town.addCitizens(at: TileCoordinate(x: 3, y: 3))
    let residents = Int(town.session.world.populations[lodge]?.population ?? 0)
    rows = town.openList().islands
    #expect(rows.map(\.detail) == ["Home · \(residents) residents", "\(residents) residents · hops grow here"])
}

@MainActor
@Test("A rival's island is listed once, under its town's name, in the ship's row too")
func aRivalsIslandHasOneName() {
    let town = PortTown.islandGame()
    town.sail(.docked, next: 0)
    town.settleRival()
    let list = town.openList()
    #expect(list.islands.map(\.name) == [town.homeName, "Ravenmoor"])
    #expect(list.islands.last?.detail == "Rival · buys and sells at its port")
    #expect(list.islands.last?.rivalColour == .crimson)
    #expect(list.ships.first?.detail == "Empty, in port on Ravenmoor")
}

@MainActor
@Test("scenario: a free ship is easy to spot, and says which ports are missing")
func aShipAtAnchorSaysWhatIsMissing() {
    let ready = PortTown.islandGame().openList().ships
    #expect(ready.map(\.title) == ["Ship 1"])
    #expect(ready.map(\.detail) == ["At anchor"])
    #expect(ready.first?.stop == nil)

    let one = PortTown.islandGame(colonyPort: false)
    #expect(one.openList().ships.first?.detail == "At anchor. \(one.colonyName) needs a port.")
    let two = PortTown.islandGame(homePort: false, colonyPort: false)
    #expect(two.openList().ships.first?.detail == "At anchor. \(two.homeName) and \(two.colonyName) need a port.")

    Language.$scoped.withValue(.de) {
        #expect(one.openList().ships.first?.detail == "Vor Anker. \(one.colonyName) braucht einen Hafen.")
        #expect(two.openList().ships.first?.detail == "Vor Anker. \(two.homeName) und \(two.colonyName) brauchen einen Hafen.")
    }
}

@MainActor
@Test("scenario: a ship says what it does")
func aShipSaysWhatItDoes() {
    let town = PortTown.islandGame()
    let route = town.sail(cargo: [.hops: 40])
    func detail() -> String? {
        town.openList().ships.first?.detail
    }
    #expect(detail() == "40 hops, from \(town.colonyName) to \(town.homeName)")

    town.session.world.ships[town.ship]?.cargo = [:]
    #expect(detail() == "Empty, on its way to \(town.homeName)")

    town.session.world.ships[town.ship]?.state = .docked
    town.session.world.ships[town.ship]?.waypointIdx = 0
    #expect(detail() == "Empty, in port on \(town.colonyName)")
    town.session.world.ships[town.ship]?.cargo = [.hops: 40, .planks: 20]
    #expect(detail() == "20 planks, 40 hops, in port on \(town.colonyName)")

    town.session.world.routes[route]?.state = .paused
    #expect(detail() == "Paused · 20 planks, 40 hops, in port on \(town.colonyName)")

    town.session.world.ships[town.ship]?.state = .returning
    #expect(detail() == "On its way to the nearest port")
}

@MainActor
@Test("A ship with cargo it did not load on the way names only where it goes")
func aShipWithoutAnOriginNamesOnlyItsDestination() {
    let town = PortTown.islandGame()
    town.sail(cargo: [.planks: 20])
    #expect(town.openList().ships.first?.detail == "20 planks, on its way to \(town.homeName)")
}

@MainActor
@Test("A route between two ports of one island names it once")
func aShipWithinOneIslandIsOnItsWay() {
    let town = PortTown.islandGame()
    let second = town.add(.port, at: PortTown.secondPortSpot)
    town.sail(to: second, isHome: false, cargo: [.hops: 40])
    #expect(town.openList().ships.first?.detail == "40 hops, on its way to \(town.colonyName)")
}

@MainActor
@Test("The ship of a home route has Stop, which names the ship")
func onlyAHomeRoutesShipHasStop() {
    let town = PortTown.islandGame()
    let route = town.sail()
    let stop = town.openList().ships.first?.stop
    #expect(stop?.route == route)
    #expect(stop?.isStopping == false)
    #expect(stop?.spoken == "Ship 1: Stop bringing hops to \(town.homeName)")

    let other = PortTown.islandGame()
    other.sail(isHome: false)
    #expect(other.openList().ships.first?.stop == nil)
}

@MainActor
@Test("scenario: a home route that sails is listed once")
func aHomeRouteThatSailsIsListedOnce() {
    let town = PortTown.islandGame()
    let route = town.sail()
    #expect(town.openList().routes.isEmpty)

    town.session.world.routes[route]?.state = .paused
    #expect(town.openList().routes.map(\.id) == [route])
    #expect(town.openList().ships.first?.stop != nil)

    town.session.world.routes[route]?.state = .broken(reason: .fewerThanTwoPorts)
    #expect(town.openList().routes.map(\.id) == [route])

    town.session.world.routes[route]?.state = .active
    town.session.world.ships[town.ship] = nil
    #expect(town.openList().routes.map(\.id) == [route])
}

@MainActor
@Test("A route made by hand has its row, numbered by its place among all routes")
func routeRowsKeepTheirNumbers() {
    let town = PortTown.islandGame()
    town.sail()
    let manual = EntityID(raw: town.session.world.nextEntityRaw)
    town.session.world.routes[manual] = Route(
        id: manual, waypoints: [.port(id: town.colonyPort), .port(id: town.id(at: PortTown.homePortSpot))],
        manifest: [:], speed: ShipClass.default.baseSpeed, state: .active
    )
    let rows = town.openList().routes
    #expect(rows.map(\.id) == [manual])
    #expect(rows.map(\.title) == ["Route 2"])
}

@MainActor
@Test("A route's row names a port by its island, as the planner does, never by coordinates alone")
func aRouteNamesItsPortsByIsland() throws {
    let town = PortTown.islandGame()
    let route = EntityID(raw: town.session.world.nextEntityRaw)
    town.session.world.routes[route] = Route(
        id: route, waypoints: [.port(id: town.colonyPort), .port(id: town.id(at: PortTown.homePortSpot))],
        manifest: [:], speed: ShipClass.default.baseSpeed, state: .active
    )
    #expect(town.openList().routes.first?.stops == "Your port on \(town.colonyName) → Your port on \(town.homeName)")

    // Two ports on one island are told apart as in the planner.
    town.add(.port, at: PortTown.secondPortSpot)
    let spot = PortTown.colonyPortSpot
    let stops = try #require(town.openList().routes.first?.stops)
    #expect(stops.hasPrefix("Your port on \(town.colonyName) (\(spot.x), \(spot.y)) → "))
}

@MainActor
@Test("scenario: not now leaves a way back, as the list's first row")
func notNowLeavesAWayBack() {
    let town = PortTown.islandGame()
    #expect(town.openList().wish == nil)
    town.session.isRoutesPresented = false
    town.askForLuxury()
    town.session.dismissNote()
    let wish = town.openList().wish
    #expect(wish?.title == "Your citizens want beer")
    #expect(wish?.detail == "Hops grow on \(town.colonyName)")
    #expect(wish?.spoken == "Show me \(town.colonyName)")
    #expect(wish?.islandID == town.colonyIsland)
    #expect(wish?.good == .beer)
}

@MainActor
@Test("A port, a ship or a route offers the list")
func theListIsOfferedWithAPortShipOrRoute() {
    let bare = PortTown(homePort: false, colonyPort: false, ship: false)
    #expect(!bare.session.showsRoutesButton)

    #expect(PortTown(homePort: true, colonyPort: false, ship: false).session.showsRoutesButton)
    #expect(PortTown(homePort: false, colonyPort: false, ship: true).session.showsRoutesButton)

    let routed = PortTown(homePort: false, colonyPort: false, ship: false)
    routed.session.world.routes[EntityID(raw: 1)] = Route(
        id: EntityID(raw: 1), waypoints: [], manifest: [:], speed: ShipClass.default.baseSpeed, state: .paused
    )
    #expect(routed.session.showsRoutesButton)
}

@MainActor
@Test("scenario: a ship that waits in port says what for")
func aShipThatWaitsSaysWhatFor() {
    let town = PortTown.islandGame()
    _ = town.openList()
    func detail() -> String? {
        town.step(1)
        return town.session.shipsList?.ships.first?.detail
    }
    // The colony port has no hops to give.
    town.sail(.docked, next: 0)
    #expect(detail() == "Waiting for hops")
    Language.$scoped.withValue(.de) {
        #expect(detail() == "Wartet auf Hopfen")
    }

    // The home port has no room for more.
    let home = town.id(at: PortTown.homePortSpot)
    town.sail(.docked, next: 1, cargo: [.hops: 5])
    town.store(10000, .hops, in: home)
    #expect(detail() == "Waiting: no room for hops in \(town.homeName)")
    Language.$scoped.withValue(.de) {
        #expect(detail() == "Wartet: In \(town.homeName) ist kein Platz für Hopfen")
    }

    // A full ship cannot take what the route loads.
    town.sail(.docked, next: 0, isHome: false, cargo: [.wood: ShipClass.default.capacity])
    #expect(detail() == "Waiting: the ship is full")
    Language.$scoped.withValue(.de) {
        #expect(detail() == "Wartet: Das Schiff ist voll")
    }
}

@MainActor
@Test("scenario: a ship waiting at an away port names that island and its good")
func aShipWaitingAtAnAwayPortNamesIt() {
    let town = PortTown.islandGame()
    let port = town.colonyPort
    town.store(10000, .wood, in: port)
    let route = town.sail(.docked, next: 0, isHome: false, cargo: [.wood: 5])
    town.session.world.routes[route]?.manifest[port] = [.unloadUpTo(good: .wood, qty: 5)]
    _ = town.openList()
    town.step(1)
    #expect(town.session.shipsList?.ships.first?.detail == "Waiting: no room for wood in \(town.colonyName)")
}

@MainActor
@Test("scenario: a rival that stopped buying is named as the reason")
func aShipAtARivalThatStoppedBuyingSaysSo() {
    let town = PortTown.islandGame()
    town.settleRival()
    let port = town.colonyPort
    town.session.world.buildings[port]?.owner = .rival(1)
    // A rival with this many planks buys no more.
    town.store(10000, .planks, in: town.session.world.rivals[0].townCenterID)
    let route = town.sail(.docked, next: 0, isHome: false, cargo: [.planks: 1])
    town.session.world.routes[route]?.manifest[port] = [.unloadUpTo(good: .planks, qty: 1)]
    _ = town.openList()
    town.step(1)
    #expect(town.session.shipsList?.ships.first?.detail == "Waiting: no buyer for planks")
    Language.$scoped.withValue(.de) {
        town.step(1)
        #expect(town.session.shipsList?.ships.first?.detail == "Wartet: Kein Käufer für Bretter")
    }
}
