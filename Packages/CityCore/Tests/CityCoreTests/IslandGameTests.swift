import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/add-reason-to-sail (world-terrain).

/// A new sandbox island game on the archipelago.
private func islandGame(
    seed: UInt64 = 0, culture: Culture = .northernEuropean, difficulty: Difficulty = .normal, rivals: Bool = true
) -> World {
    World.newGame(
        layout: .archipelago, seed: seed, culture: culture, difficulty: difficulty, rivals: rivals, islandGame: true
    )
}

private func island(_ id: IslandID?, in world: World) throws -> Island {
    try #require(world.islands.first { $0.id == id })
}

private func homeIsland(of world: World) throws -> Island {
    try island(world.homeIslandID(in: world.tileToIslandMap()), in: world)
}

private func colonyIsland(of world: World) throws -> Island {
    try island(world.colonyIslandID, in: world)
}

/// The first anchor on `island` whose footprint is free grass of that
/// island, so only rules other than the site's can refuse `kind` there.
private func freeSite(for kind: BuildingKind, on island: Island, in world: World) throws -> TileCoordinate {
    let footprint = BuildingCatalog.spec(for: kind).footprint
    let map = world.tileToIslandMap()
    return try #require(world.testFirstTile(onIsland: island.id) { anchor in
        footprint.tiles(anchor: anchor).allSatisfy {
            map[$0] == island.id && world.terrain(at: $0) == .grass && world.occupiedTiles[$0] == nil
        }
    })
}

@Test("scenario: other games are not island games")
func scenarioOtherGamesAreNotIslandGames() {
    let worlds = [
        World.newGame(),
        World.newGame(layout: .singleIsland, seed: 3, islandGame: true),
        World.newGame(layout: .singleIsland, seed: 7, culture: .northernEuropean, scenario: .islandRivalry),
        World.newGame(
            chapter: Chapter.testChapter(layout: .archipelago), difficulty: .normal, culture: .northernEuropean
        )
    ]
    for world in worlds {
        #expect(!world.isIslandGame)
        #expect(world.colonyIslandID == nil)
    }
}

@Test("scenario: the luxury grows on the colony and not at home", arguments: Array(UInt64(0) ..< 50))
func scenarioTheLuxuryGrowsOnTheColonyAndNotAtHome(seed: UInt64) throws {
    for culture in Culture.allCases {
        let world = islandGame(seed: seed, culture: culture)
        let colony = try colonyIsland(of: world)
        let home = try homeIsland(of: world)
        let needed = try #require(culture.luxuryChain.garden.climate)
        #expect(colony.id != home.id)
        #expect(colony.climate == needed, "\(culture) seed \(seed)")
        #expect(home.climate != needed, "\(culture) seed \(seed)")
        // The smallest island other than home that holds a town center.
        let map = world.tileToIslandMap()
        let settled = Set(world.buildings.values.filter { $0.kind == .townCenter }.compactMap { map[$0.anchor] })
        let others = world.islands.filter { $0.id != home.id && settled.contains($0.id) }
        #expect(colony.tileCount == others.map(\.tileCount).min())
    }
}

@Test("scenario: the colony belongs to the player on hard", arguments: Array(UInt64(0) ..< 50))
func scenarioTheColonyBelongsToThePlayerOnHard(seed: UInt64) throws {
    let world = islandGame(seed: seed, difficulty: .hard)
    let colony = try colonyIsland(of: world)
    #expect(!world.rivals.isEmpty)
    #expect(world.owner(ofIsland: colony.id) == .player)
    let map = world.tileToIslandMap()
    let center = try #require(world.buildings.values.first { $0.kind == .townCenter && map[$0.anchor] == colony.id })
    #expect(center.owner == .player)
}

@Test("scenario: hops do not grow at home")
func scenarioHopsDoNotGrowAtHome() throws {
    var world = islandGame()
    world.research.markResearched(.cultivation)
    let home = try homeIsland(of: world)
    let site = try freeSite(for: .hopGarden, on: home, in: world)
    #expect(world.canPlace(.hopGarden, at: site) == .rejected(.wrongClimate(.hopGarden, on: home.id)))
    #expect(PlacementRejection.wrongClimate(.hopGarden, on: home.id).code == "wrong_climate")
}

@Test("scenario: hops grow on the colony")
func scenarioHopsGrowOnTheColony() throws {
    var world = islandGame()
    world.research.markResearched(.cultivation)
    let site = try freeSite(for: .hopGarden, on: colonyIsland(of: world), in: world)
    #expect(world.canPlace(.hopGarden, at: site) == .allowed)
}

@Test("scenario: gardens grow everywhere in other games")
func scenarioGardensGrowEverywhereInOtherGames() throws {
    var world = World.newGame(layout: .archipelago, seed: 0)
    world.research.markResearched(.cultivation)
    let home = try homeIsland(of: world)
    #expect(home.climate == .tropical)
    let site = try freeSite(for: .hopGarden, on: home, in: world)
    #expect(world.canPlace(.hopGarden, at: site) == .allowed)
}

@Test("a rival's garden needs the right climate too")
func rivalGardenNeedsTheRightClimate() throws {
    let world = islandGame()
    let rival = try #require(world.rivals.first { rival in
        world.islands.first { $0.id == rival.islandID }?.climate != rival.culture.luxuryChain.garden.climate
    })
    let garden = rival.culture.luxuryChain.garden
    let site = try freeSite(for: garden, on: island(rival.islandID, in: world), in: world)
    #expect(
        world.canPlace(garden, at: site, for: rival.owner) == .rejected(.wrongClimate(garden, on: rival.islandID))
    )
}

@Test("the climate is checked after the site and before the materials")
func climateComesAfterTheSiteAndBeforeTheMaterials() throws {
    var world = islandGame()
    world.research.markResearched(.cultivation)
    let home = try homeIsland(of: world)
    let site = try freeSite(for: .hopGarden, on: home, in: world)
    for id in world.stockpiles.keys {
        world.stockpiles[id] = Stockpile(capacity: 0)
    }
    #expect(world.canPlace(.hopGarden, at: site) == .rejected(.wrongClimate(.hopGarden, on: home.id)))
    let center = try #require(world.buildings.values.first { $0.kind == .townCenter && $0.owner == .player })
    #expect(world.canPlace(.hopGarden, at: center.anchor) != .rejected(.wrongClimate(.hopGarden, on: home.id)))
}

@Test("the four gardens have their climates")
func gardensHaveTheirClimates() {
    #expect(BuildingKind.hopGarden.climate == .temperate)
    #expect(BuildingKind.vineyard.climate == .tropical)
    #expect(BuildingKind.teaGarden.climate == .tropical)
    #expect(BuildingKind.coffeeGrove.climate == .tropical)
    let gardens = Set(Culture.allCases.map(\.luxuryChain.garden))
    #expect(BuildingKind.allCases.allSatisfy { ($0.climate != nil) == gardens.contains($0) })
}

@Test("scenario: the colony is named before a nearer island")
func scenarioTheColonyIsNamedBeforeANearerIsland() throws {
    var world = islandGame()
    let map = world.tileToIslandMap()
    let home = try homeIsland(of: world)
    let northEast = try island(world.islandID(at: TileCoordinate(x: 220, y: 50)), in: world)
    #expect(world.owner(ofIsland: northEast.id) == .player)
    #expect(northEast.climate == .temperate)
    // Wherever world generation puts the home town, stand it nearer to the
    // north-east island than to the colony.
    let center = try #require(world.townCenter(onIsland: home.id, tileToIsland: map))
    world.buildings[center.id] = Building(
        id: center.id, kind: .townCenter, anchor: TileCoordinate(x: 170, y: 125),
        state: .operational, ticksSincePlacement: 0
    )
    #expect(world.island(toGrow: .hopGarden, from: home.id)?.id == world.colonyIslandID)
}

@Test("the nearest of the player's islands is named when the colony does not grow the crop")
func nearestIslandWhenTheColonyDoesNotGrowTheCrop() throws {
    let world = islandGame()
    let home = try homeIsland(of: world)
    // Grapes: not on the temperate colony. The south-east island is
    // tropical too, but a rival's.
    let southEast = try #require(world.islandID(at: TileCoordinate(x: 230, y: 240)))
    #expect(world.owner(ofIsland: southEast) != .player)
    #expect(world.island(toGrow: .vineyard, from: southEast)?.id == home.id)
}

/// Stands the town center of `id` at `anchor`, for lookups that measure
/// between town centers.
private func moveTownCenter(on id: IslandID, to anchor: TileCoordinate, in world: inout World) throws {
    let center = try #require(world.townCenter(onIsland: id, tileToIsland: world.tileToIslandMap()))
    world.buildings[center.id] = Building(
        id: center.id, kind: .townCenter, anchor: anchor, state: .operational, ticksSincePlacement: 0
    )
}

/// Seed 0 without rivals and with no colony: the player's hops grow on the
/// north-east, north-west and south-west islands.
private func islandGameWithoutAColony() -> World {
    var world = islandGame(rivals: false)
    world.islandGame = IslandGame(colonyIslandID: nil)
    return world
}

@Test("the nearer of the islands that grow the crop is named")
func theNearerOfTheIslandsThatGrowTheCropIsNamed() throws {
    var world = islandGameWithoutAColony()
    let home = try homeIsland(of: world)
    let southWest = try #require(world.islandID(at: TileCoordinate(x: 70, y: 230)))
    // Toward the south-west island, which has the highest ID of the three.
    try moveTownCenter(on: home.id, to: TileCoordinate(x: 120, y: 180), in: &world)
    #expect(world.island(toGrow: .hopGarden, from: home.id)?.id == southWest)
}

@Test("of two islands equally near, the lower ID is named")
func ofTwoIslandsEquallyNearTheLowerIDIsNamed() throws {
    var world = islandGameWithoutAColony()
    let home = try homeIsland(of: world)
    let northEast = try #require(world.islandID(at: TileCoordinate(x: 220, y: 50)))
    let northWest = try #require(world.islandID(at: TileCoordinate(x: 60, y: 60)))
    // Mirrored about the home town center, and nearer than the third.
    try moveTownCenter(on: home.id, to: TileCoordinate(x: 140, y: 130), in: &world)
    try moveTownCenter(on: northEast, to: TileCoordinate(x: 210, y: 60), in: &world)
    try moveTownCenter(on: northWest, to: TileCoordinate(x: 70, y: 60), in: &world)
    #expect(world.island(toGrow: .hopGarden, from: home.id)?.id == min(northEast, northWest))
}

@Test("only an island game writes its key into the save")
func onlyAnIslandGameWritesItsKey() throws {
    func keys(_ world: World) throws -> [String] {
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(world))
        return try Array(#require(object as? [String: Any]).keys)
    }
    #expect(try !keys(World.newGame(layout: .archipelago, seed: 0)).contains("islandGame"))
    #expect(try keys(islandGame()).contains("islandGame"))
}
