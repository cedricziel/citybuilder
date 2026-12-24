import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

/// A felled or planted tree leaves every tile's blend class alone, so the scene keeps its transitions
/// and backdrop. Each case is compared with a scene that built everything from the changed grid.
private let side = 12

/// Water round a beach, round a grass core with a wood and two rocks in it.
private let island: [TerrainType] = (0 ..< side * side).map { index in
    let x = index % side, y = index / side
    if !(2 ... 9).contains(x) || !(2 ... 9).contains(y) { return .water }
    if !(3 ... 8).contains(x) || !(3 ... 8).contains(y) { return .beach }
    if (4 ... 6).contains(x), (4 ... 6).contains(y) { return .forest }
    return y == 7 && x >= 6 ? .mountain : .grass
}

private func painted(_ grid: [TerrainType], _ tiles: [(Int, Int)], _ kind: TerrainType) -> [TerrainType] {
    var grid = grid
    for (x, y) in tiles {
        grid[y * side + x] = kind
    }
    return grid
}

private func snapshot(_ grid: [TerrainType]) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: side, height: side, fill: .water, seed: 1).snapshot()
    return WorldSnapshot(
        tickCount: base.tickCount, simulatedTime: base.simulatedTime, mapWidth: side, mapHeight: side, terrainGrid: grid,
        occupiedTiles: [:], buildings: [:], carriers: base.carriers, economy: base.economy,
        totalPopulation: base.totalPopulation, camera: Camera(centerX: 6, centerY: 6, zoom: 1),
        date: GameDate(year: 1200, season: .summer)
    )
}

@MainActor
private final class Source: IsoWorldDataSource {
    var snapshot: WorldSnapshot
    init(_ snapshot: WorldSnapshot) {
        self.snapshot = snapshot
    }

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }
}

@MainActor
private func scene(_ source: Source) -> IsoWorldScene {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    scene.hasSprite = { _ in true }
    scene.dataSource = source
    scene.update(0)
    return scene
}

/// Everything the ground shows: each tile's backdrop look, its own sprite, and the node on screen.
@MainActor
private func picture(_ scene: IsoWorldScene) -> [String] {
    (0 ..< side * side).map { index in
        let coord = TileCoordinate(x: index % side, y: index / side)
        let spec = scene.terrainSpecs[coord]
        let node = spec.flatMap { scene.presentSprites[$0] }
        return [
            "\(coord.x),\(coord.y)",
            scene.groundSpriteName(at: coord) ?? "-",
            String(describing: spec?.kind),
            node?.userData?[IsoWorldScene.textureNameKey] as? String ?? "-",
            String(describing: node?.position),
            String(describing: node?.zPosition),
            String(describing: scene.transitionMap?.transition(at: coord))
        ].joined(separator: " ")
    }
}

struct TerrainRebuildCase: CustomTestStringConvertible, Sendable {
    let testDescription: String
    /// Grids applied one after another to a scene showing `island`.
    let steps: [[TerrainType]]
    /// How often the steps must rebuild the transitions.
    let rebuilds: Int

    static let all: [TerrainRebuildCase] = {
        let felled = painted(island, [(4, 4), (5, 4)], .grass)
        let planted = painted(island, [(3, 3), (7, 4), (3, 6)], .forest)
        let quarried = painted(island, [(6, 7)], .grass)
        let dug = painted(island, [(5, 5)], .water)
        return [
            TerrainRebuildCase(testDescription: "trees felled", steps: [felled], rebuilds: 0),
            TerrainRebuildCase(testDescription: "trees planted", steps: [planted], rebuilds: 0),
            TerrainRebuildCase(testDescription: "rock cleared", steps: [quarried], rebuilds: 0),
            TerrainRebuildCase(testDescription: "water in the wood", steps: [dug], rebuilds: 1),
            TerrainRebuildCase(testDescription: "beach becomes grass", steps: [painted(island, [(2, 5)], .grass)], rebuilds: 1),
            TerrainRebuildCase(
                testDescription: "trees, then water, then trees",
                steps: [felled, painted(felled, [(5, 5)], .water), painted(planted, [(5, 5)], .water)],
                rebuilds: 1
            ),
            TerrainRebuildCase(testDescription: "water and back", steps: [dug, island], rebuilds: 2)
        ]
    }()
}

@MainActor
@Test("A changed grid looks as after a full rebuild, and only blend changes rebuild the ground", arguments: TerrainRebuildCase.all)
func changedGridMatchesFullRebuild(change: TerrainRebuildCase) {
    let source = Source(snapshot(island))
    let kept = scene(source)
    let before = kept.spriteReconcileCounts.groundRebuilds
    for (step, grid) in change.steps.enumerated() {
        source.snapshot = snapshot(grid)
        kept.update(TimeInterval(step + 1))
        #expect(picture(kept) == picture(scene(Source(snapshot(grid)))), "step \(step)")
        #expect(kept.transitionMap?.matches(width: side, height: side, grid: grid) == true, "step \(step) keeps the grid current")
    }
    #expect(kept.spriteReconcileCounts.groundRebuilds - before == change.rebuilds)
}

@Test("A map of another size is never adopted")
func otherSizeIsNotAdopted() {
    var map = TerrainTransitionMap(width: 2, height: 2, grid: [.grass, .grass, .grass, .grass])
    let grown = map.adopt(width: 4, height: 1, grid: [.grass, .grass, .grass, .grass])
    let trees = map.adopt(width: 2, height: 2, grid: [.forest, .grass, .mountain, .grass])
    let flooded = map.adopt(width: 2, height: 2, grid: [.forest, .grass, .water, .grass])
    #expect(!grown && trees && !flooded)
    #expect(map.matches(width: 2, height: 2, grid: [.forest, .grass, .mountain, .grass]), "a refused grid is not stored")
}
