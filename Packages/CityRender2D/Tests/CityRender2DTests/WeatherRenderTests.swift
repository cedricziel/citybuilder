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
        elapsed: elapsed, motion: reduceMotion ? 0 : 1, ghost: ghost
    )
}

private let road = Building(id: EntityID(raw: 1), kind: .road, anchor: TileCoordinate(x: 8, y: 8), state: .operational)

/// Land west of column `shore`, sea east of it, and roads.
private func coast(tick: UInt64, shore: Int = 12, roads: [Building] = [road]) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1).snapshot()
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 24, mapHeight: 24,
        terrainGrid: (0 ..< 576).map { $0 % 24 >= shore ? .water : .grass },
        occupiedTiles: Dictionary(uniqueKeysWithValues: roads.map { ($0.anchor, $0.id) }),
        buildings: Dictionary(uniqueKeysWithValues: roads.map { ($0.id, $0) }), carriers: [],
        economy: base.economy, totalPopulation: 0,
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
    // Installed by a presenting view; a test has none.
    scene.installNightOverlay()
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

@MainActor
@Test("scenario: a road built in the rain is wet and dries with the rest")
func scenarioNewRoadInRain() throws {
    let (scene, source) = forced(.rain, frames: 140)
    let second = Building(id: EntityID(raw: 2), kind: .road, anchor: TileCoordinate(x: 9, y: 8), state: .operational)
    let step = { (index: Int, roads: [Building]) in
        source.snapshot = coast(tick: UInt64(180 + index), roads: roads)
        scene.update(TimeInterval(index) * 0.1)
    }
    step(140, [road, second])
    let added = try #require(scene.buildingNodes[second.anchor])
    #expect(added.colorBlendFactor > 0.2)
    // Removed and built again: the new tile is wet too.
    step(141, [road])
    step(142, [road, second])
    let again = try #require(scene.buildingNodes[second.anchor])
    #expect(again.colorBlendFactor > 0.2)
    scene.forcedWeather = nil
    for index in 143 ..< 743 {
        step(index, [road, second])
    }
    #expect(again.colorBlendFactor == 0 && scene.buildingNodes[road.anchor]?.colorBlendFactor == 0)
}

@MainActor
@Test("scenario: steady rain does not repaint the roads")
func scenarioSteadyRainIsCheap() {
    let (scene, source) = forced(.rain, frames: 140)
    let painted = scene.weather.wetRedraws
    run(scene, source, from: 140, frames: 50)
    #expect(scene.weather.wetRedraws == painted)
}

@MainActor
@Test("scenario: rain inland tries each ring once a lifetime")
func scenarioRingsInland() {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = Source()
    scene.dataSource = source
    scene.forcedWeather = .rain
    for index in 0 ..< 180 {
        source.snapshot = coast(tick: UInt64(180 + index), shore: 24)
        scene.update(TimeInterval(index) * 0.1)
    }
    // 18 s of frames at most, 0.8 s a lifetime.
    #expect(scene.weather.ringTries <= scene.weather.rings.count * 24)
    let hidden = scene.weather.rings.map(\.node.isHidden)
    #expect(!hidden.contains(false))
}

@MainActor
@Test("scenario: fog lies along the coast and thins inland")
func scenarioFogAtTheCoast() {
    let snapshot = coast(tick: 180)
    let at = { (x: Int) in FogLayerNode.strength(at: TileCoordinate(x: x, y: 10), in: snapshot) }
    // Land ends at column 11.
    #expect(at(11) == 1 && at(12) == 1)
    #expect(at(10) < at(11) && at(10) > 0)
    #expect(at(9) == 0 && at(15) == 0)
    #expect(at(14) > 0 && at(14) < at(12))
    let (scene, _) = forced(.coastFog, frames: 100)
    let fog = scene.weather.fogLayer
    #expect(!fog.sprites.isEmpty && fog.parent === scene)
    #expect(fog.sprites.allSatisfy { $0.alpha > 0 })
    // Installed by a presenting view; a test has none.
    scene.installNightOverlay()
    #expect(fog.zPosition < scene.nightOverlay.zPosition)
    #expect(Set(fog.sprites.compactMap(\.texture).map(ObjectIdentifier.init)).count == 1, "one draw")
}

@MainActor
@Test("scenario: no coast, no fog")
func scenarioNoCoastNoFog() {
    let base = World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1).snapshot()
    #expect((0 ..< 12).allSatisfy { FogLayerNode.strength(at: TileCoordinate(x: $0, y: 6), in: base) == 0 })
}

@MainActor
@Test("scenario: fog thins while placing and is gone with reduce motion")
func scenarioFogThins() throws {
    let (scene, source) = forced(.coastFog, frames: 100)
    let bank = try #require(scene.weather.fogLayer.sprites.first)
    let thick = bank.alpha
    scene.ghostProvider = { IsoWorldScene.GhostState(kind: .house, tile: TileCoordinate(x: 2, y: 2), valid: true) }
    run(scene, source, from: 100, frames: 1)
    #expect(try abs(#require(scene.weather.fogLayer.sprites.first).alpha - thick * 0.3) < 0.01)
    scene.reduceMotion = true
    run(scene, source, from: 101, frames: 5)
    #expect(scene.weather.fogLayer.parent == nil)
}

@MainActor
@Test("scenario: fog stands still while the game is paused")
func scenarioFogPaused() {
    let (scene, _) = forced(.coastFog, frames: 100)
    // Past the pause threshold with the tick unchanged.
    scene.update(20)
    let held = scene.weather.fogLayer.sprites.map(\.position)
    scene.update(20.1)
    #expect(scene.weather.fogLayer.sprites.map(\.position) == held)
}

@MainActor
@Test("fog banks still in view are kept when the view moves")
func fogKeepsBanks() throws {
    let fog = FogLayerNode()
    let show = { (zoom: Double, side: CGFloat) in
        let tiles = try #require(VisibleTiles(
            camera: Camera(centerX: 12, centerY: 12, zoom: zoom), viewSize: CGSize(width: side, height: side),
            mapWidth: 24, mapHeight: 24
        ))
        fog.show(coast(tick: 180), tiles: tiles, level: 1, elapsed: 0)
        return Set(fog.sprites.map(ObjectIdentifier.init))
    }
    let wide = try show(1, 3000)
    let close = try show(4, 200)
    #expect(!close.isEmpty && close.count < wide.count && close.isSubset(of: wide))
    #expect(fog.children.count == close.count)
    let again = try show(1, 3000)
    #expect(again.count == wide.count && close.isSubset(of: again))
}

/// How much of `kind`'s motion is drawn: the fall or the fog.
@MainActor
private func drawn(_ kind: WeatherKind, in scene: IsoWorldScene) -> CGFloat {
    guard kind == .coastFog else { return scene.weather.layer.fallAlpha }
    let fog = scene.weather.fogLayer
    return fog.parent == nil ? 0 : fog.alpha
}

@MainActor
@Test("scenario: reduce motion fades the weather out and back", arguments: [WeatherKind.snow, .rain, .coastFog])
func scenarioReduceMotionFades(kind: WeatherKind) {
    let (scene, source) = forced(kind, frames: 140)
    let light = scene.weather.layer.lightAlpha
    scene.reduceMotion = true
    run(scene, source, from: 140, frames: 1)
    #expect(drawn(kind, in: scene) > 0 && drawn(kind, in: scene) < 1)
    #expect(scene.weather.ringLayer.alpha < 1 || kind != .rain)
    run(scene, source, from: 141, frames: 5)
    #expect(drawn(kind, in: scene) == 0)
    #expect(scene.weather.ringLayer.parent == nil)
    #expect(scene.weather.layer.lightAlpha == light)
    scene.reduceMotion = false
    run(scene, source, from: 146, frames: 1)
    #expect(drawn(kind, in: scene) > 0 && drawn(kind, in: scene) < 1)
    run(scene, source, from: 147, frames: 5)
    #expect(drawn(kind, in: scene) == 1)
}

@MainActor
@Test("scenario: the fade finishes while the game is paused", arguments: [WeatherKind.snow, .coastFog])
func scenarioFadeWhilePaused(kind: WeatherKind) {
    let (scene, _) = forced(kind, frames: 140)
    // Past the pause threshold with the tick unchanged.
    scene.update(30)
    scene.reduceMotion = true
    scene.update(30.1)
    #expect(drawn(kind, in: scene) > 0 && drawn(kind, in: scene) < 1)
    for frame in 2 ... 6 {
        scene.update(30 + Double(frame) * 0.1)
    }
    #expect(drawn(kind, in: scene) == 0)
}
