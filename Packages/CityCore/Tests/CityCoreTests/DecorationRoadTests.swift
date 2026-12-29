import Testing
@testable import CityCore

// Scenarios of openspec/changes/add-decorations: paving is no road.

private func spot(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// Open grass, all of it the player's.
private func meadow() -> World {
    var world = World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1)
    world.economy.balance = 5000
    return world
}

/// A house at (1,1)-(2,2) with three tiles leading up to it from below, the first of them a road.
private func house(paved: Bool) throws -> (World, EntityID) {
    var world = meadow()
    world.enqueue(.place(.house, at: spot(1, 1)))
    world.enqueue(.place(.road, at: spot(2, 5)))
    let way = [spot(2, 4), spot(2, 3)]
    if paved {
        world.enqueue(.decorate(.paving, at: way))
    } else {
        for tile in way {
            world.enqueue(.place(.road, at: tile))
        }
    }
    for _ in 0 ..< 60 {
        world.tick()
    }
    return try (world, #require(world.occupiedTiles[spot(1, 1)]))
}

@Test("scenario: a house beside paving")
func aHouseBesidePaving() throws {
    let (paved, home) = try house(paved: true)
    #expect(paved.buildingIssues()[home] == .noRoad)
    let (roaded, other) = try house(paved: false)
    #expect(roaded.buildingIssues()[other] != .noRoad)
}

/// A sawmill and a warehouse with wood, a road between them whose second tile is `gap`. Returns how many
/// carriers were ever under way.
private func carriers(gap: DecorationKind?) throws -> Int {
    var world = meadow()
    world.enqueue(.place(.sawmill, at: spot(1, 1)))
    world.enqueue(.place(.warehouse, at: spot(4, 4)))
    for x in 2 ... 5 where x != 3 || gap == nil {
        world.enqueue(.place(.road, at: spot(x, 3)))
    }
    if let gap {
        world.enqueue(.decorate(gap, at: [spot(3, 3)]))
    }
    var seen: Set<EntityID> = []
    for _ in 0 ..< 400 {
        world.tick()
        if let store = world.buildings.first(where: { $0.value.kind == .warehouse })?.key {
            world.stockpiles[store]?.deposit(.wood, amount: 1)
        }
        seen.formUnion(world.carriers.keys)
    }
    return seen.count
}

@Test("scenario: paving does not close a road gap")
func pavingDoesNotCloseARoadGap() throws {
    #expect(try carriers(gap: nil) > 0, "the control: with the road whole a carrier crosses")
    #expect(try carriers(gap: .paving) == 0)
}
