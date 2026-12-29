import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/settle-a-new-island (forestry).

private let regrowTicks = IslandStartCatalog.oldForestRegrowTicks

/// A grass island with one lumberjack hut and `trees` trees in its reach.
/// `oldForest` says whether it is an island that was to settle.
private struct Woods {
    var world = World.fixtureWithTerrain(width: 16, height: 16, fill: .grass, seed: 1)
    let hut = EntityID(raw: 1)
    let trees: [TileCoordinate]

    init(trees count: Int = 1, oldForest: Bool = true) {
        let anchor = Self.anchor
        world.seedTestFunds()
        world.nextEntityRaw = 2
        world.islandGame = IslandGame(colonyIslandID: nil)
        // The fixture's one island is number 1.
        world.islandGame?.islandsToSettle = [
            IslandToSettle(islandID: oldForest ? 1 : 2, townCenterSite: TileCoordinate(x: 0, y: 0), isSettled: true)
        ]
        // Before the hut stands, so that its own tiles get no tree.
        let footprint = BuildingCatalog.spec(for: .lumberjackHut).footprint.tiles(anchor: anchor)
        var planted: [TileCoordinate] = []
        var land = world
        for _ in 0 ..< count {
            let next = land.firstInCatchment(of: .lumberjackHut, anchor: anchor) { tile in
                land.terrain(at: tile) == .grass && !footprint.contains(tile)
            }
            guard let tile = next else { break }
            land.terrainGrid[tile.y * land.mapWidth + tile.x] = .forest
            planted.append(tile)
        }
        world = land
        trees = planted
        placeHut()
    }

    private static let anchor = TileCoordinate(x: 6, y: 6)

    mutating func placeHut() {
        world.buildings[hut] = Building(id: hut, kind: .lumberjackHut, anchor: Self.anchor, state: .operational)
        for tile in BuildingCatalog.spec(for: .lumberjackHut).footprint.tiles(anchor: Self.anchor) {
            world.occupiedTiles[tile] = hut
        }
        world.stockpiles[hut] = World.newStockpile(for: .lumberjackHut)
    }

    /// Runs until the hut has felled the first tree, then takes the hut away
    /// so that nothing fells it again.
    mutating func fellTheFirstTree() {
        for _ in 0 ..< 100 where world.terrain(at: trees[0]) == .forest {
            _ = world.tick()
        }
        #expect(world.terrain(at: trees[0]) == .grass)
        if let building = world.buildings[hut] {
            world.remove(building)
        }
    }

    var tree: TerrainType? {
        world.terrain(at: trees[0])
    }
}

private extension World {
    mutating func run(_ ticks: UInt64) {
        for _ in 0 ..< ticks {
            _ = tick()
        }
    }
}

@Test("the old forest takes 400 ticks")
func theOldForestTakes400Ticks() {
    #expect(regrowTicks == 400)
}

@Test("scenario: a felled tree comes back")
func scenarioAFelledTreeComesBack() {
    var woods = Woods()
    woods.fellTheFirstTree()
    woods.world.run(regrowTicks - 1)
    #expect(woods.tree == .grass)
    woods.world.run(1)
    #expect(woods.tree == .forest)
}

@Test("scenario: a hut lives without a forester")
func scenarioAHutLivesWithoutAForester() {
    var woods = Woods(trees: 14)
    #expect(woods.trees.count == 14)
    var cycles = 0
    for _ in 0 ..< 6000 {
        let events = woods.world.tick().events
        cycles += events.count { event in
            if case .productionCycleCompleted(woods.hut, _) = event { return true }
            return false
        }
        // Nobody carries the wood off here, and a full hut would stop.
        woods.world.stockpiles[woods.hut] = World.newStockpile(for: .lumberjackHut)
    }
    #expect(cycles >= 190, "\(cycles)")
}

@Test("scenario: a road keeps its place", arguments: [UInt64(1), 500])
func scenarioARoadKeepsItsPlace(ticksUntilRemoved: UInt64) {
    var woods = Woods()
    woods.fellTheFirstTree()
    let tile = woods.trees[0]
    woods.world.enqueue(.place(.road, at: tile))
    woods.world.run(ticksUntilRemoved)
    #expect(woods.world.roadGraph.roadTiles.contains(tile))
    woods.world.enqueue(.demolish(at: tile))
    woods.world.run(regrowTicks + 1)
    #expect(woods.world.occupiedTiles[tile] == nil)
    #expect(woods.tree == .grass)
}

@Test("a building on a felled tree ends it", arguments: [UInt64(10), 500])
func aBuildingOnAFelledTreeEndsIt(ticks: UInt64) {
    var woods = Woods()
    woods.fellTheFirstTree()
    woods.world.enqueue(.place(.road, at: woods.trees[0]))
    woods.world.run(ticks)
    #expect(woods.tree == .grass)
    #expect(woods.world.islandGame?.regrowing?.isEmpty == true)
}

@Test("scenario: the home forest does not grow back")
func scenarioTheHomeForestDoesNotGrowBack() {
    var woods = Woods(oldForest: false)
    woods.fellTheFirstTree()
    woods.world.run(regrowTicks)
    #expect(woods.tree == .grass)
    #expect(woods.world.islandGame?.regrowing == nil)
}

@Test("a game without islands to settle grows nothing back")
func aGameWithoutIslandsToSettleGrowsNothingBack() {
    var woods = Woods()
    woods.world.islandGame = nil
    woods.fellTheFirstTree()
    woods.world.run(regrowTicks)
    #expect(woods.tree == .grass)
}

@Test("scenario: growing back survives a save")
func scenarioGrowingBackSurvivesASave() throws {
    var woods = Woods()
    woods.fellTheFirstTree()
    woods.world.run(100)
    var loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(woods.world))
    loaded.run(regrowTicks - 101)
    #expect(loaded.terrain(at: woods.trees[0]) == .grass)
    loaded.run(1)
    #expect(loaded.terrain(at: woods.trees[0]) == .forest)
}

@Test("winter does not slow the old forest")
func winterDoesNotSlowTheOldForest() {
    var woods = Woods()
    woods.world.calendar = CalendarState(startYear: 1000, isActive: true)
    woods.world.tickCount = 3 * CalendarState.ticksPerSeason
    #expect(woods.world.isCropWinter)
    woods.fellTheFirstTree()
    woods.world.run(regrowTicks)
    #expect(woods.tree == .forest)
}

/// A forester may plant a felled tile before it grows back. Felled again,
/// the tree waits its whole time, not what was left of the first wait.
@Test("a tree planted and felled again waits its whole time")
func aTreePlantedAndFelledAgainWaitsItsWholeTime() {
    var woods = Woods()
    let tile = woods.trees[0]
    woods.fellTheFirstTree()
    let felled = woods.world.tickCount
    // What a forester does on that tile, a while later.
    woods.world.run(100)
    woods.world.terrainGrid[tile.y * woods.world.mapWidth + tile.x] = .forest
    woods.placeHut()
    woods.fellTheFirstTree()
    let again = woods.world.tickCount
    woods.world.run(felled + regrowTicks - woods.world.tickCount)
    #expect(woods.tree == .grass)
    woods.world.run(again + regrowTicks - woods.world.tickCount)
    #expect(woods.tree == .forest)
}
