@testable import CityCore
@testable import CityUI

// Shared setup for the `show-the-road-gap` scenarios in the shell.

func at(x: Int, y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// Grass with its islands found, and nothing to pay materials with.
func roadGapWorld(width: Int = 24, height: Int = 24) -> World {
    var world = World.fixtureWithTerrain(width: width, height: height, fill: .grass, seed: 1)
    world.economy.balance = 1000
    findIslands(in: &world)
    world.camera = Camera(centerX: 9, centerY: 9, zoom: 1)
    world.testMaterialCredits = [:]
    return world
}

func findIslands(in world: inout World) {
    world.islands = IslandDetector.detectIslands(
        width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid, mapHeightForClimate: world.mapHeight, seed: 1
    )
}

/// Puts a building straight into the world, without placement or construction.
@discardableResult
func inject(_ kind: BuildingKind, _ x: Int, _ y: Int, in world: inout World, state: BuildingState = .operational) -> EntityID {
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw &+= 1
    let anchor = at(x: x, y: y)
    world.buildings[id] = Building(id: id, kind: kind, anchor: anchor, state: state)
    for tile in BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor) {
        world.occupiedTiles[tile] = id
    }
    world.stockpiles[id] = World.newStockpile(for: kind)
    return id
}

func layRoads(_ xs: ClosedRange<Int>, y: Int, in world: inout World) {
    for x in xs {
        inject(.road, x, y, in: &world)
        world.roadGraph.addRoad(at: at(x: x, y: y))
    }
}

/// A sawmill's road on the left and a town center's on the right, both on
/// row 10, with x 7 to 11 free between them. One tick has passed, so the
/// sawmill's card says what is wrong.
func worldWithAGap(
    townCenterAt townCenter: Int = 12, width: Int = 24, height: Int = 24, configure: (inout World) -> Void = { _ in }
) -> World {
    var world = roadGapWorld(width: width, height: height)
    inject(.sawmill, 4, 8, in: &world)
    inject(.townCenter, townCenter, 7, in: &world)
    layRoads(4 ... 6, y: 10, in: &world)
    layRoads(townCenter ... townCenter + 2, y: 10, in: &world)
    configure(&world)
    world.tick()
    return world
}

let gapSawmill = at(x: 4, y: 8)
let gapTiles = (7 ... 11).map { at(x: $0, y: 10) }

/// A session on an iPhone, its First steps card put away.
@MainActor
func phoneSession(_ world: World) -> GameSession {
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.undoIdiom = .phone
    session.confirmsBuildingPlacement = true
    session.hideFirstSteps()
    return session
}

/// A session with the sawmill's card open.
@MainActor
func session(inspecting world: World, at tile: TileCoordinate = gapSawmill) -> GameSession {
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.undoIdiom = .phone
    session.confirmsBuildingPlacement = true
    session.selectedTile = tile
    return session
}

/// The sawmill's gap view, opened from its card.
@MainActor
func gapViewSession(_ world: World = worldWithAGap()) -> GameSession {
    let session = session(inspecting: world)
    session.showRoadGap()
    return session
}
