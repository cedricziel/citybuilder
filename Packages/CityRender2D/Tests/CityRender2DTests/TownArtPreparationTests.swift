import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// #883: the sprites prepared for a town are the ones it is drawn with.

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
