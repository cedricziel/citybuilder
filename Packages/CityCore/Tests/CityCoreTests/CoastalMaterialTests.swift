import Testing
@testable import CityCore

// Materials for a port or shipyard, whose anchor may lie over water. Spec:
// `buildings-and-construction` / Placement rejected when island materials are short.

/// A flat map, everything researched, with water wherever `water` says so.
private func coast(width: Int = 12, height: Int = 8, water: (Int, Int) -> Bool) -> World {
    var world = World.fixtureWithTerrain(width: width, height: height, fill: .grass, seed: 1)
    for tileY in 0 ..< height {
        for tileX in 0 ..< width where water(tileX, tileY) {
            world.terrainGrid[tileY * width + tileX] = .water
        }
    }
    world.islands = IslandDetector.detectIslands(
        width: width, height: height, terrain: world.terrainGrid, mapHeightForClimate: height, seed: 1
    )
    world.testMaterialCredits = [:]
    world.economy.credit(10000)
    return world
}

private func addStore(to world: inout World, at anchor: TileCoordinate, holding goods: [Good: Int]) -> EntityID {
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw &+= 1
    world.buildings[id] = Building(id: id, kind: .warehouse, anchor: anchor, state: .operational)
    for tile in BuildingCatalog.spec(for: .warehouse).footprint.tiles(anchor: anchor) {
        world.occupiedTiles[tile] = id
    }
    var stockpile = Stockpile(capacity: 200)
    for (good, amount) in goods {
        _ = stockpile.deposit(good, amount: amount)
    }
    world.stockpiles[id] = stockpile
    return id
}

private func held(_ store: EntityID, in world: World) -> [Good: Int] {
    world.stockpiles[store]?.contents.filter { $0.value > 0 } ?? [:]
}

/// Water west of x = 4, so a building anchored at x = 3 has its corner over it.
private func westCoast() -> World {
    coast { tileX, _ in tileX < 4 }
}

private let overWater = TileCoordinate(x: 3, y: 1)
private let inland = TileCoordinate(x: 7, y: 1)

@Test("scenario: a port with its corner over water is built from its island", arguments: [BuildingKind.port, .shipyard])
func portWithItsCornerOverWaterIsBuiltFromItsIsland(kind: BuildingKind) throws {
    var world = westCoast()
    let cost = BuildingCatalog.spec(for: kind).materialCost
    let store = addStore(to: &world, at: inland, holding: cost)
    #expect(world.canPlace(kind, at: overWater) == .allowed)

    world.pendingCommands.append(.place(kind, at: overWater))
    _ = world.tick()

    let id = try #require(world.occupiedTiles[overWater])
    #expect(world.buildings[id]?.materialsDelivered == cost)
    #expect(world.buildings[id]?.constructionState != .waitingForMaterials)
    #expect(held(store, in: world).isEmpty)
}

@Test("scenario: a port with its corner over water names what is missing")
func portWithItsCornerOverWaterNamesWhatIsMissing() {
    var world = westCoast()
    _ = addStore(to: &world, at: inland, holding: [.wood: 8, .planks: 4])
    #expect(world.canPlace(.port, at: overWater) == .rejected(.insufficientMaterials([.planks: 2])))
}

/// A port at (4, 2) has water at its corner, the eastern island's shore at
/// (5, 2) and the western island's at (4, 4). The west is found first by the
/// island scan, so it has the lower ID.
private func strait() -> World {
    coast { tileX, tileY in
        let west = tileX <= 1 || (tileX <= 4 && tileY >= 4)
        let east = tileX >= 5 && (1 ... 2).contains(tileY)
        return !west && !east
    }
}

private let acrossTheStrait = TileCoordinate(x: 4, y: 2)
private let westStore = TileCoordinate(x: 0, y: 0)
private let eastStore = TileCoordinate(x: 7, y: 0)

@Test("scenario: a footprint on two islands belongs to its first land tile's island")
func footprintOnTwoIslandsBelongsToItsFirstLandTilesIsland() throws {
    var world = strait()
    // The 3×3 stores reach a row beyond the thin eastern island; their other rows stand on it.
    let cost = BuildingCatalog.spec(for: .port).materialCost
    let west = addStore(to: &world, at: westStore, holding: [.wood: 50, .planks: 50])
    let east = addStore(to: &world, at: eastStore, holding: cost)
    let westIsland = try #require(world.islandID(at: TileCoordinate(x: 4, y: 4)))
    let eastIsland = try #require(world.islandID(at: TileCoordinate(x: 5, y: 2)))
    #expect(westIsland < eastIsland)

    world.pendingCommands.append(.place(.port, at: acrossTheStrait))
    _ = world.tick()

    let id = try #require(world.occupiedTiles[acrossTheStrait])
    #expect(world.buildings[id]?.materialsDelivered == cost)
    #expect(held(east, in: world).isEmpty)
    #expect(held(west, in: world) == [.wood: 50, .planks: 50])
}
