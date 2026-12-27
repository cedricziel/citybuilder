import CityCore
import Metal
import SpriteKit
import Testing
@testable import CityRender2D

// #866: a carrier that left the road on its way to a new tile crossed building footprints and drew over
// their roofs. The scene's own frames run its moves. Scenarios from openspec/changes/walk-the-road.

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// An L of road: east along row 2, then south down column 3.
private let corner = [tile(2, 2), tile(3, 2), tile(3, 3), tile(3, 4)]

private func snapshot(path: [TileCoordinate], index: Int, tick: UInt64) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1).snapshot()
    let carrier = Carrier(
        id: EntityID(raw: 7), path: path, pathIndex: index,
        mission: .deliver(good: .wood, amount: 1, fromProducer: EntityID(raw: 1), toWarehouse: EntityID(raw: 2))
    )
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 8, mapHeight: 8, terrainGrid: base.terrainGrid,
        occupiedTiles: [:], buildings: [:], carriers: [carrier], economy: base.economy, totalPopulation: 0,
        camera: Camera(centerX: 3, centerY: 3, zoom: 1)
    )
}

private func distance(from point: CGPoint, to start: CGPoint, _ end: CGPoint) -> CGFloat {
    let (dx, dy) = (end.x - start.x, end.y - start.y)
    let along = max(0, min(1, ((point.x - start.x) * dx + (point.y - start.y) * dy) / max(dx * dx + dy * dy, 1)))
    return hypot(point.x - start.x - along * dx, point.y - start.y - along * dy)
}

/// The next snapshot's path and place on it, and the frames drawn of it.
private struct Step {
    let path: [TileCoordinate]
    let index: Int
    let frames: Int
}

/// Where the carrier stands and how deep it is drawn, frame by frame: first at `index` of `path`, then, after each of `steps`, for
/// that many frames at 60 a second.
@MainActor
private func walk(
    from index: Int, of path: [TileCoordinate], steps: [Step]
) throws -> [(position: CGPoint, depth: CGFloat)] {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(snapshot(path: path, index: index, tick: 1))
    scene.dataSource = source
    let renderer = try SKRenderer(device: #require(MTLCreateSystemDefaultDevice()))
    renderer.scene = scene
    var time: TimeInterval = 1
    var seen: [(position: CGPoint, depth: CGFloat)] = []
    func run(_ frames: Int) throws {
        for _ in 0 ..< frames {
            time += 1.0 / 60
            renderer.update(atTime: time)
            let node = try #require(scene.carrierVisuals[EntityID(raw: 7)]).node
            seen.append((node.position, node.zPosition))
        }
    }
    renderer.update(atTime: time)
    // Long enough on the first tile that the next glide takes its full 0.25 s.
    try run(30)
    for (number, step) in steps.enumerated() {
        source.snapshot = snapshot(path: step.path, index: step.index, tick: UInt64(number + 2))
        try run(step.frames)
    }
    return seen
}

/// How far the worst of `seen` strays from the road through `tiles`.
private func strays(_ seen: [(position: CGPoint, depth: CGFloat)], from tiles: [TileCoordinate]) -> CGFloat {
    let road = tiles.map { IsoWorldScene.position(of: $0) }
    return seen.map(\.position).map { point in
        zip(road, road.dropFirst()).map { distance(from: point, to: $0, $1) }.min() ?? 0
    }.max() ?? 0
}

@MainActor
@Test("scenario: a figure that moved several tiles between frames walks the road")
func aFigureThatMovedSeveralTilesWalksTheRoad() throws {
    let seen = try walk(from: 0, of: corner, steps: [Step(path: corner, index: 3, frames: 30)])
    #expect(strays(seen, from: corner) < 0.5)
    #expect(seen.last?.position == IsoWorldScene.position(of: corner[3]))
}

@MainActor
@Test("scenario: a step that arrives early keeps the corner")
func aStepThatArrivesEarlyKeepsTheCorner() throws {
    let seen = try walk(from: 0, of: corner, steps: [Step(path: corner, index: 1, frames: 4), Step(path: corner, index: 2, frames: 30)])
    #expect(strays(seen, from: corner) < 0.5)
    #expect(seen.last?.position == IsoWorldScene.position(of: corner[2]))
}

@MainActor
@Test("scenario: a figure that turned round between frames walks back along the road")
func aFigureThatTurnedRoundWalksBack() throws {
    // Seen at (2, 2); by the next frame it has reached the far end and set off back, on a reversed path.
    let back = Array(corner.reversed())
    let seen = try walk(from: 0, of: corner, steps: [Step(path: back, index: 1, frames: 30)])
    #expect(strays(seen, from: corner) < 0.5)
    #expect(seen.last?.position == IsoWorldScene.position(of: corner[2]))
}

@MainActor
@Test("scenario: a figure's depth is that of where it is drawn")
func aFiguresDepthIsThatOfWhereItIsDrawn() throws {
    let seen = try walk(from: 0, of: corner, steps: [Step(path: corner, index: 3, frames: 30)])
    // In front of one frame's place and drawn at the next, it showed over what it had just walked behind.
    #expect(seen.allSatisfy { abs($0.depth - IsoWorldScene.figureZ(at: $0.position)) < 0.00001 })
}
