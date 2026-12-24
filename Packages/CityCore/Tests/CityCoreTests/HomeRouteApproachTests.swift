import Foundation
import Testing
@testable import CityCore

/// The way of a ship from where it lies to its new home route.
struct HomeRouteApproachTests {
    private func isWater(_ tile: TileCoordinate, in world: World) -> Bool {
        world.terrainGrid[tile.y * world.mapWidth + tile.x] == .water
    }

    @Test("scenario: a ship behind an island sails around it")
    func shipBehindAnIsland() throws {
        var islands = TwoIslands()
        islands.store(40, .wood, in: islands.colonyPort)
        let ship = islands.addShip(x: 20, y: 13)
        islands.bringHome(.wood)
        let route = try #require(islands.world.homeRoute(from: islands.colonyPort))
        let start = Fixed2D(TileCoordinate(x: 20, y: 13))
        #expect(route.waypoints.allSatisfy {
            islands.world.segmentCrossesLand(from: start, to: islands.world.waypointPosition($0))
        }, "the ship can reach no stop in a straight line")

        for _ in 0 ..< 2000 where islands.world.ships[ship]?.cargo.isEmpty == true {
            islands.run(1)
            let now = try #require(islands.world.ships[ship]).position.tile
            #expect(isWater(now, in: islands.world), "over land at \(now)")
        }
        let docked = try #require(islands.world.ships[ship])
        #expect(docked.cargo == [.wood: 40])
        #expect(docked.position == islands.world.waypointPosition(.port(id: islands.colonyPort)))
    }

    @Test("a ship stays on water for a round trip, wherever it starts")
    func waterFromEveryStart() throws {
        for y in stride(from: 0, to: 16, by: 3) {
            for x in stride(from: 0, to: 40, by: 5) {
                let start = TileCoordinate(x: x, y: y)
                var islands = TwoIslands()
                guard isWater(start, in: islands.world) else { continue }
                islands.store(40, .wood, in: islands.colonyPort)
                let ship = islands.addShip(x: Int32(x), y: Int32(y))
                islands.bringHome(.wood)
                var dry: [TileCoordinate] = []
                for _ in 0 ..< 900 {
                    islands.run(1)
                    let now = try #require(islands.world.ships[ship]).position.tile
                    if !isWater(now, in: islands.world) { dry.append(now) }
                }
                #expect(dry.isEmpty, "from \(start) over land at \(dry.prefix(3))")
            }
        }
    }

    @Test("scenario: a ship on a lake is not free")
    func shipOnALake() {
        var islands = TwoIslands()
        islands.store(12, .hops, in: islands.colonyPort)
        islands.world.terrainGrid[6 * islands.world.mapWidth + 18] = .water
        islands.addShip(1000, x: 18, y: 6)
        #expect(islands.world.homeOffer(from: islands.colonyPort).obstacle == .noFreeShip)
        let before = islands.world
        islands.bringHome(.hops)
        #expect(islands.world == before)

        let seagoing = islands.addShip(2000)
        #expect(islands.world.homeOffer(from: islands.colonyPort).obstacle == nil)
        islands.bringHome(.hops)
        #expect(islands.world.ships[seagoing]?.routeID != nil)
        #expect(islands.world.ships[EntityID(raw: 1000)]?.routeID == nil)
    }

    @Test("a save on the way to the route sails on the same way")
    func saveOnTheWay() throws {
        var islands = TwoIslands()
        islands.store(40, .wood, in: islands.colonyPort)
        islands.addShip(x: 20, y: 13)
        islands.bringHome(.wood)
        islands.run(20)
        var loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(islands.world))
        #expect(loaded == islands.world)
        for _ in 0 ..< 1000 {
            _ = loaded.tick()
        }
        islands.run(1000)
        #expect(loaded == islands.world)
    }
}
