import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/settle-a-new-island (world-terrain, island-settlement).

/// An island game with islands to settle.
private func settlingGame(seed: UInt64 = 0, difficulty: Difficulty = .normal, rivals: Bool = true) -> World {
    islandGame(seed: seed, difficulty: difficulty, rivals: rivals, islandsToSettle: true)
}

/// The two islands an island game with islands to settle has and no other world.
private func addedIslands(of world: World) throws -> [Island] {
    let map = world.tileToIslandMap()
    return try ArchipelagoGenerator.settlingCentres.map { try island(map[$0], in: world) }
}

private extension World {
    /// What the landing will do, until it does.
    mutating func markSettled(_ id: IslandID) {
        guard let index = islandsToSettle.firstIndex(where: { $0.islandID == id }) else { return }
        islandGame?.islandsToSettle?[index].isSettled = true
    }
}

/// Every town center's anchor by the middle of its island, which doesn't move
/// when island IDs do.
private func towns(of world: World) throws -> [TileCoordinate: TileCoordinate] {
    let map = world.tileToIslandMap()
    let centers = try world.buildings.values.filter { $0.kind == .townCenter }.map { center in
        try (World.startTarget(of: island(map[center.anchor], in: world)), center.anchor)
    }
    return Dictionary(uniqueKeysWithValues: centers)
}

private func middle(_ id: IslandID?, in world: World) throws -> TileCoordinate {
    try World.startTarget(of: island(id, in: world))
}

@Test("scenario: nothing else moves", arguments: sweepSeeds(0 ..< 50), Difficulty.allCases)
func scenarioNothingElseMoves(seed: UInt64, difficulty: Difficulty) throws {
    let without = islandGame(seed: seed, difficulty: difficulty)
    let with = settlingGame(seed: seed, difficulty: difficulty)

    let changed = without.terrainGrid.indices.filter { without.terrainGrid[$0] != with.terrainGrid[$0] }
    #expect(!changed.isEmpty)
    #expect(changed.allSatisfy { without.terrainGrid[$0] == .water }, "seed \(seed), \(difficulty)")

    #expect(try World.startTarget(of: homeIsland(of: with)) == World.startTarget(of: homeIsland(of: without)))
    #expect(try middle(with.colonyIslandID, in: with) == middle(without.colonyIslandID, in: without))
    #expect(try with.rivals.map { try middle($0.islandID, in: with) }
        == without.rivals.map { try middle($0.islandID, in: without) })

    // Every town that stays stands where it did; the rest are kept as sites.
    var sites = try towns(of: with)
    for island in with.islandsToSettle {
        let id = try middle(island.islandID, in: with)
        sites[id] = island.townCenterSite
    }
    for (island, anchor) in try towns(of: without) {
        #expect(sites[island] == anchor, "seed \(seed), \(difficulty)")
    }
}

@Test("scenario: every difficulty has islands to settle", arguments: sweepSeeds(0 ..< 50))
func scenarioEveryDifficultyHasIslandsToSettle(seed: UInt64) throws {
    for (difficulty, count) in [(Difficulty.easy, 4), (.normal, 3), (.hard, 2)] {
        let world = settlingGame(seed: seed, difficulty: difficulty)
        let open = Set(world.islandsToSettle.map(\.islandID))
        #expect(open.count == count, "seed \(seed), \(difficulty)")
        #expect(try open.isSuperset(of: addedIslands(of: world).map(\.id)))
        #expect(open.allSatisfy { world.townCenter(onIsland: $0, tileToIsland: world.tileToIslandMap()) == nil })
        #expect(world.islandsToSettle.allSatisfy { !$0.isSettled })
    }
}

/// Seeds 0 to 49, and the seeds up to 299 where no open square on an added
/// island's coast has room for its town.
private let seedsWithoutOpenGround: [UInt64] = [9, 132, 151, 209, 242]
private let reachSeeds = sweepSeeds(Array(0 ..< 50) + seedsWithoutOpenGround.filter { $0 >= 50 })

/// The free port sites of `island` within ten road tiles of the road ring of
/// `site`, once someone lives there.
private func portsBy(_ site: TileCoordinate, on island: Island, in world: World) -> [TileCoordinate] {
    let map = world.tileToIslandMap()
    var settled = world
    settled.markSettled(island.id)
    settled.research.markResearched(.seafaring)
    let steps = settled.roadSteps(fromRingOf: site, island: island.id, tileToIsland: map, reach: World.homePortRoadReach)
    let port = BuildingCatalog.spec(for: .port).footprint
    return portAnchors(on: island).filter { anchor in
        let tiles = port.tiles(anchor: anchor)
        let served = tiles.filter { map[$0] == island.id }
            .flatMap { World.sideNeighbours(of: Footprint(width: 1, height: 1), at: $0) }
            .contains { !tiles.contains($0) && steps[$0] != nil }
        return served && settled.siteRejection(.port, at: anchor, for: .player, tileToIsland: map) == nil
    }
}

@Test("scenario: each can be reached and used", arguments: reachSeeds)
func scenarioEachCanBeReachedAndUsed(seed: UInt64) throws {
    let world = settlingGame(seed: seed, difficulty: .hard)
    let start = try #require(world.ships.values.first { $0.owner == .player }).position.tile
    for island in try addedIslands(of: world) {
        let site = try #require(world.islandsToSettle.first { $0.islandID == island.id }).townCenterSite
        #expect(waters(reachedFrom: island, in: world).contains(start), "seed \(seed): \(island.name)")
        let area = world.startArea(ofTownCenterAt: site)
        #expect(area.isFair, "seed \(seed): \(island.name): \(area)")
        #expect(!portsBy(site, on: island, in: world).isEmpty, "seed \(seed): \(island.name)")
    }
}

@Test("an added island that clears its town square keeps wood by its port", arguments: sweepSeeds(seedsWithoutOpenGround))
func anAddedIslandThatClearsItsTownSquareKeepsWoodByItsPort(seed: UInt64) throws {
    let world = settlingGame(seed: seed, difficulty: .hard)
    let map = world.tileToIslandMap()
    let port = BuildingCatalog.spec(for: .port).footprint
    for island in try addedIslands(of: world) {
        let site = try #require(world.islandsToSettle.first { $0.islandID == island.id }).townCenterSite
        var settled = world
        settled.markSettled(island.id)
        settled.seedUnlimitedTestInventory()
        // Hut sites as near a port as the port is to the town at most.
        let ports = Set(portsBy(site, on: island, in: world).flatMap { port.tiles(anchor: $0) })
        let huts = map.filter { $0.value == island.id }.keys.filter { anchor in
            ports.contains { max(abs($0.x - anchor.x), abs($0.y - anchor.y)) <= World.homePortRoadReach }
                && settled.canPlace(.lumberjackHut, at: anchor) == .allowed
        }
        let trees = huts.map { settled.catchmentCount(kind: .lumberjackHut, anchor: $0, owner: .player) }.max() ?? 0
        #expect(trees >= 14, "seed \(seed): \(island.name): \(trees)")
    }
}

@Test("the two added islands are larger than the colony and smaller than any a rival takes on Hard")
func theAddedIslandsAreLargerThanTheColonyAndSmallerThanARivals() throws {
    let world = settlingGame(difficulty: .hard)
    let colony = try colonyIsland(of: world)
    let rivals = try world.rivals.map { try island($0.islandID, in: world) }
    for added in try addedIslands(of: world) {
        #expect(added.tileCount > colony.tileCount)
        #expect(rivals.allSatisfy { added.tileCount < $0.tileCount })
    }
}

@Test("seven islands have seven names", arguments: sweepSeeds(0 ..< 50))
func sevenIslandsHaveSevenNames(seed: UInt64) {
    let names = settlingGame(seed: seed).islands.map(\.name)
    #expect(names.count == 7)
    #expect(Set(names).count == 7, "seed \(seed): \(names)")
}

@Test("scenario: the hops island stays free", arguments: Difficulty.allCases)
func scenarioTheHopsIslandStaysFree(difficulty: Difficulty) throws {
    let world = settlingGame(difficulty: difficulty)
    let colony = try colonyIsland(of: world)
    #expect(world.owner(ofIsland: colony.id) == .player)
    #expect(!world.islandsToSettle.contains { $0.islandID == colony.id })
    #expect(world.townCenter(onIsland: colony.id, tileToIsland: world.tileToIslandMap()) != nil)
}

/// A tile of an island to settle where `kind` would fit once someone lives there.
private func freeSite(_ kind: BuildingKind, in world: World) throws -> (island: IslandID, anchor: TileCoordinate) {
    let open = try #require(world.islandsToSettle.first).islandID
    var settled = world
    settled.markSettled(open)
    settled.seedUnlimitedTestInventory()
    return try (open, #require(settled.testFirstPlaceable(kind, onIsland: open, for: .player)))
}

@Test("scenario: nobody builds there", arguments: [BuildingKind.port, .road])
func scenarioNobodyBuildsThere(kind: BuildingKind) throws {
    var world = settlingGame()
    world.research.markResearched(.seafaring)
    let site = try freeSite(kind, in: world)
    #expect(world.owner(ofIsland: site.island) == nil)
    #expect(world.canPlace(kind, at: site.anchor) == .rejected(.nobodyLives(on: site.island)))
    #expect(world.canPlace(kind, at: site.anchor, for: .rival(1)) == .rejected(.nobodyLives(on: site.island)))

    var untouched = world
    world.enqueue(.place(kind, at: site.anchor))
    _ = world.tick()
    _ = untouched.tick()
    #expect(world.economy.balance == untouched.economy.balance)
    #expect(world.buildings.count == untouched.buildings.count)
}

@Test("nobody plants or fells on an island to settle")
func nobodyPlantsOrFellsOnAnIslandToSettle() throws {
    var world = settlingGame()
    let open = try #require(world.islandsToSettle.first).islandID
    let grass = try #require(world.testFirstTile(onIsland: open) { world.terrain(at: $0) == .grass })
    let forest = try #require(world.testFirstForest(onIsland: open))
    #expect(!world.openGrass(for: .player, tileToIsland: world.tileToIslandMap())(grass))
    world.enqueue(.harvestForest(at: forest))
    _ = world.tick()
    #expect(world.terrain(at: forest) == .forest)
}

@Test("a settled island is the player's")
func aSettledIslandIsThePlayers() throws {
    var world = settlingGame()
    let open = try #require(world.islandsToSettle.first).islandID
    world.markSettled(open)
    #expect(world.owner(ofIsland: open) == .player)
    #expect(world.islandsToSettle.first?.isSettled == true)
}

@Test("islands to settle persist with the save")
func islandsToSettlePersistWithTheSave() throws {
    var world = settlingGame()
    let first = try #require(world.islandsToSettle.first)
    world.markSettled(first.islandID)
    let loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    #expect(!loaded.islandsToSettle.isEmpty)
    #expect(loaded.islandsToSettle == world.islandsToSettle)
}

@Test("scenario: other games have none")
func scenarioOtherGamesHaveNone() {
    let games = [
        World.newGame(),
        World.newGame(layout: .singleIsland, seed: 7, culture: .northernEuropean, scenario: .islandRivalry),
        World.newGame(
            chapter: Chapter.testChapter(layout: .archipelago, seed: 0xC17C, rivals: 1),
            difficulty: .hard, culture: .mediterranean
        ),
        World.newGame(layout: .archipelago, seed: 0),
        // Only an island game takes islands to settle.
        World.newGame(layout: .archipelago, seed: 0, islandsToSettle: true),
        World.newGame(layout: .singleIsland, seed: 0, islandGame: true, islandsToSettle: true)
    ]
    for world in games {
        #expect(world.islandsToSettle.isEmpty)
        #expect(world.islands.allSatisfy { world.owner(ofIsland: $0.id) != nil })
    }
}
