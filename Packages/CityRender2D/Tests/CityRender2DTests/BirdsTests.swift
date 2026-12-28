import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// Scenarios from openspec/changes/add-birds and `rendering-2_5d` / Birds cross the sky.

private func land(tick: UInt64, coast: Bool = false, zoom: Double = 1) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1).snapshot()
    let grid = (0 ..< 144).map { coast && $0 % 12 >= 7 ? TerrainType.water : TerrainType.grass }
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 12, mapHeight: 12,
        terrainGrid: grid, occupiedTiles: [:], buildings: [:], carriers: [], economy: base.economy,
        totalPopulation: 0, camera: Camera(centerX: 6, centerY: 6, zoom: zoom)
    )
}

private let view = CGSize(width: 1024, height: 768)

@MainActor
@Test("scenario: a flock crosses by day")
func scenarioAFlockCrossesByDay() throws {
    let layer = BirdLayerNode()
    layer.reconcile(snapshot: land(tick: 180), viewSize: view, motion: .running, now: 0)
    #expect(layer.flock == nil)
    let due = try #require(layer.nextFlockAt)
    layer.reconcile(snapshot: land(tick: 181), viewSize: view, motion: .running, now: due + 0.1)
    let flock = try #require(layer.flock)
    #expect(BirdPlanner.flockSizes.contains(flock.birds.count))
    let start = flock.position
    layer.reconcile(snapshot: land(tick: 182), viewSize: view, motion: .running, now: due + 0.3)
    #expect(flock.position != start)
    #expect(try #require(layer.nextFlockAt) - (due + 0.1) >= BirdPlanner.flockGap.lowerBound)
}

@MainActor
@Test("scenario: no birds at night or with reduce motion")
func scenarioNoBirdsAtNightOrWithReduceMotion() throws {
    let layer = BirdLayerNode()
    layer.reconcile(snapshot: land(tick: 180, coast: true), viewSize: view, motion: .running, now: 0)
    let due = try #require(layer.nextFlockAt)
    layer.reconcile(snapshot: land(tick: 181, coast: true), viewSize: view, motion: .running, now: due + 1)
    #expect(!layer.children.isEmpty)
    layer.reconcile(snapshot: land(tick: 780, coast: true), viewSize: view, motion: .running, now: due + 2)
    #expect(layer.children.isEmpty)
    layer.reconcile(snapshot: land(tick: 180, coast: true), viewSize: view, motion: .stopped, now: due + 3)
    #expect(layer.children.isEmpty && layer.nextFlockAt == nil)
}

@MainActor
@Test("scenario: gulls wheel over the coast")
func scenarioGullsWheelOverTheCoast() throws {
    let layer = BirdLayerNode()
    layer.reconcile(snapshot: land(tick: 180, coast: true), viewSize: view, motion: .running, now: 0)
    let gulls = try #require(layer.gulls)
    #expect(gulls.birds.count == BirdPlanner.gullCount)
    let tile = IsoMath.nearestTile(toScreenPoint: gulls.position)
    #expect(land(tick: 0, coast: true).terrain(at: tile) == .water)
    layer.reconcile(snapshot: land(tick: 240), viewSize: view, motion: .running, now: 0.1)
    #expect(layer.gulls == nil, "no coast, no gulls")
    layer.reconcile(snapshot: land(tick: 241, coast: true, zoom: 0.4), viewSize: view, motion: .running, now: 0.2)
    #expect(layer.gulls == nil, "too far out for gulls")
}

@Test("the coast pick is a water tile beside land, nearest the camera")
func coastPick() {
    let snapshot = land(tick: 0, coast: true)
    let tile = BirdPlanner.coastTile(in: snapshot, xRange: 0 ... 11, yRange: 0 ... 11)
    #expect(tile == TileCoordinate(x: 7, y: 6))
    #expect(BirdPlanner.coastTile(in: land(tick: 0), xRange: 0 ... 11, yRange: 0 ... 11) == nil)
}

@Test("a flock flies in a V behind its leader")
func flockShape() {
    let offsets = BirdPlanner.flockOffsets(count: 7)
    #expect(offsets.first == .zero)
    #expect(offsets.dropFirst().allSatisfy { $0.x < 0 })
    #expect(Set(offsets.map { "\($0.x),\($0.y)" }).count == 7)
}

@MainActor
@Test("scenario: Pausing holds the birds")
func pausingHoldsTheBirds() throws {
    let layer = BirdLayerNode()
    layer.reconcile(snapshot: land(tick: 180), viewSize: view, motion: .running, now: 0)
    let due = try #require(layer.nextFlockAt)
    layer.reconcile(snapshot: land(tick: 181), viewSize: view, motion: .running, now: due + 0.1)
    let flock = try #require(layer.flock)
    let next = try #require(layer.nextFlockAt)
    // Held from the last running frame for 30.9 s: the birds hang still, and the wait for the next
    // flock pauses with them.
    layer.reconcile(snapshot: land(tick: 181), viewSize: view, motion: .held, now: due + 1)
    let held = flock.position
    let poses = flock.birds.map(\.textureName)
    layer.reconcile(snapshot: land(tick: 181), viewSize: view, motion: .held, now: due + 31)
    #expect(layer.flock === flock)
    #expect(flock.position == held)
    #expect(flock.birds.map(\.textureName) == poses)
    #expect(try abs(#require(layer.nextFlockAt) - (next + 30.9)) < 0.001)
    layer.reconcile(snapshot: land(tick: 182), viewSize: view, motion: .running, now: due + 31.1)
    #expect(flock.position != held)
}

@Test("a bird heads where it flies, in eight directions", arguments: [
    (CGVector(dx: 1, dy: 0), "e"), (CGVector(dx: 1, dy: 1), "ne"), (CGVector(dx: 0, dy: 1), "n"), (CGVector(dx: -1, dy: 1), "nw"),
    (CGVector(dx: -1, dy: 0), "w"), (CGVector(dx: -1, dy: -1), "sw"), (CGVector(dx: 0, dy: -1), "s"), (CGVector(dx: 1, dy: -1), "se"),
    (CGVector(dx: 1, dy: 0.3), "e"), (CGVector(dx: 1, dy: 0.5), "ne")
])
func headings(velocity: CGVector, heading: String) {
    #expect(BirdHeading(velocity: velocity).rawValue == heading)
}

@Test("a bird beats in short runs and glides between them", arguments: BirdKind.allCases)
func beatsAndGlides(kind: BirdKind) {
    let frames = stride(from: 0, to: kind.cycle, by: 0.01).map { kind.frame(at: $0) }
    let glide = stride(from: kind.cycle - kind.glide + 0.005, to: kind.cycle, by: 0.01).map { kind.frame(at: $0) }
    #expect(Set(frames) == [0, 1, 2, 3])
    #expect(Set(glide) == [BirdKind.glideFrame])
    #expect(kind.glide >= 0.5)
    #expect(kind.frame(at: kind.cycle * 3 + 0.001) == kind.frame(at: 0.001))
}

@MainActor
@Test("no two birds of a group beat in step")
func birdsAreOutOfStep() {
    for kind in BirdKind.allCases {
        let phases = (0 ..< 9).map { BirdPlanner.phase(of: $0, kind: kind) }
        for (index, phase) in phases.enumerated() {
            for other in phases.dropFirst(index + 1) {
                #expect(abs(phase - other) > 0.05)
            }
        }
    }
}

@MainActor
@Test("a flock's birds show the heading of its flight, rooks over land and gulls at the coast")
func birdsShowTheirHeading() throws {
    let layer = BirdLayerNode()
    layer.reconcile(snapshot: land(tick: 180, coast: true), viewSize: view, motion: .running, now: 0)
    let due = try #require(layer.nextFlockAt)
    layer.reconcile(snapshot: land(tick: 181, coast: true), viewSize: view, motion: .running, now: due + 0.1)
    let flock = try #require(layer.flock)
    let before = flock.position
    layer.reconcile(snapshot: land(tick: 182, coast: true), viewSize: view, motion: .running, now: due + 0.2)
    let flown = CGVector(dx: flock.position.x - before.x, dy: flock.position.y - before.y)
    let heading = BirdHeading(velocity: flown).rawValue
    #expect(flock.birds.allSatisfy { $0.textureName.hasPrefix("bird-rook-\(heading)-") })
    // A gull turns with its circle.
    let gull = try #require(layer.gulls?.birds.first)
    var seen: Set<String> = []
    for step in 0 ..< 120 {
        layer.reconcile(snapshot: land(tick: 182, coast: true), viewSize: view, motion: .running, now: due + 0.3 + Double(step) * 0.1)
        #expect(gull.textureName.hasPrefix("bird-gull-"))
        seen.insert(String(gull.textureName.split(separator: "-")[2]))
    }
    #expect(seen.count == 8)
}

@MainActor
@Test("far out there are no birds to turn into noise")
func noBirdsFarOut() throws {
    let layer = BirdLayerNode()
    layer.reconcile(snapshot: land(tick: 180), viewSize: view, motion: .running, now: 0)
    let due = try #require(layer.nextFlockAt)
    layer.reconcile(snapshot: land(tick: 181), viewSize: view, motion: .running, now: due + 0.1)
    #expect(!layer.isHidden)
    layer.reconcile(snapshot: land(tick: 181, zoom: 0.4), viewSize: view, motion: .running, now: due + 0.2)
    #expect(layer.isHidden)
    layer.reconcile(snapshot: land(tick: 181, zoom: 0.6), viewSize: view, motion: .running, now: due + 0.3)
    #expect(!layer.isHidden && layer.flock != nil)
}

@MainActor
@Test("every bird is drawn from the one bird atlas, its shadow too")
func birdsShareOneAtlas() {
    let names = BirdKind.allCases.flatMap { kind in
        BirdHeading.allCases.flatMap { heading in (0 ..< 4).map { kind.textureName(heading: heading, frame: $0) } }
    } + [BirdArt.shadowName]
    #expect(names.count == 65)
    #expect(Set(names.map { SpriteAtlasRouting.atlasName(for: $0) }) == ["Birds"])
    #expect(names.allSatisfy { TextureFiltering.mode(for: $0) == .linear })
}
