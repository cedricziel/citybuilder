import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/deepen-production-chains.

private func operational(_ kind: BuildingKind, in world: inout World, at anchor: TileCoordinate) throws -> EntityID {
    world.enqueue(.place(kind, at: anchor))
    world.tick()
    let id = try #require(world.occupiedTiles[anchor])
    while world.buildings[id]?.state != .operational {
        world.tick()
    }
    return id
}

private func run(_ world: inout World, ticks: Int) {
    for _ in 0 ..< ticks {
        world.tick()
    }
}

private func grass() -> World {
    World.fixtureWithTerrain(width: 6, height: 6, fill: .grass, seed: 1)
}

@Test("scenario: windmill grinds grain into flour")
func scenarioWindmillGrindsGrainIntoFlour() throws {
    var world = grass()
    let id = try operational(.windmill, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.grain, amount: 2)
    run(&world, ticks: 40)
    #expect(world.stockpiles[id]?.quantity(of: .flour) == 1)
    #expect(world.stockpiles[id]?.quantity(of: .grain) == 0)
}

@Test("scenario: bakery bakes bread from flour")
func scenarioBakeryBakesBreadFromFlour() throws {
    var world = grass()
    let id = try operational(.bakery, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.flour, amount: 1)
    run(&world, ticks: 50)
    #expect(world.stockpiles[id]?.quantity(of: .bread) == 1)
    #expect(world.stockpiles[id]?.quantity(of: .flour) == 0)
}

@Test("scenario: smelter needs both ore and charcoal")
func scenarioSmelterNeedsBothOreAndCharcoal() throws {
    var world = grass()
    let id = try operational(.smelter, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.ore, amount: 2)
    run(&world, ticks: 60)
    #expect(world.stockpiles[id]?.quantity(of: .iron) == 0)
    #expect(world.stockpiles[id]?.quantity(of: .ore) == 2)
}

@Test("scenario: toolsmith forges tools from iron and planks")
func scenarioToolsmithForgesToolsFromIronAndPlanks() throws {
    var world = grass()
    let id = try operational(.toolsmith, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.iron, amount: 1)
    world.stockpiles[id]?.deposit(.planks, amount: 1)
    run(&world, ticks: 60)
    #expect(world.stockpiles[id]?.quantity(of: .tools) == 2)
    #expect(world.stockpiles[id]?.quantity(of: .iron) == 0)
    #expect(world.stockpiles[id]?.quantity(of: .planks) == 0)
}

/// A save holds stores and progress, never recipes, so a running town
/// plays on with the numbers of the build that loads it.
@Test("scenario: a saved town keeps its stores")
func scenarioASavedTownKeepsItsStores() throws {
    var world = grass()
    let id = try operational(.toolsmith, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.iron, amount: 1)
    world.stockpiles[id]?.deposit(.planks, amount: 1)
    run(&world, ticks: 30)
    var loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    #expect(loaded.stockpiles == world.stockpiles)
    #expect(loaded.populations == world.populations)
    #expect(loaded.productions[id]?.ticksThisCycle == 30)
    run(&loaded, ticks: 30)
    #expect(loaded.stockpiles[id]?.quantity(of: .tools) == 2)
}

@Test("mine and charcoal burner produce their goods")
func mineAndCharcoalBurnerProduce() throws {
    var world = World.fixtureWithTerrain(width: 8, height: 6, fill: .grass, seed: 1)
    for tile in BuildingCatalog.spec(for: .mine).footprint.tiles(anchor: TileCoordinate(x: 1, y: 1)) {
        world.terrainGrid[tile.y * 8 + tile.x] = .mountain
    }
    let mine = try operational(.mine, in: &world, at: TileCoordinate(x: 1, y: 1))
    let burner = try operational(.charcoalBurner, in: &world, at: TileCoordinate(x: 4, y: 1))
    world.stockpiles[burner]?.deposit(.wood, amount: 2)
    run(&world, ticks: 50)
    #expect(world.stockpiles[mine]?.quantity(of: .ore) == 1)
    #expect(world.stockpiles[burner]?.quantity(of: .charcoal) == 1)
}

@Test("grain farm grows grain")
func grainFarmGrowsGrain() throws {
    var world = grass()
    let id = try operational(.grainFarm, in: &world, at: TileCoordinate(x: 1, y: 1))
    run(&world, ticks: 40)
    #expect(world.stockpiles[id]?.quantity(of: .grain) == 1)
}

@Test("scenario: chain building specs are catalogued")
func scenarioChainBuildingSpecsAreCatalogued() {
    let windmill = BuildingCatalog.spec(for: .windmill)
    #expect(windmill.footprint == Footprint(width: 2, height: 2))
    #expect(windmill.cost == 110)
    #expect(windmill.materialCost == [.wood: 3, .planks: 3])
    let expected: [BuildingKind: (Int64, [Good: Int])] = [
        .grainFarm: (60, [.wood: 2]),
        .mine: (120, [.wood: 4, .planks: 2]),
        .charcoalBurner: (70, [.wood: 3]),
        .smelter: (150, [.wood: 4, .planks: 4]),
        .toolsmith: (140, [.wood: 2, .planks: 4])
    ]
    for (kind, (cost, materials)) in expected {
        #expect(BuildingCatalog.spec(for: kind).cost == cost, "\(kind)")
        #expect(BuildingCatalog.spec(for: kind).materialCost == materials, "\(kind)")
    }
}

@Test("scenario: mine on grass is rejected")
func scenarioMineOnGrassIsRejected() {
    let world = grass()
    #expect(world.canPlace(.mine, at: TileCoordinate(x: 1, y: 1)) == .rejected(.needsTerrain(.mountain)))
}

@Test("scenario: mine on the mountainside is allowed")
func scenarioMineOnTheMountainsideIsAllowed() {
    var world = grass()
    world.terrainGrid[1 * 6 + 1] = .mountain
    world.terrainGrid[1 * 6 + 2] = .mountain
    #expect(world.canPlace(.mine, at: TileCoordinate(x: 1, y: 1)) == .allowed)
}

@Test("scenario: a house may not stand on rock")
func scenarioAHouseMayNotStandOnRock() {
    var world = grass()
    world.terrainGrid[1 * 6 + 1] = .mountain
    #expect(world.canPlace(.house, at: TileCoordinate(x: 1, y: 1)) == .rejected(.rockKeptForMines))
    #expect(world.canPlace(.house, at: TileCoordinate(x: 3, y: 1)) == .allowed)
    #expect(PlacementRejection.rockKeptForMines.code == "rock_kept_for_mines")
}

@Test("scenario: a road crosses rock")
func scenarioARoadCrossesRock() {
    var world = grass()
    world.terrainGrid[1 * 6 + 1] = .mountain
    #expect(world.canPlace(.road, at: TileCoordinate(x: 1, y: 1)) == .allowed)
}

@Test("scenario: a port stands on a rocky coast")
func scenarioAPortStandsOnARockyCoast() {
    var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .water, seed: 1)
    for tile in Footprint(width: 4, height: 8).tiles(anchor: TileCoordinate(x: 0, y: 0)) {
        world.terrainGrid[tile.y * 8 + tile.x] = .mountain
    }
    world.research.markResearched(.seafaring)
    let site = TileCoordinate(x: 3, y: 2)
    #expect(world.siteRejection(.port, at: site, for: .player, tileToIsland: world.tileToIslandMap()) == nil)
}

@Test("inland, only mines and roads may use rock")
func inlandOnlyMinesAndRoadsMayUseRock() {
    var world = grass()
    world.terrainGrid = world.terrainGrid.map { $0 == .grass ? .mountain : $0 }
    let site = TileCoordinate(x: 1, y: 1)
    let allowed = BuildingKind.allCases.filter { world.siteRejection($0, at: site, for: .player, tileToIsland: [:]) == nil }
    #expect(Set(allowed) == [.mine, .road])
}

@Test("scenario: a building already on rock keeps working")
func scenarioABuildingAlreadyOnRockKeepsWorking() throws {
    var world = grass()
    let id = try operational(.sheepFarm, in: &world, at: TileCoordinate(x: 1, y: 1))
    for tile in Footprint(width: 2, height: 2).tiles(anchor: TileCoordinate(x: 1, y: 1)) {
        world.terrainGrid[tile.y * 6 + tile.x] = .mountain
    }
    world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    run(&world, ticks: 40)
    #expect(world.buildings[id]?.state == .operational)
    #expect(world.stockpiles[id]?.quantity(of: .wool) == 1)
}

@Test("scenario: a plot on rock is not built on again")
func scenarioAPlotOnRockIsNotBuiltOnAgain() throws {
    var world = grass()
    let site = TileCoordinate(x: 1, y: 1)
    let id = try operational(.house, in: &world, at: site)
    world.terrainGrid[1 * 6 + 1] = .mountain
    world.burnDown(id)
    #expect(world.canPlace(.house, at: site) == .rejected(.tileOccupied))
    world.enqueue(.demolish(at: site))
    world.tick()
    #expect(world.canPlace(.house, at: site) == .rejected(.rockKeptForMines))
}

// MARK: - Wool and cloth chain (openspec/changes/add-wool-cloth-chain)

@Test("scenario: sheep farm shears wool")
func scenarioSheepFarmShearsWool() throws {
    var world = grass()
    let id = try operational(.sheepFarm, in: &world, at: TileCoordinate(x: 1, y: 1))
    run(&world, ticks: 40)
    #expect(world.stockpiles[id]?.quantity(of: .wool) == 1)
}

@Test("scenario: weaver weaves cloth from wool")
func scenarioWeaverWeavesClothFromWool() throws {
    var world = grass()
    let id = try operational(.weaver, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.wool, amount: 2)
    run(&world, ticks: 50)
    #expect(world.stockpiles[id]?.quantity(of: .cloth) == 1)
    #expect(world.stockpiles[id]?.quantity(of: .wool) == 0)
}

@Test("scenario: weaver needs two wool")
func scenarioWeaverNeedsTwoWool() throws {
    var world = grass()
    let id = try operational(.weaver, in: &world, at: TileCoordinate(x: 1, y: 1))
    world.stockpiles[id]?.deposit(.wool, amount: 1)
    run(&world, ticks: 60)
    #expect(world.stockpiles[id]?.quantity(of: .cloth) == 0)
    #expect(world.stockpiles[id]?.quantity(of: .wool) == 1)
}

@Test("scenario: wool chain building specs are catalogued")
func scenarioWoolChainBuildingSpecsAreCatalogued() {
    let expected: [BuildingKind: (cost: Int64, materials: [Good: Int])] = [
        .sheepFarm: (60, [.wood: 2]),
        .weaver: (120, [.wood: 3, .planks: 3])
    ]
    for (kind, price) in expected {
        let spec = BuildingCatalog.spec(for: kind)
        #expect(spec.footprint == Footprint(width: 2, height: 2), "\(kind)")
        #expect(spec.cost == price.cost, "\(kind)")
        #expect(spec.materialCost == price.materials, "\(kind)")
    }
    #expect(BuildingKind.sheepFarm.category == "gather")
    #expect(BuildingKind.weaver.category == "craft")
}

@Test("scenario: cloth reaches a warehouse")
func scenarioClothReachesAWarehouse() throws {
    var world = World.fixtureWithTerrain(width: 16, height: 12, fill: .grass, seed: 1)
    world.economy.credit(10000)
    world.enqueue(.place(.sheepFarm, at: TileCoordinate(x: 1, y: 1)))
    world.enqueue(.place(.sheepFarm, at: TileCoordinate(x: 4, y: 1)))
    world.enqueue(.place(.weaver, at: TileCoordinate(x: 7, y: 1)))
    world.enqueue(.place(.warehouse, at: TileCoordinate(x: 4, y: 4)))
    for x in 1 ... 9 {
        world.enqueue(.place(.road, at: TileCoordinate(x: x, y: 3)))
    }
    world.tick()
    run(&world, ticks: 900)
    let warehouse = try #require(world.buildings.first { $0.value.kind == .warehouse }?.key)
    #expect((world.stockpiles[warehouse]?.quantity(of: .cloth) ?? 0) >= 1)
}
