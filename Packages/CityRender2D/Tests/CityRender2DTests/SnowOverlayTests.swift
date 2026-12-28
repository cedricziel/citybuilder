import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// rendering-2_5d / Buildings carry snow in winter (#867).

private let anchor = TileCoordinate(x: 4, y: 4)

private func building(
    _ kind: BuildingKind, _ state: BuildingState = .operational, season: Season = .winter
) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 10, height: 10, fill: .grass, seed: 1).snapshot()
    let placed = Building(id: EntityID(raw: 1), kind: kind, anchor: anchor, state: state)
    let tiles = BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor)
    return WorldSnapshot(
        tickCount: base.tickCount, simulatedTime: base.simulatedTime, mapWidth: 10, mapHeight: 10,
        terrainGrid: base.terrainGrid, occupiedTiles: Dictionary(uniqueKeysWithValues: tiles.map { ($0, placed.id) }),
        buildings: [placed.id: placed], carriers: [], economy: base.economy, totalPopulation: base.totalPopulation,
        camera: Camera(centerX: 4, centerY: 4, zoom: 1), date: GameDate(year: 1200, season: season)
    )
}

@MainActor
private final class Town: IsoWorldDataSource {
    var snapshot: WorldSnapshot
    let scene = IsoWorldScene()

    init(_ snapshot: WorldSnapshot, hasArt: Bool = true) {
        self.snapshot = snapshot
        scene.size = CGSize(width: 1024, height: 768)
        // Of all the patches, the art has the mill's.
        scene.hasSprite = { name in
            SnowArt.isOverlay(name) ? hasArt && (!name.hasSuffix("-patch-snow") || name.hasPrefix("building-windmill")) : true
        }
        scene.dataSource = self
        scene.update(0)
    }

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }

    func show(_ next: WorldSnapshot) {
        snapshot = next
        scene.update(1)
    }

    var node: SKSpriteNode? {
        scene.buildingNodes[anchor]
    }

    var snow: SKSpriteNode? {
        node?.childNode(withName: IsoWorldScene.snowNodeName) as? SKSpriteNode
    }
}

@Suite("Snow overlays")
@MainActor
struct SnowOverlayTests {
    @Test("an overlay is named for the still picture", arguments: [
        ("building-house", "building-house-snow"),
        ("building-house-tier2-modern-east-asian", "building-house-tier2-modern-east-asian-snow"),
        ("building-town-center-operational-2", "building-town-center-snow"),
        ("building-port-n-operational-4", "building-port-n-snow"),
        ("building-monument-constructing-1", "building-monument-constructing-1-snow")
    ])
    func named(picture: String, overlay: String) {
        #expect(SnowArt.name(for: picture) == overlay)
    }

    @Test("construction stages, roads and ruins have no overlay", arguments: [
        "building-sawmill-constructing-1", "building-road-c5", "building-road-plaza-c3", "building-ruins-2", "walker-ne-0"
    ])
    func unnamed(picture: String) {
        #expect(SnowArt.name(for: picture) == nil)
    }

    @Test("overlays are packed by age, apart from the building art", arguments: [
        ("building-house-snow", "Snow"),
        ("building-house-antiquity-snow", "SnowAntiquity"),
        ("building-house-tier2-modern-mediterranean-snow", "SnowModern"),
        ("building-house-renaissance-snow", "SnowRenaissance")
    ])
    func atlases(overlay: String, atlas: String) {
        #expect(SpriteAtlasRouting.atlasName(for: overlay) == atlas)
    }

    @Test("an overlay is filtered like the art it lies on")
    func filtering() {
        #expect(TextureFiltering.mode(for: "building-house-snow") == .linear)
        #expect(TextureFiltering.mode(for: "building-town-center-snow") == .linear)
    }

    @Test("a finished building carries snow in winter, registered on it and under the night lights")
    func winter() throws {
        let town = Town(building(.house))
        let (node, snow) = try (#require(town.node), #require(town.snow))
        #expect(snow.anchorPoint == node.anchorPoint)
        #expect(snow.position == .zero)
        #expect(snow.zPosition > 0)
        #expect(snow.zPosition < IsoWorldScene.figureLift)
    }

    @Test("the other seasons have none", arguments: [Season.spring, .summer, .autumn])
    func otherSeasons(season: Season) {
        #expect(Town(building(.house, season: season)).snow == nil)
    }

    @Test("without the art nothing is added")
    func inert() {
        let town = Town(building(.house), hasArt: false)
        #expect(town.node != nil)
        #expect(town.snow == nil)
    }

    @Test("sites, burning buildings, roads and ruins stay bare", arguments: [
        (BuildingKind.house, BuildingState.constructing), (.house, .burning), (.road, .operational), (.ruins, .operational)
    ])
    func bare(kind: BuildingKind, state: BuildingState) {
        let town = Town(building(kind, state))
        #expect(town.node != nil)
        #expect(town.snow == nil)
    }

    @Test("an unfinished monument, which stands for seasons, carries snow")
    func monument() {
        let town = Town(building(.monument))
        #expect(town.node != nil)
        #expect(town.snow != nil)
        #expect(Town(building(.monument, .constructing)).snow == nil)
    }

    @Test("snow comes and goes with the season, on the building already there")
    func seasonTurns() {
        let town = Town(building(.house, season: .autumn))
        let node = town.node
        town.show(building(.house, season: .winter))
        #expect(town.node === node)
        #expect(town.snow != nil)
        town.show(building(.house, season: .spring))
        #expect(town.node === node)
        #expect(town.snow == nil)
    }

    @Test("a building finished in mid-winter has its snow at once")
    func finishedInWinter() {
        let town = Town(building(.sawmill, .constructing))
        #expect(town.snow == nil)
        town.show(building(.sawmill))
        #expect(town.snow != nil)
    }

    @Test("a working building keeps one overlay while its frames change")
    func animated() throws {
        let town = Town(building(.townCenter))
        let snow = try #require(town.snow)
        let node = try #require(town.node)
        node.texture = SKTexture()
        town.scene.update(2)
        #expect(town.snow === snow)
        #expect(node.children.count { $0.name == IsoWorldScene.snowNodeName } == 1)
    }

    @Test("a building whose art has patches gets one beside its overlay until spring, another none", arguments: [
        (BuildingKind.windmill, true), (.house, false)
    ])
    func patched(kind: BuildingKind, has: Bool) {
        let town = Town(building(kind))
        #expect((town.node?.childNode(withName: IsoWorldScene.snowPatchNodeName) != nil) == has)
        town.show(building(kind, season: .spring))
        #expect(town.node?.childNode(withName: IsoWorldScene.snowPatchNodeName) == nil)
    }

    @Test("a patch follows its building's frame, and hides for a picture that has none")
    func follows() {
        let (first, second, other) = (SKTexture(), SKTexture(), SKTexture())
        let (under, over) = (SKTexture(), SKTexture())
        let patch = SnowPatchNode(patches: [(first, under), (second, over)], size: CGSize(width: 8, height: 8))
        let node = SKSpriteNode(texture: first)
        node.addChild(patch)
        patch.follow()
        #expect(patch.texture === under && !patch.isHidden)
        node.texture = second
        patch.follow()
        #expect(patch.texture === over)
        node.texture = other
        patch.follow()
        #expect(patch.isHidden)
    }
}
