import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// Scenarios from openspec/specs/rendering-2_5d: weather.

private let phone = CGSize(width: 375, height: 667)

private func frame(
    _ kind: WeatherKind, fall: Double = 1, zoom: Double = 1, elapsed: CGFloat = 0.05,
    reduceMotion: Bool = false, ghost: Bool = false, size: CGSize = phone
) -> WeatherLayerNode.Frame {
    WeatherLayerNode.Frame(
        kind: kind, levels: WeatherLevels(light: 1, fall: fall, wet: 0), viewSize: size, zoom: zoom,
        elapsed: elapsed, reduceMotion: reduceMotion, ghost: ghost
    )
}

private let road = Building(id: EntityID(raw: 1), kind: .road, anchor: TileCoordinate(x: 8, y: 8), state: .operational)

/// Land west of column 12, sea east of it, one road.
private func coast(tick: UInt64) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1).snapshot()
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 24, mapHeight: 24,
        terrainGrid: (0 ..< 576).map { $0 % 24 >= 12 ? .water : .grass }, occupiedTiles: [road.anchor: road.id],
        buildings: [road.id: road], carriers: [], economy: base.economy, totalPopulation: 0,
        camera: Camera(centerX: 10, centerY: 10, zoom: 1)
    )
}

@MainActor
private final class Source: IsoWorldDataSource {
    var snapshot = coast(tick: 180)
    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }
}

/// A scene with `kind` forced, run for `frames` of a tenth of a second.
@MainActor
private func forced(_ kind: WeatherKind, frames: Int) -> (IsoWorldScene, Source) {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = Source()
    scene.dataSource = source
    scene.forcedWeather = kind
    run(scene, source, from: 0, frames: frames)
    return (scene, source)
}

@MainActor
private func run(_ scene: IsoWorldScene, _ source: Source, from first: Int, frames: Int) {
    for index in first ..< first + frames {
        source.snapshot = coast(tick: UInt64(180 + index))
        scene.update(TimeInterval(index) * 0.1)
    }
}

@MainActor
@Test("scenario: rain and snow fall in three depths", arguments: [(WeatherKind.snow, 450), (.rain, 350)])
func scenarioThreeDepths(kind: WeatherKind, count: Int) {
    let layer = WeatherLayerNode()
    layer.show(frame(kind))
    #expect(layer.shown.count == count)
    #expect(Set(layer.shown.map(\.alpha)).count == 3)
    #expect(Set(layer.shown.compactMap(\.texture).map(ObjectIdentifier.init)).count == 1, "one draw")
}

@MainActor
@Test("scenario: a larger view has more, up to twice as many")
func scenarioDensity() {
    let layer = WeatherLayerNode()
    layer.show(frame(.snow, size: CGSize(width: 2000, height: 1200)))
    #expect(layer.shown.count == 900)
}

@MainActor
@Test("scenario: reduce motion shows the light only")
func scenarioReduceMotionLight() {
    let layer = WeatherLayerNode()
    layer.show(frame(.rain, reduceMotion: true))
    #expect(layer.shown.isEmpty)
    #expect(layer.lightAlpha > 0)
}

@MainActor
@Test("scenario: placing a building thins the fall")
func scenarioGhostThins() {
    let layer = WeatherLayerNode()
    layer.show(frame(.snow, ghost: true))
    #expect((100 ... 170).contains(layer.shown.count))
}

@MainActor
@Test("scenario: flakes are smaller far out")
func scenarioFarOut() throws {
    let layer = WeatherLayerNode()
    layer.show(frame(.snow))
    let near = try #require(layer.shown.first?.xScale)
    layer.show(frame(.snow, zoom: 0.25))
    let far = try #require(layer.shown.first?.xScale)
    #expect(near == 1 && far < 1)
}

@MainActor
@Test("scenario: a paused frame moves nothing")
func scenarioPausedStill() {
    let layer = WeatherLayerNode()
    layer.show(frame(.rain))
    let held = layer.shown.map(\.position)
    layer.show(frame(.rain, elapsed: 0))
    #expect(layer.shown.map(\.position) == held)
}

@MainActor
@Test("scenario: weather lies under the night shade and the badges")
func scenarioUnderBadges() {
    let (scene, _) = forced(.rain, frames: 100)
    #expect(scene.weather.layer.zPosition < scene.nightOverlay.zPosition)
    #expect(scene.weather.layer.parent === scene.camera)
    #expect(scene.weather.ringLayer.zPosition < IsoWorldScene.depthZ(0))
}

@MainActor
@Test("scenario: rain rings the water and wets the roads")
func scenarioRingsAndWetRoads() throws {
    let (scene, source) = forced(.rain, frames: 100)
    let rings = scene.weather.rings.filter { !$0.node.isHidden && $0.node.alpha > 0 }
    #expect(!rings.isEmpty)
    #expect(rings.allSatisfy { IsoMath.nearestTile(toScreenPoint: $0.node.position).x >= 11 })
    let node = try #require(scene.buildingNodes[road.anchor])
    #expect(node.colorBlendFactor > 0.2)
    scene.forcedWeather = nil
    run(scene, source, from: 100, frames: 600)
    #expect(node.colorBlendFactor == 0, "the road dries")
    #expect(scene.weather.layer.parent == nil && scene.weather.ringLayer.parent == nil)
}
