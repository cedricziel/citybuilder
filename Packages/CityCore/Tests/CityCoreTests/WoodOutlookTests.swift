import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/let-a-wood-last: forestry and
// warehouses-and-logistics.

private let hutAnchor = TileCoordinate(x: 6, y: 4)
private let foresterAnchor = TileCoordinate(x: 8, y: 4)

private func stand(
    _ kind: BuildingKind, at anchor: TileCoordinate, in world: inout World,
    owner: Owner = .player, state: BuildingState = .operational
) -> EntityID {
    let id = world.testPlace(kind, at: anchor, owner: owner)
    world.buildings[id]?.state = state
    return id
}

private func grass() -> World {
    World.fixtureWithTerrain(width: 16, height: 12, fill: .grass, seed: 1)
}

/// A map where no tree can grow: sand everywhere.
private func sand() -> World {
    World.fixtureWithTerrain(width: 16, height: 12, fill: .beach, seed: 1)
}

private func outlook(_ world: World) -> WoodOutlook {
    world.woodOutlook(anchor: hutAnchor, owner: .player)
}

@Test(
    "scenario: a forester that can plant in reach keeps a lumberjack in trees",
    arguments: [BuildingState.operational, .constructing]
)
func scenarioAForesterThatCanPlantInReachKeepsALumberjackInTrees(state: BuildingState) {
    var world = grass()
    _ = stand(.forester, at: foresterAnchor, in: &world, state: state)
    #expect(outlook(world) == .forester)
}

@Test("scenario: a full wood shared with a forester still counts")
func scenarioAFullWoodSharedWithAForesterStillCounts() {
    var world = World.fixtureWithTerrain(width: 16, height: 12, fill: .forest, seed: 1)
    _ = stand(.forester, at: foresterAnchor, in: &world)
    #expect(outlook(world) == .forester)
}

@Test("scenario: a forester with no room in reach is told apart")
func scenarioAForesterWithNoRoomInReachIsToldApart() {
    var world = sand()
    _ = stand(.forester, at: foresterAnchor, in: &world)
    #expect(outlook(world) == .foresterWithoutRoom)
}

@Test("scenario: without a forester in reach the trees run out")
func scenarioWithoutAForesterInReachTheTreesRunOut() {
    var world = grass()
    _ = stand(.forester, at: TileCoordinate(x: 14, y: 9), in: &world)
    _ = stand(.forester, at: foresterAnchor, in: &world, owner: .rival(1))
    #expect(outlook(world) == .runsOut)
}

@Test("scenario: felled trees of an old forest come back")
func scenarioFelledTreesOfAnOldForestComeBack() throws {
    var world = grass()
    let island = try #require(world.islandID(at: hutAnchor))
    world.islandGame = IslandGame(colonyIslandID: nil)
    world.islandGame?.islandsToSettle = [
        IslandToSettle(islandID: island, townCenterSite: TileCoordinate(x: 0, y: 0), isSettled: true)
    ]
    #expect(outlook(world) == .regrows)
}

@Test("scenario: the snapshot says what keeps each lumberjack in trees")
func scenarioTheSnapshotSaysWhatKeepsEachLumberjackInTrees() {
    var world = grass()
    let hut = stand(.lumberjackHut, at: hutAnchor, in: &world)
    _ = stand(.forester, at: foresterAnchor, in: &world)
    #expect(world.snapshot().woodOutlooks == [hut: .forester])
}

/// A lumberjack with no tree in reach on a road to a warehouse.
private func bareHut(on world: inout World, forester: Bool) -> EntityID {
    let hut = stand(.lumberjackHut, at: hutAnchor, in: &world)
    if forester { _ = stand(.forester, at: foresterAnchor, in: &world) }
    _ = stand(.warehouse, at: TileCoordinate(x: 10, y: 7), in: &world)
    world.testMaterialCredits = [:]
    for x in 6 ... 12 {
        world.enqueue(.place(.road, at: TileCoordinate(x: x, y: 6)))
    }
    world.tick()
    return hut
}

@Test("scenario: a bare lumberjack waits for its forester without an issue")
func scenarioABareLumberjackWaitsForItsForesterWithoutAnIssue() {
    var world = grass()
    let hut = bareHut(on: &world, forester: true)
    #expect(world.buildingIssues()[hut] == nil)
}

@Test("scenario: a bare lumberjack whose forester has no room reports it")
func scenarioABareLumberjackWhoseForesterHasNoRoomReportsIt() {
    var world = sand()
    for x in 0 ..< 16 {
        world.terrainGrid[6 * 16 + x] = .grass
    }
    let hut = bareHut(on: &world, forester: true)
    #expect(world.buildingIssues()[hut] == .noRoomForTrees)
}

@Test("a bare lumberjack without a forester still reports no trees")
func aBareLumberjackWithoutAForesterStillReportsNoTrees() {
    var world = grass()
    let hut = bareHut(on: &world, forester: false)
    #expect(world.buildingIssues()[hut] == .noTreesInReach)
}
