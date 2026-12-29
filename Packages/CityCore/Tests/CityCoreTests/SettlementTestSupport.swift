@testable import CityCore

/// Small seas for the settlement tests: home under the map's centre, an island
/// a short sail east and one a long sail west, both to settle.
enum SettlingSea {
    static let width = 64
    /// Islands are numbered by their first tile, row by row: home starts a
    /// row higher than the other two.
    static let home: IslandID = 1, far: IslandID = 2, near: IslandID = 3
    static let homeCenter = TileCoordinate(x: 30, y: 14)
    static let nearSite = TileCoordinate(x: 45, y: 15), farSite = TileCoordinate(x: 5, y: 15)
    static let dock = TileCoordinate(x: 32, y: 2)
    /// A pond on the home island, from which no ship gets out.
    static let pond = TileCoordinate(x: 34, y: 12)

    static func world(dock: TileCoordinate = dock, money: Int64 = 50000) -> World {
        var world = World.fixtureWithTerrain(width: width, height: 32, fill: .water, seed: 0x5E7)
        for (xs, ys) in [(27 ... 37, 10 ... 22), (42 ... 50, 11 ... 21), (2 ... 10, 11 ... 21)] {
            for y in ys {
                for x in xs {
                    world.terrainGrid[y * width + x] = .grass
                }
            }
        }
        world.terrainGrid[pond.y * width + pond.x] = .water
        world.islands = IslandDetector.detectIslands(
            width: width, height: 32, terrain: world.terrainGrid, mapHeightForClimate: 32, seed: world.seed
        )
        world.economy.balance = money
        world.islandGame = IslandGame(colonyIslandID: nil)
        world.islandGame?.islandsToSettle = [
            IslandToSettle(islandID: far, townCenterSite: farSite),
            IslandToSettle(islandID: near, townCenterSite: nearSite)
        ]
        world.testPlace(.townCenter, at: homeCenter, owner: .player)
        world.addShip(at: dock, owner: .player)
        world.planVoyages()
        return world
    }
}

extension World {
    /// Ticks until the voyage is over, however it ends.
    @discardableResult
    mutating func sailOut() -> [WorldEvent] {
        var events: [WorldEvent] = []
        for _ in 0 ..< 3000 where settlerVoyage != nil {
            events += testRun(ticks: 1)
        }
        return events
    }

    /// Sends the settlers to the island on offer.
    mutating func sendSettlers() {
        guard let offer = settlementOffer else { return }
        enqueue(.settleIsland(offer.islandID))
        testRun(ticks: 1)
    }

    var playerShips: [Ship] {
        ships.values.filter { $0.owner == .player }.sorted { $0.id.raw < $1.id.raw }
    }
}
