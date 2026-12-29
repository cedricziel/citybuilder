import CoreGraphics
import Foundation
import ImageIO
import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// #865: night lights are drawn over the night shade, and so over every building too. With the real atlas
// art: what stands in front of a light covers it. Scenarios from openspec/changes/clip-night-lights.

/// The 1x atlas sprites whose names start with a prefix, as the textures the scene looks up.
private func art(_ prefixes: [String]) throws -> [String: SKTexture] {
    let wanted = try atlasFiles().filter { file in !file.hasSuffix("@2x.png") && prefixes.contains(where: file.hasPrefix) }
    return try Dictionary(uniqueKeysWithValues: wanted.map { file in
        try (String(file.dropLast(4)), SKTexture(cgImage: atlasImage(file)))
    })
}

private let back = TileCoordinate(x: 5, y: 5)
private let midnight = TimeOfDay.ticksPerDay * 13 / 20
private let noon = TimeOfDay.ticksPerDay * 3 / 20

/// Grass at midnight: a building at `back`, a house inhabited or not, the dark buildings `others` and forest on `trees`.
private func town(
    back kind: BuildingKind = .house, state: BuildingState = .operational, lit: Bool = true,
    others: [(BuildingKind, TileCoordinate)], trees: [TileCoordinate] = [],
    alsoLit: [TileCoordinate] = [], side: Int = 12, camera: TileCoordinate = back, tick: UInt64 = midnight, demolished: Bool = false,
    age: Age = .medieval, planted: [TileCoordinate] = []
) -> WorldSnapshot {
    var world = World.fixtureWithTerrain(width: side, height: side, fill: .grass, seed: 1)
    for coord in trees {
        world.terrainGrid[coord.y * side + coord.x] = .forest
    }
    world.seedTestFunds()
    world.enqueue(.decorate(.tree, at: planted))
    _ = world.tick()
    let base = world.snapshot()
    var buildings: [EntityID: Building] = [:]
    var tiles: [TileCoordinate: EntityID] = [:]
    var pops: [EntityID: HousePopulation] = [:]
    for (index, (kind, anchor)) in ((demolished ? [] : [(kind, back)]) + others).enumerated() {
        let id = EntityID(raw: UInt32(index + 1))
        buildings[id] = Building(id: id, kind: kind, anchor: anchor, state: anchor == back ? state : .operational)
        for tile in BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor) {
            precondition(tiles[tile] == nil, "the town's buildings overlap")
            tiles[tile] = id
        }
        if kind == .house {
            var pop = HousePopulation()
            pop.population = (anchor == back || alsoLit.contains(anchor)) && lit ? 4 : 0
            pops[id] = pop
        }
    }
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: side, mapHeight: side,
        terrainGrid: base.terrainGrid, occupiedTiles: tiles, buildings: buildings, carriers: [],
        economy: base.economy, totalPopulation: 0, camera: Camera(centerX: Double(camera.x), centerY: Double(camera.y), zoom: 1),
        housePopulations: pops, age: age, decorations: world.decorations
    )
}

/// The drawn pixels around the house at `back`.
@MainActor
private func pixels(_ snapshot: WorldSnapshot) throws -> [UInt8] {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(snapshot)
    scene.dataSource = source
    scene.nightLights.budget = .seconds(60)
    scene.nightLights.scale = 1
    scene.nightLights.decode = { $0() }
    // Presented, so it has its camera and the night shade over the map.
    let view = SKView(frame: CGRect(origin: .zero, size: scene.size))
    view.presentScene(scene)
    scene.update(0)
    let house = try #require(scene.buildingNodes[back])
    let crop = CGRect(x: house.position.x - 80, y: house.position.y - 40, width: 160, height: 160)
    // Drawn from a plain node: a scene renders only its own frame.
    let stage = SKNode()
    scene.children.forEach { $0.move(toParent: stage) }
    return try pixels(#require(view.texture(from: stage, crop: crop)?.cgImage()))
}

/// The pixels the lit window of the house at `back` changes. A view draws at its screen's scale, 1x on a
/// hosted runner and 2x on a Retina Mac, so compare these with each other, not with a pixel number.
@MainActor
private func lightShowing(
    _ others: [(BuildingKind, TileCoordinate)] = [], trees: [TileCoordinate] = [], planted: [TileCoordinate] = []
) throws -> Set<Int> {
    let lit = try pixels(town(lit: true, others: others, trees: trees, planted: planted))
    let dark = try pixels(town(lit: false, others: others, trees: trees, planted: planted))
    try #require(lit.count == dark.count)
    return Set(stride(from: 0, to: lit.count, by: 4).filter { lit[$0] > dark[$0] &+ 20 })
}

private let behind = TileCoordinate(x: 3, y: 3)
private let twoTilesInFront = TileCoordinate(x: 7, y: 7)

@MainActor
@Test("scenario: what stands in front covers the lit window behind it, as far as it reaches")
func whatStandsInFrontCoversTheWindowBehindIt() throws {
    try SpriteAtlas.stub(art(["building-house", "building-granary", "building-town-center", "terrain-forest-"]))
    defer { SpriteAtlas.stub([:]) }
    let alone = try lightShowing()
    try #require(alone.count > 20, "the window alone lights \(alone.count) pixels")
    #expect(try lightShowing([(.townCenter, TileCoordinate(x: 6, y: 7))]).isEmpty, "its roof stands over the window")
    let partly = try lightShowing([(.granary, twoTilesInFront)])
    #expect(partly.count > alone.count / 10 && partly.count < alone.count * 9 / 10, "\(partly.count) of \(alone.count)")
    let moved = partly.subtracting(alone).count
    #expect(moved <= partly.count / 20, "what is left stands where it stood: \(moved) of \(partly.count) moved")
    #expect(try lightShowing(trees: [twoTilesInFront]).isEmpty, "a tree covers it too")
    #expect(try lightShowing([(.house, behind)]) == alone, "a house behind changes nothing")
}

/// openspec/changes/add-decorations: a piece stands in front of a light as a tree of the forest does.
@MainActor
@Test("scenario: a planted tree covers the lit window behind it")
func aPlantedTreeCoversTheWindowBehindIt() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../../Resources/Decor.atlas").standardizedFileURL
    var textures = try art(["building-house"])
    for name in ["decor-tree", "decor-tree-v1", "decor-tree-v2"] {
        let file = folder.appendingPathComponent("\(name).png") as CFURL
        let source = try #require(CGImageSourceCreateWithURL(file, nil))
        textures[name] = try SKTexture(cgImage: #require(CGImageSourceCreateImageAtIndex(source, 0, nil)))
    }
    SpriteAtlas.stub(textures)
    defer { SpriteAtlas.stub([:]) }
    let alone = try lightShowing()
    try #require(alone.count > 20, "the window alone lights \(alone.count) pixels")
    let planted = [TileCoordinate(x: 7, y: 6), TileCoordinate(x: 6, y: 7), twoTilesInFront]
    let covered = try lightShowing(planted: planted)
    #expect(covered.count < alone.count, "\(covered.count) of \(alone.count)")
}

/// The night lights of the building at `back`, once a scene has shown each snapshot in turn.
@MainActor
private func lights(after snapshots: [WorldSnapshot]) throws -> [NightLightSprite] {
    let (scene, source) = scene(snapshots[0])
    for snapshot in snapshots.dropFirst() {
        source.snapshot = snapshot
        scene.update(0)
    }
    return try scene.lightSprites(on: #require(scene.buildingNodes[back]))
}

@MainActor
@Test("scenario: a window shows whole again once what stood in front of it is gone")
func aWindowShowsAgainOnceTheFrontBuildingIsGone() throws {
    try SpriteAtlas.stub(art(["building-house", "building-town-center"]))
    defer { SpriteAtlas.stub([:]) }
    let covered = town(lit: true, others: [(.townCenter, TileCoordinate(x: 6, y: 7))], trees: [])
    let hidden = try lights(after: [covered])
    #expect(hidden.map { $0.isHidden || $0.isBaked } == [true])
    let shown = try lights(after: [covered, town(lit: true, others: [], trees: [])])
    #expect(shown.map { $0.isHidden || $0.isBaked } == [false])
}

@MainActor
@Test("scenario: a hearth's glow is covered like a window")
func aHearthGlowIsClipped() throws {
    try SpriteAtlas.stub(art(["building-bakery", "building-town-center"]))
    defer { SpriteAtlas.stub([:]) }
    let open = try lights(after: [town(back: .bakery, others: [])])
    let covered = try lights(after: [town(back: .bakery, others: [(.townCenter, TileCoordinate(x: 6, y: 7))])])
    #expect(!open.isEmpty && open.allSatisfy { !$0.isHidden && !$0.isBaked })
    #expect(covered.count == open.count && covered.allSatisfy { $0.isHidden || $0.isBaked })
}

@MainActor
@Test("a burning house's glow is clipped too")
func aBurningHousesGlowIsClipped() throws {
    try SpriteAtlas.stub(art(["building-house", "building-town-center"]))
    defer { SpriteAtlas.stub([:]) }
    let front = [(BuildingKind.townCenter, TileCoordinate(x: 6, y: 7))]
    let burning = try lights(after: [town(state: .burning, others: front)])
    #expect(burning.count == 1 && burning.allSatisfy { $0.isHidden || $0.isBaked })
}

/// A scene that has drawn `snapshot` at night, and the source to move it on.
@MainActor
private func scene(
    _ snapshot: WorldSnapshot, scale: Int = 1, decode: @escaping LightDecoder = { $0() }
) -> (IsoWorldScene, FixedSnapshotSource) {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(snapshot)
    scene.dataSource = source
    // Every bake in the frame that finds it: the budget has its own test.
    scene.nightLights.budget = .seconds(60)
    // Not the screen's, so every machine bakes the same: the stubbed art is 1x.
    scene.nightLights.scale = scale
    scene.nightLights.decode = decode
    scene.update(0)
    return (scene, source)
}

@MainActor
@Test("scenario: tiles that come and go far from every light clip nothing")
func farTilesClipNothing() throws {
    try SpriteAtlas.stub(art(["building-house", "terrain-forest-"]))
    defer { SpriteAtlas.stub([:]) }
    // Forest well away from the house, more of it than the screen holds.
    let trees = (16 ..< 64).flatMap { x in (0 ..< 64).map { TileCoordinate(x: x, y: $0) } }
    let view = { (x: Int) in town(others: [], trees: trees, side: 64, camera: TileCoordinate(x: x, y: 8)) }
    let (scene, source) = scene(view(8))
    let before = scene.spriteReconcileCounts
    #expect(before.lightsChecked == 1, "the new light")
    for (frame, x) in (9 ... 12).enumerated() {
        source.snapshot = view(x)
        scene.update(Double(frame + 1) / 60)
    }
    #expect(scene.spriteReconcileCounts.tilesAdded > before.tilesAdded && scene.spriteReconcileCounts.tilesRemoved > 0)
    #expect(scene.spriteReconcileCounts.lightsChecked == before.lightsChecked)
}

@MainActor
@Test("scenario: a tree arriving in front of one light clips that one")
func aTreeClipsTheLightBehindIt() throws {
    try SpriteAtlas.stub(art(["building-house", "terrain-forest-"]))
    defer { SpriteAtlas.stub([:]) }
    let other = TileCoordinate(x: 4, y: 11)
    let grown = { (trees: [TileCoordinate]) in
        town(others: [(.house, other)], trees: trees, alsoLit: [other])
    }
    let (scene, source) = scene(grown([]))
    #expect(scene.spriteReconcileCounts.lightsChecked == 2)
    source.snapshot = grown([twoTilesInFront])
    scene.update(1.0 / 60)
    #expect(scene.spriteReconcileCounts.lightsChecked == 3)
    let hidden = try [back, other].map { coord in
        try scene.lightSprites(on: #require(scene.buildingNodes[coord])).map { $0.isHidden || $0.isBaked }
    }
    #expect(hidden == [[true], [false]])
}

/// The first light of the building at `coord`.
@MainActor
private func window(of scene: IsoWorldScene, at coord: TileCoordinate) throws -> NightLightSprite {
    let building = try #require(scene.buildingNodes[coord])
    return try #require(scene.lightSprites(on: building).first)
}

private let front = [(BuildingKind.townCenter, TileCoordinate(x: 6, y: 7))]

@MainActor
@Test("scenario: a hearth keeps flickering behind what covers part of it", arguments: [1, 2])
func aBakedHearthStillFlickers(scale: Int) throws {
    try SpriteAtlas.stub(art(["building-bakery", "building-house"]))
    defer { SpriteAtlas.stub([:]) }
    let (scene, _) = scene(town(back: .bakery, others: [(.house, TileCoordinate(x: 7, y: 6))]), scale: scale)
    // SpriteKit drops a node's actions once its scene is gone.
    try withExtendedLifetime(scene) {
        let covered = try scene.lightSprites(on: #require(scene.buildingNodes[back]))
        let glow = try #require(covered.first { $0.action(forKey: FireGlow.flickerKey) != nil })
        #expect(glow.isBaked, "the house reaches part of the hearth")
        #expect(glow.blendMode == .add && glow.artTexture === FireGlow.texture)
    }
}

@MainActor
@Test("scenario: by day every light shows its own art and no baked texture is kept")
func dayDropsEveryBakedTexture() throws {
    try SpriteAtlas.stub(art(["building-house", "building-granary"]))
    defer { SpriteAtlas.stub([:]) }
    let others = [(BuildingKind.granary, twoTilesInFront)]
    let (scene, source) = scene(town(others: others))
    let lit = try window(of: scene, at: back)
    weak var baked = lit.bakedTexture
    #expect(lit.isBaked && baked != nil)
    autoreleasepool {
        source.snapshot = town(others: others, tick: noon)
        scene.update(1.0 / 60)
    }
    #expect(!lit.isBaked && !lit.isHidden && baked == nil)
    #expect(scene.nightLights.pending.isEmpty)
    scene.nightLights.decode = { _ in Issue.record("the town's art and masks are kept") }
    source.snapshot = town(others: others)
    scene.update(2.0 / 60)
    #expect(lit.isBaked, "dusk bakes it again")
}

@MainActor
@Test("scenario: a baked texture goes with its building")
func demolishingDropsTheBakedTexture() throws {
    try SpriteAtlas.stub(art(["building-house", "building-granary"]))
    defer { SpriteAtlas.stub([:]) }
    let (scene, source) = scene(town(others: [(.granary, twoTilesInFront)]))
    weak var kept: NightLightSprite?
    weak var baked: SKTexture?
    try autoreleasepool {
        let sprite = try window(of: scene, at: back)
        kept = sprite
        baked = sprite.bakedTexture
    }
    #expect(baked != nil)
    autoreleasepool {
        source.snapshot = town(others: [], demolished: true)
        scene.update(1.0 / 60)
    }
    #expect(kept == nil && baked == nil)
}

@MainActor
@Test("scenario: a light waiting for its bake stays hidden")
func aLightNotBakedYetStaysHidden() throws {
    try SpriteAtlas.stub(art(["building-house", "building-granary"]))
    defer { SpriteAtlas.stub([:]) }
    let other = TileCoordinate(x: 1, y: 8)
    let snapshot = town(
        others: [(.granary, twoTilesInFront), (.house, other), (.granary, TileCoordinate(x: 3, y: 10))], alsoLit: [other]
    )
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(snapshot)
    scene.dataSource = source
    // No time at all: one light a frame.
    scene.nightLights.budget = .zero
    scene.nightLights.decode = { $0() }
    scene.update(0)
    let windows = try [back, other].map { try window(of: scene, at: $0) }
    #expect(windows.filter(\.isBaked).count == 1 && windows.filter(\.isHidden).count == 1)
    #expect(windows.allSatisfy { $0.isBaked != $0.isHidden })
    scene.update(1.0 / 60)
    #expect(windows.allSatisfy { $0.isBaked && !$0.isHidden })
}

@MainActor
@Test("scenario: a light waiting to be checked stays hidden")
func aLightNotCheckedYetStaysHidden() throws {
    try SpriteAtlas.stub(art(["building-house"]))
    defer { SpriteAtlas.stub([:]) }
    let other = TileCoordinate(x: 1, y: 8)
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(town(others: [(.house, other)], alsoLit: [other]))
    scene.dataSource = source
    scene.nightLights.checksPerFrame = 1
    scene.update(0)
    let windows = try [back, other].map { try window(of: scene, at: $0) }
    #expect(windows.filter(\.isHidden).count == 1)
    scene.update(1.0 / 60)
    #expect(windows.allSatisfy { !$0.isHidden })
    #expect(scene.spriteReconcileCounts.lightsChecked == 2)
}

@MainActor
@Test("a bitmap makes the texture its art is drawn as")
func aBitmapDrawsLikeItsArt() throws {
    let file = "building-house-lights-0@2x.png"
    let art = try atlasImage(file)
    let bitmap = try #require(LightBitmap(art, width: art.width, height: art.height))
    let view = SKView(frame: CGRect(x: 0, y: 0, width: 256, height: 256))
    let drawn = { (image: CGImage) throws -> [UInt8] in
        let sprite = SKSpriteNode(texture: SKTexture(cgImage: image), size: CGSize(width: art.width / 2, height: art.height / 2))
        let stage = SKNode()
        stage.addChild(sprite)
        return try pixels(#require(view.texture(from: stage, crop: sprite.frame)?.cgImage()))
    }
    let (original, remade) = try (drawn(art), drawn(#require(bitmap.image)))
    try #require(original.count == remade.count && original.contains { $0 > 0 })
    let apart = zip(original, remade).count { abs(Int($0) - Int($1)) > 3 }
    #expect(apart == 0, "\(apart) channels differ: turned over, or its colours converted")
}

/// How much each pixel around the house at `back` owes to the night lights, with the shade off: as the game
/// shows them, or each drawn in place, just above its building, where what stands in front covers it by
/// itself.
@MainActor
private func lightAdded(_ snapshot: WorldSnapshot, inPlace: Bool) throws -> (added: [Int], baked: Int) {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    let source = FixedSnapshotSource(snapshot)
    scene.dataSource = source
    scene.nightLights.budget = .seconds(60)
    // The stubbed art is 1x, so bake at that scale too.
    scene.nightLights.scale = 1
    scene.nightLights.decode = { $0() }
    let view = SKView(frame: CGRect(origin: .zero, size: scene.size))
    view.presentScene(scene)
    scene.update(0)
    let house = try #require(scene.buildingNodes[back])
    let crop = CGRect(x: house.position.x - 80, y: house.position.y - 40, width: 160, height: 160)
    let buildings = Array(scene.buildingNodes.values)
    let lights = buildings.flatMap(scene.lightSprites)
    let baked = lights.count(where: \.isBaked)
    // A burning house's flames are drawn things, sorted with it.
    buildings.forEach { $0.childNode(withName: FireEffect.nodeName)?.removeFromParent() }
    if inPlace {
        for building in buildings {
            for light in scene.lightSprites(on: building) {
                light.showArt()
                light.isHidden = false
                let top = light.parent === building ? light : light.parent
                top?.zPosition = 0
            }
        }
    }
    scene.nightOverlay.alpha = 0
    let stage = SKNode()
    scene.children.forEach { $0.move(toParent: stage) }
    let drawn = { try pixels(#require(view.texture(from: stage, crop: crop)?.cgImage())) }
    let with = try drawn()
    lights.forEach { $0.isHidden = true }
    let without = try drawn()
    let added = stride(from: 0, to: with.count, by: 4).map { Int(with[$0]) - Int(without[$0]) }
    return (added, baked)
}

private let trees = [(7, 7), (6, 7), (7, 6), (8, 7)].map { TileCoordinate(x: $0.0, y: $0.1) }
private let watch = [(BuildingKind.fireWatch, TileCoordinate(x: 6, y: 7))]

@MainActor
@Test(
    "scenario: a light shows what it would if drawn in place",
    arguments: [
        // The layouts of the in-game check: a house right behind a house, trees, a fire watch, and a fire beside one.
        (BuildingState.operational, [(BuildingKind.house, TileCoordinate(x: 7, y: 7))], [TileCoordinate](), Age.industrial),
        (.operational, [], trees, .medieval),
        (.operational, watch, [], .medieval),
        (.burning, watch, [], .medieval)
    ]
)
func aLightShowsAsIfDrawnInPlace(
    state: BuildingState, others: [(BuildingKind, TileCoordinate)], trees: [TileCoordinate], age: Age
) throws {
    try SpriteAtlas.stub(art(["building-house", "building-fire-watch", "terrain-forest-"]))
    defer { SpriteAtlas.stub([:]) }
    let snapshot = town(state: state, others: others, trees: trees, age: age)
    let ours = try lightAdded(snapshot, inPlace: false)
    let truth = try lightAdded(snapshot, inPlace: true)
    try #require(ours.added.count == truth.added.count)
    let alone = try lightAdded(town(state: state, others: [], age: age), inPlace: true).added.count { $0 > 8 }
    let lit = truth.added.count { $0 > 8 }
    try #require(lit < alone, "something covers the light: \(lit) of \(alone)")
    let wrong = zip(ours.added, truth.added).count { abs($0 - $1) > 24 }
    // Soft edges and the covers' own pixel grid leave a fringe.
    #expect(wrong <= lit / 20 + 4, "\(wrong) of \(lit) lit pixels differ")
}

@MainActor
@Test("scenario: a presented scene warms up what the first bake of a launch needs")
func theFirstBakeIsWarmedUp() async {
    let scene = IsoWorldScene()
    let view = SKView(frame: CGRect(x: 0, y: 0, width: 64, height: 64))
    view.presentScene(scene)
    #expect(await scene.nightLights.warmUp?.value == true)
}

/// The decoding a scene asks for, held until the test runs it.
final class HeldDecoding: @unchecked Sendable {
    private(set) var waiting: [@Sendable () -> Void] = []

    var decoder: LightDecoder {
        { self.waiting.append($0) }
    }

    func run() {
        waiting.forEach { $0() }
        waiting = []
    }
}

@MainActor
@Test("a covered window stays dark until its art and masks are decoded, then is clipped")
func aCoveredWindowWaitsForItsDecoding() throws {
    try SpriteAtlas.stub(art(["building-house", "building-town-center"]))
    defer { SpriteAtlas.stub([:]) }
    let held = HeldDecoding()
    let (scene, _) = scene(town(others: [(.townCenter, TileCoordinate(x: 6, y: 7))]), decode: held.decoder)
    scene.update(1.0 / 60)
    let waiting = try window(of: scene, at: back)
    #expect(waiting.isHidden && !waiting.isBaked)
    #expect(scene.spriteReconcileCounts.lightsBaked == 0)
    held.run()
    scene.update(2.0 / 60)
    let decoded = try window(of: scene, at: back)
    #expect(decoded.isBaked || decoded.isHidden)
    #expect(scene.nightLights.pending.isEmpty)
}
