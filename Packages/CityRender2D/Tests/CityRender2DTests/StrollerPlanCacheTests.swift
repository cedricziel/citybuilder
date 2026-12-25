import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// rendering-2_5d / Residents stroll the streets: the planner runs for a snapshot, not for a frame.

/// A house at (2, 2) with a road along row 4 up to `roadLength`.
private func town(tick: UInt64, roadLength: Int = 8, residents: UInt32 = 9) throws -> WorldSnapshot {
    var world = World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1)
    world.enqueue(.place(.house, at: TileCoordinate(x: 2, y: 2)))
    for x in 0 ..< roadLength {
        world.enqueue(.place(.road, at: TileCoordinate(x: x, y: 4)))
    }
    for _ in 0 ..< 40 {
        world.tick()
    }
    let base = world.snapshot()
    var pop = HousePopulation()
    pop.population = residents
    let house = try #require(base.occupiedTiles[TileCoordinate(x: 2, y: 2)])
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: base.mapWidth, mapHeight: base.mapHeight,
        terrainGrid: base.terrainGrid, occupiedTiles: base.occupiedTiles, buildings: base.buildings, carriers: [],
        economy: base.economy, totalPopulation: 0, camera: base.camera, housePopulations: [house: pop]
    )
}

@MainActor
@Test("scenario: frames between ticks reuse the strollers' plan")
func theStrollersArePlannedOncePerSnapshot() throws {
    let scene = IsoWorldScene()
    let first = try town(tick: 180)
    for frame in 0 ..< 6 {
        scene.reconcileStrollers(with: first, now: Double(frame) / 60)
    }
    #expect(scene.strollerPlan.computations == 1)

    var panned = first
    panned.camera = Camera(centerX: 7, centerY: 7, zoom: 1)
    scene.reconcileStrollers(with: panned, now: 0.1)
    #expect(scene.strollerPlan.computations == 1)

    var ticked = first
    ticked.tickCount = 181
    scene.reconcileStrollers(with: ticked, now: 0.2)
    #expect(scene.strollerPlan.computations == 2)
}

@MainActor
@Test("a road or a household that changes while paused plans the strollers again")
func aChangeWithoutATickPlansAgain() throws {
    let scene = IsoWorldScene()
    try scene.reconcileStrollers(with: town(tick: 180), now: 0)
    #expect(scene.strollerNodes.count == 3)

    try scene.reconcileStrollers(with: town(tick: 180, roadLength: 2), now: 0.1)
    #expect(scene.strollerPlan.computations == 2)

    try scene.reconcileStrollers(with: town(tick: 180, roadLength: 2, residents: 3), now: 0.2)
    #expect(scene.strollerPlan.computations == 3)
    #expect(scene.strollerNodes.count == 1)
}
