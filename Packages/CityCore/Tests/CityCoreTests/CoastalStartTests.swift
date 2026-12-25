import Testing
@testable import CityCore

// Scenarios from openspec/changes/add-reason-to-sail (world-terrain): the coastal start.

private func homeCenter(of world: World) throws -> Building {
    let home = try homeIsland(of: world)
    return try #require(world.townCenter(onIsland: home.id, tileToIsland: world.tileToIslandMap()))
}

/// Every anchor at which a port could touch `island`.
private func portAnchors(on island: Island) -> [TileCoordinate] {
    let port = BuildingCatalog.spec(for: .port).footprint
    return (island.bounds.minY - port.height + 1 ... island.bounds.maxY).flatMap { y in
        (island.bounds.minX - port.width + 1 ... island.bounds.maxX).map { TileCoordinate(x: $0, y: y) }
    }
}

/// Road tiles from the road ring of `center` to a tile beside a free port
/// site of its island; nil when none lies within ten.
private func portRoadSteps(from center: Building, in world: World) throws -> Int? {
    let map = world.tileToIslandMap()
    let island = try island(map[center.anchor], in: world)
    let steps = world.roadSteps(fromRingOf: center.anchor, island: island.id, tileToIsland: map)
    let port = BuildingCatalog.spec(for: .port).footprint
    return portAnchors(on: island).compactMap { anchor -> Int? in
        let tiles = port.tiles(anchor: anchor)
        let nearest = tiles.filter { map[$0] == island.id }
            .flatMap { World.sideNeighbours(of: Footprint(width: 1, height: 1), at: $0) }
            .filter { !tiles.contains($0) }
            .compactMap { steps[$0] }
            .min()
        // The road is the cheap test, so it goes first.
        guard let nearest, world.siteRejection(.port, at: anchor, for: .player, tileToIsland: map) == nil else { return nil }
        return nearest
    }.min()
}

/// Water tiles a ship can reach from the coast of `island`.
private func waters(reachedFrom island: Island, in world: World) -> [TileCoordinate] {
    var seen = [Bool](repeating: false, count: world.terrainGrid.count)
    var reached: [TileCoordinate] = []
    func visit(besides tile: TileCoordinate) {
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let next = TileCoordinate(x: tile.x + dx, y: tile.y + dy)
            guard world.terrain(at: next) == .water, !seen[next.y * world.mapWidth + next.x] else { continue }
            seen[next.y * world.mapWidth + next.x] = true
            reached.append(next)
        }
    }
    world.islandTiles(of: island, tileToIsland: world.tileToIslandMap()).forEach(visit)
    var head = 0
    while head < reached.count {
        visit(besides: reached[head])
        head += 1
    }
    return reached
}

@Test("scenario: the home port is within ten road tiles", arguments: Array(UInt64(0) ..< 50))
func scenarioTheHomePortIsWithinTenRoadTiles(seed: UInt64) throws {
    let world = islandGame(seed: seed)
    #expect(try portRoadSteps(from: homeCenter(of: world), in: world) != nil, "seed \(seed)")
}

@Test("scenario: a start on the coast is still fair", arguments: Array(UInt64(0) ..< 50))
func scenarioAStartOnTheCoastIsStillFair(seed: UInt64) throws {
    let world = islandGame(seed: seed)
    let center = try homeCenter(of: world)
    let area = world.startArea(ofTownCenterAt: center.anchor)
    #expect(area.isFair, "seed \(seed): \(area)")
    #expect(try mineRoadSteps(from: center, in: world) != nil, "seed \(seed)")
}

/// Only the first ten seeds: where scattered forest leaves no free 5×5 square
/// near the facing coast, the town stands farther off.
@Test("the home town of an island game moves toward the colony", arguments: Array(UInt64(0) ..< 10))
func theHomeTownOfAnIslandGameMovesTowardTheColony(seed: UInt64) throws {
    let island = islandGame(seed: seed)
    let classic = World.newGame(layout: .archipelago, seed: seed)
    let colony = try World.startTarget(of: colonyIsland(of: island))
    func distance(_ anchor: TileCoordinate) -> Int {
        (anchor.x - colony.x) * (anchor.x - colony.x) + (anchor.y - colony.y) * (anchor.y - colony.y)
    }
    let coastward = try homeCenter(of: island).anchor
    let inland = try #require(classic.townCenter(
        onIsland: homeIsland(of: island).id, tileToIsland: classic.tileToIslandMap()
    )).anchor
    #expect(distance(coastward) < distance(inland), "seed \(seed): \(coastward) from \(inland)")
}

@Test("scenario: no port site keeps the old start")
func scenarioNoPortSiteKeepsTheOldStart() throws {
    // Sixteen tiles of mountain round the home island's grass: no fair
    // site lies within ten road tiles of its coast.
    var sketch = TerrainSketch(width: 128, height: 128, fill: .water)
    sketch.paint(.mountain, x: 20 ... 99, y: 20 ... 99)
    sketch.paint(.grass, x: 36 ... 83, y: 36 ... 83)
    sketch.paint(.grass, x: 106 ... 121, y: 52 ... 71)
    func generate(islandGame: Bool) -> World {
        World.generate(
            layout: .archipelago, seed: 0, width: sketch.width, height: sketch.height, terrain: sketch.tiles,
            rivals: false, islandGame: islandGame
        )
    }
    let island = generate(islandGame: true)
    #expect(island.colonyIslandID != nil)
    #expect(try homeCenter(of: island).anchor == homeCenter(of: generate(islandGame: false)).anchor)
}

@Test("scenario: a ship waits off the home coast", arguments: Array(UInt64(0) ..< 50))
func scenarioAShipWaitsOffTheHomeCoast(seed: UInt64) throws {
    let world = islandGame(seed: seed)
    #expect(world.ships.count == 1)
    let ship = try #require(world.ships.values.first)
    #expect(ship.owner == .player)
    #expect(ship.state == .idle)
    #expect(ship.routeID == nil)
    #expect(ship.cargo.isEmpty)
    let anchor = try homeCenter(of: world).anchor
    // Distance, then row, then column.
    func nearness(_ tile: TileCoordinate) -> (Int, Int) {
        let dx = tile.x - anchor.x - 1, dy = tile.y - anchor.y - 1
        return (dx * dx + dy * dy, tile.y * world.mapWidth + tile.x)
    }
    let reachable = try waters(reachedFrom: colonyIsland(of: world), in: world)
    let nearest = try #require(reachable.min { nearness($0) < nearness($1) })
    #expect(ship.position == Fixed2D(x: Fixed(Int32(nearest.x)), y: Fixed(Int32(nearest.y))), "seed \(seed)")
}

@Test("scenario: the colony can pay for its port")
func scenarioTheColonyCanPayForItsPort() throws {
    let world = islandGame(difficulty: .hard)
    let colony = try colonyIsland(of: world)
    let center = try #require(world.townCenter(onIsland: colony.id, tileToIsland: world.tileToIslandMap()))
    let stock = try #require(world.stockpiles[center.id])
    #expect(stock.quantity(of: .wood) >= 40)
    #expect(stock.quantity(of: .planks) >= 20)
    #expect(portAnchors(on: colony).contains { world.canPlace(.port, at: $0) == .allowed })
}

@Test("scenario: the first load's technologies are known", arguments: Age.allCases)
func scenarioTheFirstLoadsTechnologiesAreKnown(age: Age) {
    let island = World.newGame(layout: .archipelago, seed: 0, age: age, islandGame: true)
    let classic = World.newGame(layout: .archipelago, seed: 0, age: age)
    #expect(Set(island.research.researched) == Set(classic.research.researched).union([.seafaring, .cultivation]))
}

@Test("scenario: the first load needs no library", arguments: Culture.allCases)
func scenarioTheFirstLoadNeedsNoLibrary(culture: Culture) throws {
    let world = World.newGame(layout: .archipelago, seed: 0, culture: culture, islandGame: true)
    let chain = culture.luxuryChain
    let colony = try colonyIsland(of: world)
    let home = try homeIsland(of: world)
    #expect(world.canPlace(chain.garden, at: try freeSite(for: chain.garden, on: colony, in: world)) == .allowed)
    #expect(world.canPlace(chain.producer, at: try freeSite(for: chain.producer, on: home, in: world)) == .allowed)
    #expect(portAnchors(on: colony).contains { world.canPlace(.port, at: $0) == .allowed })
    #expect(world.freeShoreSite(for: .port, on: home.id) != nil)
    for kind in [BuildingKind.port, .lumberjackHut, .sawmill] {
        #expect(world.research.isAvailable(kind))
    }
}
