import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// Spec: openspec/changes/build-ships-to-order, `rendering-2_5d` / Port and shipyard animate while
// operational.

private let anchor = TileCoordinate(x: 4, y: 4)

/// A shipyard with water on its north side.
private func world(awaitsOrder: Bool, state: BuildingState = .operational) -> World {
    var world = World.fixtureWithTerrain(width: 16, height: 16, fill: .grass, seed: 1)
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw &+= 1
    let tiles = BuildingCatalog.spec(for: .shipyard).footprint.tiles(anchor: anchor)
    var yard = Building(
        id: id, kind: .shipyard, anchor: anchor, state: state,
        landFaceTiles: tiles.filter { $0.y > anchor.y }, seaFaceTiles: tiles.filter { $0.y == anchor.y }
    )
    yard.awaitsShipOrder = awaitsOrder
    world.buildings[id] = yard
    for tile in tiles {
        world.occupiedTiles[tile] = id
    }
    return world
}

private func spec(_ world: World) throws -> SpriteSpec {
    let snapshot = world.snapshot()
    return try #require(SnapshotReconciler.buildingSprites(in: snapshot, xRange: 0 ... 15, yRange: 0 ... 15, roadLinks: nil).first)
}

@MainActor
private func textureName(_ world: World) throws -> String? {
    let scene = IsoWorldScene()
    scene.hasSprite = { _ in true }
    let node = try #require(scene.makeBuildingNode(for: spec(world)) as? SKSpriteNode)
    return node.userData?[IsoWorldScene.textureNameKey] as? String
}

/// The test bundle has no atlas, so no building animates here: the picture tells the two apart.
@MainActor
@Test("scenario: a shipyard without an order rests")
func shipyardWithoutAnOrderRests() throws {
    #expect(try textureName(world(awaitsOrder: true)) == "building-shipyard-n-operational-4")
    #expect(try textureName(world(awaitsOrder: false)) == nil)
}

/// The spec is the node's key, so an order swaps the picture.
@Test("an order changes the shipyard's sprite spec")
func orderChangesTheSpec() throws {
    #expect(try spec(world(awaitsOrder: true)) != spec(world(awaitsOrder: false)))
}

@Test("a yard being built is not at rest")
func yardBeingBuiltIsNotAtRest() throws {
    #expect(try spec(world(awaitsOrder: true, state: .constructing)) == spec(world(awaitsOrder: false, state: .constructing)))
}
