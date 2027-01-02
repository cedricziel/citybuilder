import Testing
@testable import CityCore
@testable import CityUI

// The cost of a port whose anchor lies over water. Spec:
// `buildings-and-construction` / Placement rejected when island materials are short.

private let overWater = TileCoordinate(x: 7, y: 4)

/// Water west of x = 8, and a town on the island holding exactly a port's materials.
@MainActor
private func coastSession() throws -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 12, fill: .grass, seed: 1)
    for tileY in 0 ..< world.mapHeight {
        for tileX in 0 ..< 8 {
            world.terrainGrid[tileY * world.mapWidth + tileX] = .water
        }
    }
    // Over water the tray goes by the player's own town, so the stock is in their store.
    world.testMaterialCredits = [:]
    let store = insert(.warehouse, at: TileCoordinate(x: 12, y: 4), in: &world)
    var pile = try #require(world.stockpiles[store])
    for (good, amount) in BuildingCatalog.spec(for: .port).materialCost {
        _ = pile.deposit(good, amount: amount)
    }
    world.stockpiles[store] = pile
    world.camera = Camera(centerX: Double(overWater.x), centerY: Double(overWater.y), zoom: 1)
    world.economy.balance = 100_000
    return GameSession(world: world)
}

@MainActor
@Test("scenario: the ghost counts the same island")
func ghostCountsTheSameIsland() throws {
    let session = try coastSession()
    session.selectTool(.place(.port))
    session.handleHover(at: overWater)
    let ghost = try #require(session.ghostState())
    let breakdown = try #require(ghost.costBreakdown)
    let short = breakdown.filter(\.value.isShort)
    #expect(short.isEmpty)
    #expect(breakdown[.wood]?.have == 8)
}

@MainActor
@Test("a coastal building's tray tile counts its island from a centre over water")
func coastalTrayTileCountsItsIslandFromACentreOverWater() throws {
    let session = try coastSession()
    let port = try #require(session.buildTrayTiles.first { $0.kind == .port })
    #expect(!port.isMissingGoods)
}
