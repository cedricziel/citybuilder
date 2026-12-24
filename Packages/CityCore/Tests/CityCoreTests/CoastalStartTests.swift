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
        guard world.siteRejection(.port, at: anchor, for: .player, tileToIsland: map) == nil else { return nil }
        let tiles = port.tiles(anchor: anchor)
        return tiles.filter { map[$0] == island.id }
            .flatMap { World.sideNeighbours(of: Footprint(width: 1, height: 1), at: $0) }
            .filter { !tiles.contains($0) }
            .compactMap { steps[$0] }
            .min()
    }.min()
}

/// Water tiles a ship can reach from the coast of `island`.
private func waters(reachedFrom island: Island, in world: World) -> Set<TileCoordinate> {
    let map = world.tileToIslandMap()
    let beside = { (tile: TileCoordinate) in World.sideNeighbours(of: Footprint(width: 1, height: 1), at: tile) }
    var reached = Set(
        world.islandTiles(of: island, tileToIsland: map).flatMap(beside).filter { world.terrain(at: $0) == .water }
    )
    var queue = Array(reached)
    while let tile = queue.popLast() {
        for next in beside(tile) where world.terrain(at: next) == .water && reached.insert(next).inserted {
            queue.append(next)
        }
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
    // Without rivals every town center stays as generation left it.
    let world = islandGame(seed: seed, rivals: false)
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

@Test("scenario: seafaring is known", arguments: Age.allCases)
func scenarioSeafaringIsKnown(age: Age) {
    let island = World.newGame(layout: .archipelago, seed: 0, age: age, islandGame: true)
    let classic = World.newGame(layout: .archipelago, seed: 0, age: age)
    #expect(island.research.isResearched(.seafaring))
    #expect(Set(island.research.researched) == Set(classic.research.researched).union([.seafaring]))
}
