import Foundation

/// Test helpers for home routes, shared by the tests and the determinism gate.
public extension World {
    /// Two grass islands in open water: home under the map's centre, and a
    /// colony west of it.
    internal static func twoIslandsFixture() -> World {
        var world = fixtureWithTerrain(width: 40, height: 16, fill: .water, seed: 0x5EA)
        let islands = [(xs: 2 ... 8, ys: 2 ... 13), (xs: 16 ... 24, ys: 4 ... 11)]
        for (xs, ys) in islands {
            for y in ys {
                for x in xs {
                    world.terrainGrid[y * world.mapWidth + x] = .grass
                }
            }
        }
        world.islands = IslandDetector.detectIslands(
            width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid,
            mapHeightForClimate: world.mapHeight, seed: world.seed
        )
        world.economy.credit(100_000)
        world.seedUnlimitedTestInventory()
        return world
    }

    /// A ship that brings wood and hops home around the home island. The wood
    /// waits in a warehouse, so carriers fetch it to the port.
    static func homeRouteFixture() -> World {
        var world = twoIslandsFixture()
        let colonyPort = TileCoordinate(x: 8, y: 7), store = TileCoordinate(x: 4, y: 4)
        let sites: [(BuildingKind, TileCoordinate)] = [
            (.port, colonyPort), (.port, TileCoordinate(x: 24, y: 7)), (.warehouse, store), (.hopGarden, TileCoordinate(x: 5, y: 7)),
            (.road, TileCoordinate(x: 7, y: 6)), (.road, TileCoordinate(x: 7, y: 7)), (.road, TileCoordinate(x: 7, y: 8))
        ]
        for (kind, anchor) in sites {
            world.enqueue(.place(kind, at: anchor))
        }
        _ = world.tick()
        for id in world.buildings.keys {
            world.buildings[id]?.state = .operational
        }

        let ship = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw &+= 1
        world.ships[ship] = Ship(
            id: ship, position: Fixed2D(TileCoordinate(x: 12, y: 2)), heading: .zero, routeID: nil,
            waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
        )
        if let port = world.occupiedTiles[colonyPort], let warehouse = world.occupiedTiles[store] {
            _ = world.stockpiles[warehouse]?.deposit(.wood, amount: 60)
            world.enqueue(.bringHome(port: port, good: .hops))
            world.enqueue(.bringHome(port: port, good: .wood))
        }
        return world
    }
}
