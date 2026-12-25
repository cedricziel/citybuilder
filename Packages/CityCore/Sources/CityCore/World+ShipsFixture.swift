import Foundation

/// Test helpers for "Ships & islands", for shots and hands-on checks.
public extension World {
    /// Turns a new island game into a full list: its ship and eleven more in every state,
    /// on islands whose names are the longest in German, and a wish for the
    /// luxury. Nothing in the game calls it.
    mutating func seedShipsShowcase() {
        let map = tileToIslandMap()
        guard isIslandGame, let home = homeIslandID(in: map), let colony = colonyIslandID else { return }
        let free = islands.map(\.id).first { id in id != home && id != colony && !rivals.contains { $0.islandID == id } }
        let ashore = [home, colony] + [free].compactMap(\.self)

        seedLuxuryWish()
        // Enough of everything but the luxury that the family keeps asking while someone looks.
        for house in populations.keys {
            for good in HouseTier.citizens.needs(in: culture) {
                populations[house]?.addStock(good, amount: 2000)
            }
        }
        seedUnlimitedTestInventory()
        seedTestFunds()
        let ports = ashore.compactMap { showcasePort(on: $0, map: map) }
        guard ports.count >= 2 else { return }
        renameShowcaseIslands(ashore)
        addShowcaseShips(home: ports[0], colony: ports[1], other: ports.count > 2 ? ports[2] : ports[1])
    }
}

private extension World {
    /// The water tile with the longest way to the nearest of `ports`.
    func farthestWater(from ports: [TileCoordinate]) -> TileCoordinate? {
        func distance(_ index: Int) -> Int {
            ports.map { abs($0.x - index % mapWidth) + abs($0.y - index / mapWidth) }.min() ?? 0
        }
        let water = terrainGrid.indices.filter { terrainGrid[$0] == .water }
        return water.max { distance($0) < distance($1) }.map { TileCoordinate(x: $0 % mapWidth, y: $0 / mapWidth) }
    }

    /// Home, colony, the player's third island, then the rivals'.
    mutating func renameShowcaseIslands(_ ashore: [IslandID]) {
        let order = ashore + rivals.map(\.islandID)
        let names = Dictionary(
            zip(order, ["Yarrowmoor", "Petrelroost", "Hawkroost", "Lanternfast", "Tidemoor", "Elderfen", "Bramblerock"]),
            uniquingKeysWith: { first, _ in first }
        )
        islands = islands.map { island in
            guard let name = names[island.id] else { return island }
            return Island(id: island.id, tileCount: island.tileCount, bounds: island.bounds, climate: island.climate, name: name)
        }
        rivals = rivals.map { rival in
            var renamed = RivalTown(
                id: rival.id, name: names[rival.islandID] ?? rival.name, islandID: rival.islandID, culture: rival.culture,
                colour: rival.colour, age: rival.age, treasury: rival.treasury, townCenterID: rival.townCenterID, ai: rival.ai
            )
            renamed.market = rival.market
            return renamed
        }
    }

    /// A finished port of the player's on the island's first free coast.
    mutating func showcasePort(on island: IslandID, map: [TileCoordinate: IslandID]) -> (id: PortID, water: TileCoordinate)? {
        let coast = map.filter { $0.value == island }.keys.sorted { ($0.y, $0.x) < ($1.y, $1.x) }
        for tile in coast {
            guard case .allowed = canPlace(.port, at: tile) else { continue }
            enqueue(.place(.port, at: tile))
            _ = tick()
            guard let id = occupiedTiles[tile], let water = buildings[id]?.seaFaceTiles.first else { continue }
            buildings[id]?.state = .operational
            return (id, water)
        }
        return nil
    }

    mutating func addShowcaseShips(
        home: (id: PortID, water: TileCoordinate),
        colony: (id: PortID, water: TileCoordinate),
        other: (id: PortID, water: TileCoordinate)
    ) {
        struct Sample {
            var from: (id: PortID, water: TileCoordinate)?
            var to: (id: PortID, water: TileCoordinate)?
            var state: ShipState = .sailing
            var cargo: [Good: Int] = [:]
            var loads: [Good] = [.wood]
            var isHome = false
            var isPaused = false
        }
        // No hops come home, so the family's wish stays open while someone looks.
        let full: [Good: Int] = [.wood: 40, .tools: 30, .planks: 30]
        let samples = [
            Sample(from: colony, to: home, cargo: full, loads: [.wood, .tools, .planks], isHome: true),
            Sample(from: other, to: home, state: .docked, loads: [.tools], isHome: true),
            Sample(from: colony, to: home, cargo: full, isHome: true, isPaused: true),
            Sample(from: colony, to: other, cargo: full, loads: [.wood, .tools, .planks]),
            // Its cargo was not loaded on the way, so the row names only where it goes.
            Sample(from: home, to: colony, cargo: full, loads: [.hops]),
            Sample(from: home, to: other),
            Sample(from: home, to: colony, state: .docked, loads: [.tools]),
            Sample(from: colony, to: other, state: .docked, cargo: full, loads: [.tools]),
            Sample(state: .returning),
            Sample(from: other, to: colony, cargo: [.tools: 40], loads: [.tools]),
            Sample(from: home, to: other, cargo: [.planks: 40], loads: [.planks], isPaused: true)
        ]
        let openSea = farthestWater(from: [home.water, colony.water, other.water]) ?? home.water
        for sample in samples {
            // The ship without a route is the one turning back, and needs a way to go.
            let ship = addShip(at: sample.from?.water ?? openSea, owner: .player)
            ships[ship]?.state = sample.state
            ships[ship]?.cargo = sample.cargo
            guard let from = sample.from, let to = sample.to else { continue }
            let route = EntityID(raw: nextEntityRaw)
            nextEntityRaw &+= 1
            routes[route] = Route(
                id: route,
                waypoints: [.port(id: from.id), .port(id: to.id)],
                manifest: [
                    from.id: sample.loads.map { .loadUpTo(good: $0, qty: 40) },
                    to.id: sample.loads.map { .unloadUpTo(good: $0, qty: 40) }
                ],
                speed: ShipClass.default.baseSpeed,
                state: sample.isPaused ? .paused : .active,
                isHomeRoute: sample.isHome
            )
            ships[ship]?.routeID = route
            ships[ship]?.waypointIdx = sample.state == .docked ? 0 : 1
        }
    }
}
