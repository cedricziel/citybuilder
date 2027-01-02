import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / Build costs with the view over water or a rival's island.

private let home = TileCoordinate(x: 2, y: 2)
/// Water, nearest the town.
private let offHome = Camera(centerX: 10, centerY: 4, zoom: 1)
/// Water, nearest the land across the strait.
private let offOther = Camera(centerX: 18, centerY: 4, zoom: 1)
private let onHome = Camera(centerX: 4, centerY: 4, zoom: 1)
private let onOther = Camera(centerX: 24, centerY: 4, zoom: 1)

/// Two islands, x 0..<8 and 22..<30, with the town's warehouse on the first.
private func strait(townStocked: Bool = true) throws -> World {
    var world = World.fixtureWithTerrain(width: 30, height: 12, fill: .water, seed: 1)
    for y in 0 ..< 12 {
        for x in 0 ..< 30 where x < 8 || x >= 22 {
            world.terrainGrid[y * 30 + x] = .grass
        }
    }
    world.economy.balance = 100_000
    // The fixture pays for any site.
    world.testMaterialCredits = [:]
    let store = insert(.warehouse, at: home, in: &world)
    if townStocked { try stock(store, in: &world) }
    return lookingNamed(world, at: home)
}

/// A rival across the strait. Their store holds the goods the town's doesn't.
private func rivalAcross(townStocked: Bool) throws -> World {
    var world = try strait(townStocked: townStocked)
    let theirs = TileCoordinate(x: 24, y: 2)
    let center = insert(.townCenter, at: theirs, owner: .rival(1), in: &world)
    if !townStocked { try stock(center, in: &world) }
    world.rivals = try [RivalTown(
        id: 1, name: "Ravenmoor", islandID: #require(world.tileToIslandMap()[theirs]), culture: .mediterranean,
        colour: .crimson, age: world.age, treasury: 100, townCenterID: center, ai: RivalAIState()
    )]
    return world
}

private func stock(_ store: EntityID, in world: inout World) throws {
    var pile = try #require(world.stockpiles[store])
    _ = pile.deposit(.wood, amount: 40)
    _ = pile.deposit(.planks, amount: 40)
    _ = pile.deposit(.iron, amount: 40)
    world.stockpiles[store] = pile
}

@MainActor
private func session(_ world: World, _ camera: Camera) -> GameSession {
    var world = world
    world.camera = camera
    return GameSession(world: world)
}

@MainActor
private func tile(_ kind: BuildingKind, in session: GameSession) throws -> BuildTrayTile {
    try #require(session.buildTrayTiles.first { $0.kind == kind })
}

@MainActor
private func look(_ camera: Camera, in session: GameSession) {
    session.updateCamera { $0 = camera }
    session.step()
}

@MainActor
@Test("scenario: over water the tiles show the town's stock", arguments: Language.shipped)
func tilesOverWaterShowTheTownsStock(language: Language) throws {
    let session = try session(strait(), offHome)
    try Language.$scoped.withValue(language) {
        for tile in session.buildTrayTiles where !tile.isLocked {
            #expect(!tile.isMissingGoods, "\(tile.kind): \(tile.spokenLabel)")
        }
        let watch = try tile(.fireWatch, in: session)
        #expect(watch.spokenLabel == "\(BuildTool.place(.fireWatch).displayName), \(session.drawerCaption(for: .fireWatch))")
    }
}

@MainActor
@Test("scenario: over water the strip's chips count the town's stock")
func chipsOverWaterCountTheTownsStock() throws {
    let session = try session(strait(), offHome)
    session.selectTool(.place(.fireWatch))
    let breakdown = try #require(session.armedCostBreakdown)
    #expect(!breakdown.isEmpty)
    #expect(breakdown.values.allSatisfy { $0.status == .ok && $0.have == 40 })
}

@MainActor
@Test("a site over water counts the town's stock")
func siteOverWaterCountsTheTownsStock() throws {
    let session = try session(strait(), offHome)
    let breakdown = try #require(session.costBreakdown(for: .fireWatch, anchor: TileCoordinate(x: 10, y: 4)))
    #expect(breakdown.values.allSatisfy { $0.status == .ok })
}

@MainActor
@Test("over water nearer a stranger's land, their own island still counts")
func overWaterNearOtherLandTheirIslandCounts() throws {
    let session = try session(strait(), offOther)
    #expect(try !tile(.fireWatch, in: session).isMissingGoods)
}

@MainActor
@Test("land in view counts for itself, stocked or not")
func landInViewCountsForItself() throws {
    let session = try session(strait(), onOther)
    #expect(try tile(.fireWatch, in: session).isMissingGoods)
}

@MainActor
@Test("over water the island last looked at counts, when it is theirs")
func overWaterTheIslandLastLookedAtCounts() throws {
    var world = try strait()
    // A second town across the strait, with an empty store.
    insert(.warehouse, at: TileCoordinate(x: 24, y: 2), in: &world)
    let session = session(world, onOther)
    look(offHome, in: session)
    #expect(try tile(.fireWatch, in: session).isMissingGoods)
    look(onHome, in: session)
    look(offOther, in: session)
    #expect(try !tile(.fireWatch, in: session).isMissingGoods)
}

@MainActor
@Test("scenario: over a rival's island the town's stock counts", arguments: [true, false])
func overARivalsIslandTheTownsStockCounts(townStocked: Bool) throws {
    let session = try session(rivalAcross(townStocked: townStocked), onOther)
    #expect(try tile(.fireWatch, in: session).isMissingGoods != townStocked)
    session.selectTool(.place(.fireWatch))
    let chips = try #require(session.armedCostBreakdown)
    let site = try #require(session.costBreakdown(for: .fireWatch, anchor: TileCoordinate(x: 26, y: 8)))
    for breakdown in [chips, site] {
        #expect(!breakdown.isEmpty)
        #expect(breakdown.values.allSatisfy { $0.have == (townStocked ? 40 : 0) })
    }
}
