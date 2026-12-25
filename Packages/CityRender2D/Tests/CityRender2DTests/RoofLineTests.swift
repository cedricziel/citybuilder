import CityCore
import SpriteKit
import Synchronization
import Testing
@testable import CityRender2D

// rendering-2_5d / Buildings show a status icon, Seasonal events are drawn on the map: the roof an icon or
// a fire stands on is measured off the main thread.

private let tiles = [TileCoordinate(x: 3, y: 5), TileCoordinate(x: 7, y: 5)]

/// Two bakeries short of flour, or on fire.
private func town(tick: UInt64 = 180, zoom: Double = 1, state: BuildingState = .operational) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1).snapshot()
    let buildings = tiles.enumerated().map { index, tile in
        Building(id: EntityID(raw: UInt32(index + 1)), kind: .bakery, anchor: tile, state: state)
    }
    let occupied = buildings.flatMap { building in
        BuildingCatalog.spec(for: building.kind).footprint.tiles(anchor: building.anchor).map { ($0, building.id) }
    }
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 12, mapHeight: 12,
        terrainGrid: base.terrainGrid, occupiedTiles: Dictionary(uniqueKeysWithValues: occupied),
        buildings: Dictionary(uniqueKeysWithValues: buildings.map { ($0.id, $0) }), carriers: [],
        economy: base.economy, totalPopulation: 0, camera: Camera(centerX: 5, centerY: 5, zoom: zoom),
        buildingIssues: Dictionary(uniqueKeysWithValues: buildings.map { ($0.id, BuildingIssue.missingInputs([.flour])) })
    )
}

/// A roof at 6 of 10 rows, and how often it was read.
private final class Reads: Sendable {
    let count = Mutex(0)

    func read(_: SKTexture) -> CGImage {
        count.withLock { $0 += 1 }
        let context = CGContext(
            data: nil, width: 4, height: 10, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 6))
        return context.makeImage()!
    }
}

@MainActor
private func scene() -> (IsoWorldScene, Reads) {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(town())
    scene.dataSource = source
    let reads = Reads()
    scene.roofLines = RoofLines(read: reads.read)
    scene.userData = ["source": source]
    return (scene, reads)
}

@MainActor
private func icons(in scene: IsoWorldScene) -> [SKNode] {
    tiles.compactMap { scene.buildingNodes[$0]?.childNode(withName: StatusIcons.nodeName) }
}

@MainActor
private func measured(_ scene: IsoWorldScene) async {
    for task in scene.roofLines.measurements.values {
        await task.value
    }
}

@MainActor
@Test("an icon waits for its roof line and then appears in its final place, one read for both buildings")
func anIconAppearsOnceInItsFinalPlace() async throws {
    let (scene, reads) = scene()
    scene.update(0)
    scene.update(0.01)
    #expect(icons(in: scene).isEmpty)
    #expect(scene.roofLines.measurements.count == 1)

    await measured(scene)
    scene.update(0.02)
    let shown = icons(in: scene)
    #expect(shown.count == 2)
    let sprite = try #require(scene.buildingNodes[tiles[0]])
    let place = sprite.size.height * 0.6 + StatusIcons.lift
    for icon in shown {
        #expect(abs(icon.position.y - place) < 0.001)
    }
    scene.update(0.03)
    #expect(icons(in: scene).map(\.position) == shown.map(\.position))
    #expect(reads.count.withLock { $0 } == 1)
}

@MainActor
@Test("animation frames are not new looks, and a zoom keeps the icon on its roof line")
func theRestingTextureIsMeasuredOnce() async throws {
    let (scene, reads) = scene()
    scene.update(0)
    let sprite = try #require(scene.buildingNodes[tiles[0]])
    sprite.userData = sprite.userData ?? [:]
    sprite.userData?[BuildingMotion.restKey] = sprite.texture
    sprite.texture = SKTexture()
    scene.update(0.01)
    #expect(scene.roofLines.measurements.count == 1)

    await measured(scene)
    scene.update(0.02)
    try #require(scene.dataSource as? FixedSnapshotSource).snapshot = town(zoom: 0.5)
    scene.update(0.03)
    let icon = try #require(icons(in: scene).first)
    #expect(abs(icon.position.y - (sprite.size.height * 0.6 + StatusIcons.lift * StatusIcons.scale(zoom: 0.5))) < 0.001)
    #expect(reads.count.withLock { $0 } == 1)
}

@MainActor
@Test("a burning house is sooty from its first frame, and its flames and smoke follow its roof line, paused or not")
func aFireWaitsForItsRoofLine() async throws {
    let (scene, reads) = scene()
    try #require(scene.dataSource as? FixedSnapshotSource).snapshot = town(state: .burning)
    scene.update(0)
    let sprites = try tiles.map { try #require(scene.buildingNodes[$0]) }
    for sprite in sprites {
        #expect(abs(sprite.colorBlendFactor - FireEffect.soot) < 0.001)
        #expect(sprite.childNode(withName: FireEffect.nodeName) == nil)
        #expect(sprite.childNode(withName: FireEffect.glowName) == nil)
    }
    #expect(scene.ambientLayer.emitterCount == 0)

    await measured(scene)
    scene.update(0.01)
    for (index, sprite) in sprites.enumerated() {
        #expect(sprite.childNode(withName: FireEffect.nodeName) != nil)
        #expect(sprite.childNode(withName: FireEffect.glowName) != nil)
        let smoke = try #require(scene.ambientLayer.emitter(for: EntityID(raw: UInt32(index + 1))))
        #expect(abs(smoke.position.y - (sprite.position.y + sprite.size.height * 0.6)) < 0.001)
    }
    #expect(reads.count.withLock { $0 } == 1)
}
