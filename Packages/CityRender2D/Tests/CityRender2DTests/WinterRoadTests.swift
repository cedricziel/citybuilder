import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// rendering-2_5d / Roads freeze in winter (#867).

private let first = TileCoordinate(x: 4, y: 4), second = TileCoordinate(x: 5, y: 4)

private func roads(_ season: Season, at tiles: [TileCoordinate] = [first], tick: UInt64 = 0) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 10, height: 10, fill: .grass, seed: 1).snapshot()
    let placed = tiles.enumerated().map { index, tile in
        Building(id: EntityID(raw: UInt32(index + 1)), kind: .road, anchor: tile, state: .operational)
    }
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 10, mapHeight: 10,
        terrainGrid: base.terrainGrid,
        occupiedTiles: Dictionary(uniqueKeysWithValues: placed.map { ($0.anchor, $0.id) }),
        buildings: Dictionary(uniqueKeysWithValues: placed.map { ($0.id, $0) }),
        carriers: [], economy: base.economy, totalPopulation: base.totalPopulation,
        camera: Camera(centerX: 4, centerY: 4, zoom: 1), date: GameDate(year: 1200, season: season)
    )
}

@MainActor
private final class Town: IsoWorldDataSource {
    var snapshot: WorldSnapshot
    let scene = IsoWorldScene()
    private var time: TimeInterval = 0

    init(_ snapshot: WorldSnapshot, hasArt: Bool = true) {
        self.snapshot = snapshot
        scene.size = CGSize(width: 1024, height: 768)
        scene.hasSprite = { hasArt || !WinterRoad.isWinter($0) }
        scene.dataSource = self
        show(snapshot)
    }

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }

    func show(_ next: WorldSnapshot) {
        snapshot = next
        time += 1
        scene.update(time)
    }

    func picture(at tile: TileCoordinate) -> String? {
        scene.buildingNodes[tile]?.userData?[IsoWorldScene.textureNameKey] as? String
    }
}

@Suite("Winter roads")
@MainActor
struct WinterRoadTests {
    @Test("every road sprite names its twin, and nothing else does", arguments: [
        ("building-road", "building-road-winter"),
        ("building-road-plaza-c23", "building-road-plaza-c23-winter"),
        ("building-house", nil), ("building-road-c5-winter", nil)
    ] as [(String, String?)])
    func named(picture: String, twin: String?) {
        #expect(WinterRoad.name(for: picture) == twin)
    }

    @Test("a winter road is packed apart and filtered like its summer tile")
    func routing() {
        #expect(SpriteAtlasRouting.atlasName(for: "building-road-c5-winter") == WinterRoad.atlasName)
        #expect(TextureFiltering.mode(for: "building-road-c5-winter") == TextureFiltering.mode(for: "building-road-c5"))
        #expect(TextureFiltering.mode(for: "building-road-plaza-c3-winter") == .linear)
    }

    @Test("roads freeze and thaw with the season, all at once, on the nodes already there")
    func seasonTurns() {
        let town = Town(roads(.autumn, at: [first, second]))
        let node = town.scene.buildingNodes[first]
        #expect(town.picture(at: first) == "building-road-c1")
        town.show(roads(.winter, at: [first, second]))
        #expect(town.scene.buildingNodes[first] === node)
        #expect(town.picture(at: first) == "building-road-c1-winter")
        #expect(town.picture(at: second) == "building-road-c4-winter")
        town.show(roads(.spring, at: [first, second]))
        #expect(town.picture(at: first) == "building-road-c1")
        #expect(town.picture(at: second) == "building-road-c4")
    }

    @Test("a road laid in mid-winter is frozen at once, and so is the neighbour it joins")
    func laidInWinter() {
        let town = Town(roads(.winter))
        town.show(roads(.winter, at: [first, second]))
        #expect(town.picture(at: first) == "building-road-c1-winter")
        #expect(town.picture(at: second) == "building-road-c4-winter")
    }

    @Test("without the winter tile a road keeps its summer one")
    func fallback() {
        #expect(Town(roads(.winter), hasArt: false).picture(at: first) == "building-road-c0")
    }

    @Test("a memory warning thaws every road, and one laid afterwards too")
    func memoryWarning() {
        let town = Town(roads(.winter))
        town.scene.dropSnow()
        #expect(town.picture(at: first) == "building-road-c0")
        town.show(roads(.winter, at: [first, second], tick: 1))
        #expect(town.picture(at: first) == "building-road-c1")
        #expect(town.picture(at: second) == "building-road-c4")
    }

    @Test("the road about to be placed is shown as the season's tile", arguments: [
        (Season.winter, "building-road-winter"), (.summer, "building-road")
    ])
    func preview(season: Season, picture: String) {
        #expect(Town(roads(season)).scene.roadPicture("building-road") == picture)
    }

    @Test("the winter tiles of the town are loaded with its overlays")
    func loadedAhead() {
        let town = Town(roads(.winter, at: [first, second]))
        #expect(town.scene.townSnowNames(in: town.snapshot).filter(WinterRoad.isWinter)
            == ["building-road-c1-winter", "building-road-c4-winter"])
        #expect(Set(town.scene.townSnowNames(in: town.snapshot)).isSuperset(of: WinterShore.names))
    }

    @Test("releasing forgets the winter roads")
    func release() {
        let cache = SpriteAtlasCache { RoadAtlas($0) }
        _ = cache.texture(named: "building-road-c5-winter")
        #expect(cache.isAtlasConstructed(named: WinterRoad.atlasName))
        cache.releaseSnow()
        #expect(!cache.isAtlasConstructed(named: WinterRoad.atlasName))
    }
}

private final class RoadAtlas: NamedTextures {
    let textureNames = ["building-road-c5-winter"]

    init(_: String) {}

    func textureNamed(_: String) -> SKTexture {
        SKTexture()
    }
}
