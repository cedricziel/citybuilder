import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// #883: a building's art is decoded before it comes into view.

private let shoreKinds: [BuildingKind] = [.port, .shipyard]

/// Lays buildings out on a grid, one per cell.
private struct Town {
    var world: World
    private var placed = 0

    init(culture: Culture, age: Age) {
        world = World.fixtureWithTerrain(width: 160, height: 160, fill: .grass, seed: 1)
        world.culture = culture
        world.age = age
    }

    @discardableResult
    mutating func add(
        _ kind: BuildingKind, _ state: BuildingState = .operational, shore: ShoreOrientation? = nil,
        change: (inout Building) -> Void = { _ in }
    ) -> EntityID {
        let anchor = TileCoordinate(x: 2 + (placed % 26) * 6, y: 2 + (placed / 26) * 6)
        placed += 1
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw &+= 1
        let tiles = BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor)
        let isLand: (TileCoordinate) -> Bool = { tile in
            switch shore {
            case .n: tile.y > anchor.y
            case .s: tile.y == anchor.y
            case .e: tile.x == anchor.x
            case .w: tile.x > anchor.x
            case nil: false
            }
        }
        var building = Building(
            id: id, kind: kind, anchor: anchor, state: state,
            landFaceTiles: shore == nil ? [] : tiles.filter(isLand),
            seaFaceTiles: shore == nil ? [] : tiles.filter { !isLand($0) }
        )
        change(&building)
        world.buildings[id] = building
        for tile in tiles {
            world.occupiedTiles[tile] = id
        }
        return id
    }
}

/// Every building kind in every state, the shore kinds on every side, and the looks that change a
/// building's picture.
private func everyBuilding(culture: Culture, age: Age) -> Town {
    var town = Town(culture: culture, age: age)
    let states: [BuildingState] = [.planned, .constructing, .operational, .burning]
    for kind in BuildingKind.allCases {
        for state in states {
            if shoreKinds.contains(kind) {
                for side in ShoreOrientation.allCases {
                    town.add(kind, state, shore: side)
                }
            } else {
                town.add(kind, state)
            }
        }
    }
    town.add(.shipyard, shore: .n) { $0.awaitsShipOrder = true }
    town.add(.sawmill, .constructing) { $0.constructionState = .waitingForMaterials }
    for kind in BuildingKind.allCases where kind.isCultureSignature || !kind.signatureReaches.isEmpty {
        town.add(kind) { $0.fuelled = true }
    }
    town.add(.monument) { $0.projectStages = World.monumentStages }
    for tier in HouseTier.allCases {
        let house = town.add(.house)
        var population = HousePopulation()
        population.tier = tier
        town.world.populations[house] = population
    }
    return town
}

/// The names of every sprite in the shipped atlases; the test bundle has none compiled.
private func shippedSprites() throws -> [String] {
    try atlasFiles().map { String($0.dropLast(4).split(separator: "@")[0]) }
}

@MainActor
@Test(
    "the names prepared are the names the factory and the window glow ask for",
    arguments: [(Culture.northernEuropean, Age.medieval), (.mediterranean, .renaissance), (.eastAsian, .industrial)]
)
func preparedNamesAreTheNamesAskedFor(culture: Culture, age: Age) throws {
    try SpriteAtlas.stub(Dictionary(shippedSprites().map { ($0, SKTexture()) }, uniquingKeysWith: { first, _ in first }))
    defer { SpriteAtlas.stub([:]) }
    let snapshot = everyBuilding(culture: culture, age: age).world.snapshot()
    let scene = IsoWorldScene()
    scene.culture = snapshot.culture
    scene.age = snapshot.age
    let specs = SnapshotReconciler.buildingSprites(in: snapshot, xRange: 0 ... 159, yRange: 0 ... 159, roadLinks: nil)
    #expect(specs.count == snapshot.buildings.count)

    SpriteAnimation.forgetActions()
    defer { SpriteAnimation.forgetActions() }
    let asked = SpriteAtlasCache.AskedNames()
    SpriteAtlasCache.$askedNames.withValue(asked) {
        for spec in specs {
            let node = scene.makeBuildingNode(for: spec)
            if let kind = IsoWorldScene.windowedKind(of: spec) {
                _ = scene.makeGlow(for: node, kind: kind, id: snapshot.occupiedTiles[spec.coord])
            }
        }
    }

    let prepared = Set(scene.townSpriteNames(in: snapshot))
    #expect(asked.names.subtracting(prepared).sorted() == [])
    #expect(prepared.subtracting(asked.names).sorted() == [])
    #expect(Set(ShoreOrientation.allCases.map { "building-port-\($0.rawValue)-operational-0" }).isSubset(of: prepared))
    #expect(prepared.contains { $0.contains("-lights") })
}

/// Hands out a texture per name and waits to be told it is ready.
@MainActor
private final class SlowLoader: SpriteLoading {
    func releaseSnow() {}

    var started: [String] = []
    var adopted: [String] = []
    var nothingToLoad: Set<String> = []
    private var ready: (@Sendable () -> Void)?

    func startLoading(_ name: String, ready: @escaping @Sendable () -> Void) -> SKTexture? {
        guard !nothingToLoad.contains(name) else { return nil }
        started.append(name)
        self.ready = ready
        return SKTexture()
    }

    func adopt(_: SKTexture, named name: String) {
        adopted.append(name)
    }

    func finish() {
        ready?()
    }
}

@MainActor
@Test("one sprite loads at a time, and it is adopted before the next starts")
func oneSpriteAtATime() {
    let loader = SlowLoader()
    loader.nothingToLoad = ["b"]
    let preparation = SpritePreparation(names: ["a", "b", "c"], loader: loader)
    preparation.advance()
    preparation.advance()
    #expect(loader.started == ["a"] && loader.adopted == [])
    loader.finish()
    preparation.advance()
    #expect(loader.adopted == ["a"] && loader.started == ["a", "c"])
    loader.finish()
    preparation.advance()
    #expect(loader.adopted == ["a", "c"])
}

@MainActor
@Test("a stopped preparation starts nothing more")
func stoppedPreparationStartsNothing() {
    let loader = SlowLoader()
    let preparation = SpritePreparation(names: ["a", "b"], loader: loader)
    preparation.advance()
    preparation.stop()
    loader.finish()
    preparation.advance()
    #expect(loader.started == ["a"] && loader.adopted == [])
}

@MainActor
@Test("the town's art starts loading after the map's first update, for buildings out of view too")
func preparationStartsAfterTheFirstUpdate() {
    var town = Town(culture: .northernEuropean, age: .medieval)
    town.add(.warehouse)
    town.world.camera = Camera(centerX: 150, centerY: 150, zoom: 1)
    let source = FixedSnapshotSource(town.world.snapshot())
    let loader = SlowLoader()
    let scene = IsoWorldScene()
    scene.dataSource = source
    scene.spriteLoader = loader
    scene.update(0)
    #expect(loader.started == [])
    scene.update(1.0 / 60)
    #expect(loader.started == ["building-warehouse"])
}

@MainActor
@Test("by day, the masks and window art of the town are decoded once its sprites are prepared")
func nightLightArtIsAskedForByDay() {
    var town = Town(culture: .northernEuropean, age: .medieval)
    town.add(.house)
    SpriteAtlas.stub(["building-house": SKTexture(), "building-house-lights": SKTexture()])
    defer { SpriteAtlas.stub([:]) }
    var snapshot = town.world.snapshot()
    snapshot.tickCount = 180
    let source = FixedSnapshotSource(snapshot)
    let loader = SlowLoader()
    loader.nothingToLoad = Set(IsoWorldScene().townSpriteNames(in: snapshot))
    let decoding = HeldDecoding()
    let scene = IsoWorldScene()
    scene.dataSource = source
    scene.spriteLoader = loader
    scene.nightLights.decode = decoding.decoder
    scene.update(0)
    #expect(decoding.waiting.isEmpty)
    scene.update(1.0 / 60)
    #expect(decoding.waiting.count == 2, "the house's mask and its window art")
    scene.update(2.0 / 60)
    #expect(decoding.waiting.count == 2)
}

@MainActor
@Test("a town's light art is asked for over several frames, within the budget")
func nightLightArtIsAskedForAFewBuildingsAFrame() {
    var town = Town(culture: .northernEuropean, age: .medieval)
    town.add(.house)
    town.add(.granary)
    SpriteAtlas.stub(["building-house": SKTexture(), "building-house-lights": SKTexture()])
    defer { SpriteAtlas.stub([:]) }
    var snapshot = town.world.snapshot()
    snapshot.tickCount = 180
    let source = FixedSnapshotSource(snapshot)
    let loader = SlowLoader()
    loader.nothingToLoad = Set(IsoWorldScene().townSpriteNames(in: snapshot))
    let decoding = HeldDecoding()
    let scene = IsoWorldScene()
    scene.dataSource = source
    scene.spriteLoader = loader
    scene.nightLights.decode = decoding.decoder
    // No time at all: one building a frame.
    scene.nightLights.budget = .zero
    scene.update(0)
    scene.update(1.0 / 60)
    let first = decoding.waiting.count
    #expect(first == 1 || first == 2, "one building's mask and window art")
    for frame in 2 ... 6 {
        scene.update(Double(frame) / 60)
    }
    #expect(decoding.waiting.count > first)
}
