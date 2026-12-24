import Testing
@testable import CityCore

// Spec: `sea-transport` / A place at the shore, What a port can bring home,
// Take a good off a home route.

struct ShoreSiteTests {
    private static let colonyTown = TileCoordinate(x: 3, y: 3)

    /// The colony with a town center near its north-west corner.
    private func colony() throws -> (world: World, island: IslandID) {
        var islands = TwoIslands()
        islands.world = World.twoIslandsFixture()
        islands.add(.townCenter, at: Self.colonyTown)
        return try (islands.world, #require(islands.world.islandID(at: Self.colonyTown)))
    }

    @Test("scenario: the place nearest the town by road")
    func nearestByRoad() throws {
        let (world, island) = try colony()
        for kind in [BuildingKind.port, .shipyard] {
            let site = try #require(world.freeShoreSite(for: kind, on: island))
            #expect(world.siteRejection(kind, at: site, for: .player, tileToIsland: world.tileToIslandMap()) == nil)
            #expect(world.islandID(for: kind, at: site, tileToIsland: world.tileToIslandMap()) == island)
            #expect(site.x <= 6 && site.y <= 6, "\(kind) at \(site) is far from the town")
        }
    }

    @Test("a taken place gives the next one")
    func takenPlace() throws {
        var (world, island) = try colony()
        let first = try #require(world.freeShoreSite(for: .port, on: island))
        world.pendingCommands.append(.place(.shipyard, at: first))
        _ = world.tick()
        let next = try #require(world.freeShoreSite(for: .port, on: island))
        #expect(next != first)
        #expect(world.canPlace(.port, at: next) == .allowed)
    }

    @Test("scenario: a port that stands is the harbour")
    func harbourIsThePort() throws {
        var islands = TwoIslands()
        let colony = try #require(islands.world.islandID(at: Self.colonyTown))
        #expect(islands.world.harbour(on: colony) == TwoIslands.colonyPortSpot)
        islands.world = World.twoIslandsFixture()
        #expect(islands.world.harbour(on: colony) == islands.world.freeShoreSite(for: .port, on: colony))
    }

    @Test("no place on an island without a coast to build on")
    func noPlace() throws {
        var (world, island) = try colony()
        for (index, kind) in world.terrainGrid.enumerated() where kind == .water {
            world.terrainGrid[index] = .grass
        }
        #expect(world.freeShoreSite(for: .port, on: island) == nil)
    }

    // MARK: - The callout's other answers

    @Test("scenario: what sails is not offered again")
    func whatSails() {
        var islands = TwoIslands()
        let ship = islands.addShip()
        islands.store(12, .hops, in: islands.colonyPort)
        islands.store(20, .wood, in: islands.colonyPort)
        #expect(islands.world.homeOffer(from: islands.colonyPort).voyage == nil)
        islands.bringHome(.hops)
        let offer = islands.world.homeOffer(from: islands.colonyPort)
        #expect(offer.home == islands.world.homeIslandID(in: islands.world.tileToIslandMap()))
        #expect(offer.goods == [.init(good: .wood, waiting: 20)])
        #expect(offer.voyage?.goods == [.hops])
        #expect(offer.voyage?.ship == ship)
        #expect(offer.voyage?.island == islands.world.islandID(at: Self.colonyTown))
        #expect(offer.obstacle == nil && offer.busy == nil)
    }

    @Test("scenario: the only ship is busy elsewhere")
    func busyShip() throws {
        var islands = TwoIslands()
        islands.addShip()
        islands.store(12, .hops, in: islands.colonyPort)
        islands.bringHome(.hops)
        let second = islands.add(.port, at: TileCoordinate(x: 8, y: 11))
        let offer = islands.world.homeOffer(from: second)
        #expect(offer.obstacle == .noFreeShip)
        #expect(try #require(offer.busy) == islands.world.homeOffer(from: islands.colonyPort).voyage)

        islands.addShip(9500)
        islands.world.ships[EntityID(raw: 9500)]?.routeID = offer.busy?.route
        #expect(islands.world.homeOffer(from: second).busy == nil, "two ships: all are busy")
    }

    @Test("scenario: the time to the first load")
    func timeToFirstLoad() throws {
        for start in [(x: Int32(12), y: Int32(2)), (x: 20, y: 13)] {
            var islands = TwoIslands()
            islands.addShip(x: start.x, y: start.y)
            islands.store(40, .hops, in: islands.colonyPort)
            islands.bringHome(.hops)
            let route = try #require(islands.world.homeRoute(from: islands.colonyPort)).id
            let promised = try #require(islands.world.ticksToNextLanding(on: route))
            var ticks = 0
            while islands.stock(.hops, in: islands.homePort) == 0, ticks < 3000 {
                islands.run(1)
                ticks += 1
            }
            #expect(abs(ticks - promised) <= 5, "promised \(promised), took \(ticks)")
        }
    }

    @Test("a ship on its way home brings the next load after another round")
    func timeToTheNextLoad() throws {
        var islands = TwoIslands()
        let ship = islands.addShip()
        islands.store(40, .hops, in: islands.colonyPort)
        islands.bringHome(.hops)
        let route = try #require(islands.world.homeRoute(from: islands.colonyPort)).id
        while islands.world.ships[ship]?.cargo.isEmpty == true {
            islands.run(1)
        }
        islands.store(40, .hops, in: islands.colonyPort)
        let promised = try #require(islands.world.ticksToNextLanding(on: route))
        var ticks = 0
        while islands.stock(.hops, in: islands.homePort) < 41, ticks < 3000 {
            islands.run(1)
            ticks += 1
        }
        #expect(abs(ticks - promised) <= 5, "promised \(promised), took \(ticks)")

        islands.world.routes[route]?.isHomeRoute = false
        #expect(islands.world.ticksToNextLanding(on: route) == nil, "an ordinary route has no such time")
    }

    @Test("scenario: taking a good off leaves the others")
    func takingAGoodOff() {
        var islands = TwoIslands()
        islands.addShip()
        islands.store(12, .hops, in: islands.colonyPort)
        islands.store(20, .wood, in: islands.colonyPort)
        islands.bringHome(.hops)
        let before = islands.world.routes
        islands.bringHome(.wood)
        var events: [WorldEvent] = []
        islands.world.apply(.leaveHomeGood(port: islands.colonyPort, good: .wood), events: &events)
        #expect(islands.world.routes == before)
        islands.world.apply(.leaveHomeGood(port: islands.colonyPort, good: .wood), events: &events)
        #expect(islands.world.routes == before, "a good that is not on the route changes nothing")
        islands.world.apply(.leaveHomeGood(port: islands.colonyPort, good: .hops), events: &events)
        #expect(islands.world.routes.isEmpty)
    }
}
