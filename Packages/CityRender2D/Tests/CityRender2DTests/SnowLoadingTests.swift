import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// rendering-2_5d / Snow art is held only for winter (#867).

private let anchor = TileCoordinate(x: 4, y: 4)
private let lateAutumn = CalendarState.ticksPerSeason * 2 + SnowKeeper.loadFrom
private let winter = CalendarState.ticksPerSeason * 3

private func house(_ season: Season, tick: UInt64) -> WorldSnapshot {
    let base = World.fixtureWithTerrain(width: 10, height: 10, fill: .grass, seed: 1).snapshot()
    let placed = Building(id: EntityID(raw: 1), kind: .house, anchor: anchor, state: .operational)
    let tiles = BuildingCatalog.spec(for: .house).footprint.tiles(anchor: anchor)
    return WorldSnapshot(
        tickCount: tick, simulatedTime: base.simulatedTime, mapWidth: 10, mapHeight: 10,
        terrainGrid: base.terrainGrid, occupiedTiles: Dictionary(uniqueKeysWithValues: tiles.map { ($0, placed.id) }),
        buildings: [placed.id: placed], carriers: [], economy: base.economy, totalPopulation: base.totalPopulation,
        camera: Camera(centerX: 4, centerY: 4, zoom: 1), date: GameDate(year: 1200, season: season)
    )
}

@MainActor
private final class Loader: SpriteLoading {
    var loaded: [String] = []
    var releases = 0

    func startLoading(_ name: String, ready _: @escaping @Sendable () -> Void) -> SKTexture? {
        loaded.append(name)
        return nil
    }

    func adopt(_: SKTexture, named _: String) {}

    func releaseSnow() {
        releases += 1
    }
}

@MainActor
private final class Town: IsoWorldDataSource {
    var snapshot: WorldSnapshot
    let scene = IsoWorldScene()
    let loader = Loader()
    private var time: TimeInterval = 0

    init(_ snapshot: WorldSnapshot) {
        self.snapshot = snapshot
        scene.size = CGSize(width: 1024, height: 768)
        scene.hasSprite = { _ in true }
        scene.spriteLoader = loader
        scene.dataSource = self
        show(snapshot)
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

    var overlaysLoaded: [String] {
        loader.loaded.filter(SnowArt.isOverlay)
    }

    var hasSnow: Bool {
        scene.buildingNodes[anchor]?.childNode(withName: IsoWorldScene.snowNodeName) != nil
    }
}

@Suite("Snow loading")
@MainActor
struct SnowLoadingTests {
    @Test("nothing is loaded before late autumn", arguments: [
        (Season.summer, CalendarState.ticksPerSeason), (.autumn, lateAutumn - 1)
    ])
    func early(season: Season, tick: UInt64) {
        #expect(Town(house(season, tick: tick)).overlaysLoaded.isEmpty)
    }

    @Test("the town's overlays are loaded late in autumn, before they show")
    func lateInAutumn() {
        let town = Town(house(.autumn, tick: lateAutumn))
        #expect(!town.overlaysLoaded.isEmpty)
        #expect(!town.hasSnow)
    }

    @Test("spring takes them off and lets them go, once")
    func spring() {
        let town = Town(house(.winter, tick: winter))
        #expect(town.hasSnow)
        let before = town.loader.releases
        town.show(house(.spring, tick: winter + CalendarState.ticksPerSeason))
        town.show(house(.spring, tick: winter + CalendarState.ticksPerSeason + 1))
        #expect(!town.hasSnow)
        #expect(town.loader.releases == before + 1)
    }

    @Test("a memory warning leaves buildings bare until the next load")
    func memoryWarning() {
        let town = Town(house(.winter, tick: winter))
        town.scene.dropSnow()
        #expect(!town.hasSnow)
        #expect(town.loader.releases > 0)
        let loads = town.loader.loaded.count
        town.show(house(.winter, tick: winter + 1))
        #expect(!town.hasSnow)
        #expect(town.loader.loaded.count == loads)

        town.show(house(.spring, tick: winter + CalendarState.ticksPerSeason))
        town.show(house(.winter, tick: winter + CalendarState.ticksPerYear))
        #expect(town.hasSnow)
    }

    @Test("releasing forgets the snow atlases and keeps the others")
    func cache() {
        let cache = SpriteAtlasCache { NamedAtlas($0) }
        _ = cache.texture(named: "building-house")
        _ = cache.texture(named: "building-house-snow")
        cache.releaseSnow()
        #expect(cache.isAtlasConstructed(named: "Kit"))
        #expect(!cache.isAtlasConstructed(named: "Snow"))
    }
}

private final class NamedAtlas: NamedTextures {
    let textureNames: [String]

    init(_ atlas: String) {
        textureNames = atlas == "Snow" ? ["building-house-snow"] : ["building-house"]
    }

    func textureNamed(_: String) -> SKTexture {
        SKTexture()
    }
}
