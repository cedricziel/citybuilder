import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// openspec/changes/add-decorations, spec rendering-2_5d. The package has no atlases, so the tests read
// the name each node was drawn from.

private func spot(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// Open grass, all of it the player's, with the money for any square.
private func meadow() -> World {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.seedTestFunds(100_000)
    return world
}

private extension World {
    mutating func send(_ commands: Command...) {
        for command in commands {
            enqueue(command)
        }
        _ = tick()
    }

    mutating func road(_ tiles: [TileCoordinate]) {
        for tile in tiles {
            send(.place(.road, at: tile))
        }
    }
}

/// A scene with `world` on it, drawn as far as the sprites go.
@MainActor
private final class Town {
    let scene = IsoWorldScene()
    let source: FixedSnapshotSource
    private var time: TimeInterval = 1

    convenience init(_ world: World, at centre: TileCoordinate = spot(8, 8)) {
        self.init(world.snapshot(), at: centre)
    }

    init(_ from: WorldSnapshot, at centre: TileCoordinate = spot(8, 8)) {
        var snapshot = from
        snapshot.camera = Camera(centerX: Double(centre.x), centerY: Double(centre.y), zoom: 1)
        source = FixedSnapshotSource(snapshot)
        scene.size = CGSize(width: 1400, height: 1000)
        scene.hasSprite = { _ in true }
        scene.dataSource = source
        draw()
    }

    func show(_ world: World, tick: UInt64? = nil) {
        var snapshot = world.snapshot()
        snapshot.camera = source.snapshot.camera
        if let tick { snapshot.tickCount = tick }
        source.snapshot = snapshot
        draw()
    }

    func draw() {
        time += 1.0 / 60
        scene.update(time)
    }

    /// The pieces on `tile`, paving first.
    func pieces(at tile: TileCoordinate) -> [SKSpriteNode] {
        scene.decor.nodes.filter { $0.key.anchor == tile }.values.sorted { $0.zPosition < $1.zPosition }
    }

    func names(at tile: TileCoordinate) -> [String] {
        pieces(at: tile).map(name)
    }

    func name(_ node: SKNode) -> String {
        node.userData?[IsoWorldScene.textureNameKey] as? String ?? ""
    }
}

/// Tick 0 is at `TimeOfDay.startFraction` of the day.
/// `world` as it looks in winter.
private func inWinter(_ world: World) -> WorldSnapshot {
    let base = world.snapshot()
    return WorldSnapshot(
        tickCount: base.tickCount, simulatedTime: base.simulatedTime, mapWidth: base.mapWidth, mapHeight: base.mapHeight,
        terrainGrid: base.terrainGrid, occupiedTiles: base.occupiedTiles, buildings: base.buildings, carriers: [],
        economy: base.economy, totalPopulation: 0, camera: base.camera, date: GameDate(year: 1200, season: .winter),
        culture: base.culture, decorations: base.decorations
    )
}

private let midnight = UInt64((1 - TimeOfDay.startFraction) * Double(TimeOfDay.ticksPerDay))
private let noon = UInt64((0.5 - TimeOfDay.startFraction) * Double(TimeOfDay.ticksPerDay))

@MainActor
@Test("scenario: Behind and in front")
func behindAndInFront() throws {
    var world = meadow()
    world.send(.place(.house, at: spot(8, 8)), .decorate(.tree, at: [spot(7, 8), spot(10, 8)]))
    let town = Town(world)
    let house = try #require(town.scene.buildingNodes[spot(8, 8)])
    let behind = try #require(town.pieces(at: spot(7, 8)).first)
    let front = try #require(town.pieces(at: spot(10, 8)).first)
    #expect(behind.zPosition < house.zPosition)
    #expect(front.zPosition > house.zPosition)
}

@MainActor
@Test("a piece stands on its footprint as a building does")
func aPieceStandsOnItsFootprint() throws {
    var world = meadow()
    world.send(.decorate(.fountain, at: [spot(4, 4)]), .decorate(.paving, at: [spot(8, 8)]))
    let town = Town(world)
    let fountain = try #require(town.pieces(at: spot(4, 4)).first)
    let tile = IsoMath.screenPoint(forTile: spot(4, 4))
    #expect(fountain.position == CGPoint(x: tile.x, y: tile.y - 48))
    #expect(fountain.anchorPoint == CGPoint(x: 0.5, y: 0))
    let paving = try #require(town.pieces(at: spot(8, 8)).first)
    // Flat with the roads, and under them.
    #expect(paving.zPosition < IsoWorldScene.flatGroundZ)
    #expect(paving.zPosition > 1)
}

@MainActor
@Test("scenario: The same tree after loading")
func theSameTreeAfterLoading() throws {
    var world = meadow()
    let tiles = (0 ..< 10).map { spot(3 + $0, 9) }
    world.send(.decorate(.tree, at: tiles))
    let town = Town(world)
    let before = tiles.map { town.names(at: $0) }
    let shapes: Set = ["decor-tree", "decor-tree-v1", "decor-tree-v2"]
    #expect(Set(before.joined()).isSubset(of: shapes))
    #expect(Set(before.joined()).count > 1)
    let loaded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    let again = Town(loaded)
    #expect(tiles.map { again.names(at: $0) } == before)
}

@MainActor
@Test("scenario: A bench looks at the road")
func aBenchLooksAtTheRoad() {
    var world = meadow()
    world.road([spot(4, 5), spot(10, 4)])
    world.send(.decorate(.paving, at: [spot(15, 4)]), .decorate(.bench, at: [spot(4, 4), spot(9, 4), spot(14, 4), spot(19, 4)]))
    let town = Town(world)
    #expect(town.names(at: spot(4, 4)) == ["decor-bench-s"])
    #expect(town.names(at: spot(9, 4)) == ["decor-bench-e"])
    #expect(town.names(at: spot(14, 4)) == ["decor-bench-e"])
    // Nothing to look at.
    #expect(town.names(at: spot(19, 4)) == ["decor-bench-s"])
}

@MainActor
@Test("scenario: A hedge goes round a corner")
func aHedgeGoesRoundACorner() {
    var world = meadow()
    world.send(.decorate(.hedge, at: [spot(5, 5), spot(4, 5), spot(5, 6)]))
    let town = Town(world)
    #expect(town.names(at: spot(5, 5)) == ["decor-hedge-c6"])
    // Placing or removing a piece redraws the neighbours.
    world.send(.clearDecorations(at: [spot(5, 6)], all: false))
    town.show(world)
    #expect(town.names(at: spot(5, 5)) == ["decor-hedge-c4"])
    #expect(town.names(at: spot(5, 6)) == [])
}

@MainActor
@Test("flower beds join their own kind alone")
func bedsJoinTheirOwnKind() {
    var world = meadow()
    world.send(.decorate(.flowerBed, at: [spot(5, 5), spot(6, 5)]), .decorate(.hedge, at: [spot(5, 6)]))
    let town = Town(world)
    #expect(town.names(at: spot(5, 5)) == ["decor-bed-c1"])
    #expect(town.names(at: spot(5, 6)) == ["decor-hedge-c0"])
}

@MainActor
@Test("scenario: Paving meets the road")
func pavingMeetsTheRoad() {
    var world = meadow()
    world.road([spot(6, 5)])
    world.send(.decorate(.paving, at: [spot(5, 5)]))
    #expect(Town(world).names(at: spot(5, 5)) == ["decor-paving-c1"])
}

@MainActor
@Test("paving meets the town center")
func pavingMeetsTheTownCenter() {
    let center = Set(Footprint(width: 2, height: 2).tiles(anchor: spot(5, 5)))
    let plan = DecorPlanner(layer: nil, roads: [], townCenter: center)
    #expect(plan.pavingMask(at: spot(4, 5)) == 1)
}

@MainActor
@Test("scenario: A road through a square")
func aRoadThroughASquare() {
    var world = meadow()
    let street = (2 ... 12).map { spot($0, 6) }
    world.road(street)
    world.send(.decorate(.paving, at: (5 ... 8).flatMap { [spot($0, 5), spot($0, 7)] }))
    let town = Town(world)
    let roads = RoadLinks.links(in: town.source.snapshot)
    for x in 5 ... 8 {
        #expect(roads[spot(x, 6)] == RoadLink(mask: 1 | 4, plaza: true), "\(x)")
    }
    // A road that only touches the square at a corner is cobbled.
    #expect(roads[spot(4, 6)]?.plaza == true)
    #expect(roads[spot(3, 6)]?.plaza == false)
}

@MainActor
@Test("scenario: No grass between road and paving")
func noGrassBetweenRoadAndPaving() throws {
    var world = meadow()
    world.road((2 ... 12).map { spot($0, 6) })
    world.send(.decorate(.paving, at: (5 ... 8).flatMap { [spot($0, 5), spot($0, 7)] }))
    let town = Town(world)
    for x in 5 ... 8 {
        // Joins the paving beside it, the road running on: no edge towards either side.
        let under = try #require(town.names(at: spot(x, 6)).first)
        let mask = try #require(Int(under.dropFirst("decor-paving-c".count)))
        #expect(mask & (2 | 8) == 2 | 8, "\(x)")
        let road = try #require(town.scene.buildingNodes[spot(x, 6)])
        #expect(road.zPosition > town.pieces(at: spot(x, 6))[0].zPosition, "\(x)")
    }
    // A road that only touches the square at a corner has no paving under it.
    #expect(town.names(at: spot(4, 6)) == [])
    // The square's end has its kerb: the road beyond it is not part of it.
    #expect(town.names(at: spot(8, 6)) == ["decor-paving-c14"])
}

@MainActor
@Test("scenario: A road that ends at paving")
func aRoadThatEndsAtPaving() {
    var world = meadow()
    world.road([spot(3, 6), spot(4, 6)])
    world.send(.decorate(.paving, at: [spot(5, 6)]))
    let town = Town(world)
    #expect(RoadLinks.links(in: town.source.snapshot)[spot(4, 6)] == RoadLink(mask: 4, plaza: true))
    #expect(town.names(at: spot(4, 6)).count == 1)
}

/// A tree, a bed, a fountain and paving, and the tiles they stand on.
private func wintryPieces() -> (World, [TileCoordinate]) {
    var world = meadow()
    world.send(
        .decorate(.tree, at: [spot(5, 5)]), .decorate(.flowerBed, at: [spot(7, 5)]),
        .decorate(.fountain, at: [spot(9, 9)]), .decorate(.paving, at: [spot(3, 3)])
    )
    return (world, [spot(5, 5), spot(7, 5), spot(9, 9), spot(3, 3)])
}

@MainActor
@Test("scenario: Winter")
func thePiecesTurnToWinter() {
    let (world, tiles) = wintryPieces()
    let town = Town(inWinter(world))
    let frozen = ["decor-tree", "decor-bed", "decor-fountain", "decor-paving"]
    #expect(zip(tiles.flatMap { town.names(at: $0) }, frozen).allSatisfy { $0.hasPrefix($1) && $0.hasSuffix("-winter") })
    #expect(town.names(at: spot(9, 9)) == ["decor-fountain-winter"])
    #expect(town.pieces(at: spot(9, 9)).first?.action(forKey: BuildingMotion.key) == nil)
}

@MainActor
@Test("scenario: Memory runs short")
func shortMemoryBringsSummerBack() {
    let (world, tiles) = wintryPieces()
    let summer = Town(world)
    let names = tiles.flatMap { summer.names(at: $0) }
    let town = Town(inWinter(world))
    #expect(tiles.flatMap { town.names(at: $0) } != names)
    town.scene.dropSnow()
    town.draw()
    #expect(tiles.flatMap { town.names(at: $0) } == names)
}

@MainActor
@Test("scenario: Lamps at night")
func lampsAtNight() throws {
    var world = meadow()
    world.send(.decorate(.lamp, at: [spot(5, 5)]))
    let town = Town(world)
    town.show(world, tick: midnight)
    let lamp = try #require(town.pieces(at: spot(5, 5)).first)
    let light = try #require(lamp.children.first as? SKSpriteNode)
    #expect(lamp.children.count == 1)
    #expect(town.name(light) == "decor-lamp-light")
    #expect(light.alpha > 0.5)
    #expect(light.blendMode == .add)
    // Over the night shade, its pool on the lamp's tile.
    #expect(lamp.zPosition + light.zPosition > town.scene.nightOverlay.zPosition)
    #expect(light.position == CGPoint(x: 0, y: 16))
    #expect(abs(light.anchorPoint.y - 40.0 / 96.0) < 0.001)
    town.show(world, tick: noon)
    #expect(light.alpha == 0)
}

@MainActor
@Test("the fountain's water runs, holds while paused and stops for Reduce Motion")
func theFountainsWater() throws {
    var world = meadow()
    world.send(.decorate(.fountain, at: [spot(9, 9)]))
    let town = Town(world)
    let fountain = try #require(town.pieces(at: spot(9, 9)).first)
    #expect(town.name(fountain) == "decor-fountain-operational-0")
    let water = try #require(fountain.action(forKey: BuildingMotion.key))
    #expect(water.speed == 1)
    town.scene.reduceMotion = true
    town.draw()
    #expect(fountain.action(forKey: BuildingMotion.key)?.speed == 0)
}

@MainActor
@Test("scenario: A busy town with a large garden")
func aLargeGardenIsGoneOverOnce() {
    var world = meadow()
    let tiles = (0 ..< 24).flatMap { y in (0 ..< 24).map { spot($0, y) } }
    world.send(.decorate(.flowerBed, at: Array(tiles.dropLast(60).prefix(500))))
    let town = Town(world)
    #expect(town.scene.spriteReconcileCounts.decorPasses == 1)
    let ground = town.scene.spriteReconcileCounts.groundRebuilds
    let site = tiles[tiles.count - 1]
    world.send(.place(.house, at: site))
    for _ in 0 ..< 100 {
        _ = world.tick()
        town.show(world)
    }
    // The house's arrival changed neither the pieces nor a road.
    #expect(town.scene.spriteReconcileCounts.decorPasses == 1)
    world.send(.decorate(.tree, at: [tiles[tiles.count - 3]]))
    town.show(world)
    #expect(town.scene.spriteReconcileCounts.decorPasses == 2)
    #expect(town.scene.spriteReconcileCounts.groundRebuilds == ground)
}

@MainActor
@Test("a piece on a forest tile takes the wild trees off it while it stands")
func aPieceHidesTheWildTrees() {
    var world = World.fixtureWithTerrain(width: 12, height: 12, fill: .forest, seed: 1)
    world.seedTestFunds(1000)
    let town = Town(world, at: spot(5, 5))
    #expect(town.scene.objectNode(at: spot(5, 5)) != nil)
    world.send(.decorate(.bench, at: [spot(5, 5)]))
    town.show(world)
    #expect(town.scene.objectNode(at: spot(5, 5)) == nil)
    #expect(town.scene.objectNode(at: spot(6, 5)) != nil)
    world.send(.clearDecorations(at: [spot(5, 5)], all: false))
    town.show(world)
    #expect(town.scene.objectNode(at: spot(5, 5)) != nil)
}

@MainActor
@Test("a tap on a roof goes to the house behind a tree")
func aTapPassesThroughAPiece() {
    var world = meadow()
    world.send(.place(.house, at: spot(8, 8)), .decorate(.tree, at: [spot(10, 9)]))
    let town = Town(world)
    // The package has no atlases; give the house the height of its art.
    town.scene.buildingNodes[spot(8, 8)]?.size = CGSize(width: 128, height: 96)
    let roof = IsoMath.screenPoint(forTile: spot(8, 8))
    #expect(town.scene.buildingTile(at: CGPoint(x: roof.x, y: roof.y + 16)) == spot(8, 8))
}

@MainActor
@Test("scenario: the held piece shows the joins it will have")
func theGhostShowsItsJoins() throws {
    var world = meadow()
    world.send(.decorate(.hedge, at: [spot(8, 8)]))
    let town = Town(world)
    town.scene.ghostProvider = { .init(item: .decoration(.hedge), tile: spot(9, 8), valid: true) }
    town.draw()

    let ghost = try #require(town.scene.ghostNode)
    // Towards -x, where the hedge stands.
    #expect(ghost.userData?[IsoWorldScene.textureNameKey] as? String == "decor-hedge-c\(RoadLinks.arms.first { $0.dx == -1 }!.bit)")
}

@MainActor
@Test("a held piece shows in a town without decorations, and a building takes its place again")
func theGhostWithoutALayer() throws {
    let town = Town(meadow())
    var held = IsoWorldScene.GhostState(item: .decoration(.fountain), tile: spot(8, 8), valid: true)
    town.scene.ghostProvider = { held }
    town.draw()
    let ghost = try #require(town.scene.ghostNode)
    #expect(ghost.userData?[IsoWorldScene.textureNameKey] as? String == "decor-fountain-operational-0")

    held = .init(kind: .house, tile: spot(8, 8), valid: true)
    town.draw()
    #expect(ghost.userData?[IsoWorldScene.textureNameKey] == nil)
}

@MainActor
@Test("a dragged row shows every piece, see-through and joined, and goes when the drag does")
func aRowShowsItsPieces() throws {
    let town = Town(meadow())
    let row = [spot(8, 8), spot(9, 8), spot(10, 8)]
    var held: IsoWorldScene.GhostState? = .init(item: .decoration(.hedge), tile: row[0], valid: true, row: row)
    town.scene.ghostProvider = { held }
    town.draw()

    #expect(Set(town.scene.rowGhostNodes.keys) == Set(row))
    let middle = try #require(town.scene.rowGhostNodes[row[1]])
    #expect(middle.alpha < 1)
    #expect(middle.parent === town.scene)
    let arms = RoadLinks.arms.filter { $0.dy == 0 }.reduce(0) { $0 | $1.bit }
    #expect(middle.userData?[IsoWorldScene.textureNameKey] as? String == "decor-hedge-c\(arms)")
    #expect(town.scene.ghostNode == nil)

    held = nil
    town.draw()
    #expect(town.scene.rowGhostNodes.isEmpty)
    #expect(middle.parent == nil)
}

/// A town of `culture` with one of each kind that differs, and two that don't.
private func street(of culture: Culture) -> World {
    var world = meadow()
    world.culture = culture
    world.send(
        .decorate(.tree, at: [spot(5, 5)]), .decorate(.hedge, at: [spot(7, 5)]), .decorate(.lamp, at: [spot(9, 5)]),
        .decorate(.statue, at: [spot(11, 5)]), .decorate(.fountain, at: [spot(5, 9)]), .decorate(.bench, at: [spot(9, 9)])
    )
    return world
}

private let culturedTiles = [spot(5, 5), spot(9, 5), spot(11, 5), spot(5, 9)]

@MainActor
@Test("scenario: An East Asian avenue", arguments: [Culture.mediterranean, .eastAsian, .middleEastern])
func decorationsFollowTheCulture(culture: Culture) {
    let town = Town(street(of: culture))
    let look = culture.rawValue
    #expect(town.names(at: spot(5, 5)).allSatisfy { $0.hasPrefix("decor-tree-\(look)") })
    #expect(town.names(at: spot(9, 5)) == ["decor-lamp-\(look)"])
    #expect(town.names(at: spot(11, 5)) == ["decor-statue-\(look)"])
    #expect(town.names(at: spot(5, 9)) == ["decor-fountain-\(look)-operational-0"])
    #expect(town.names(at: spot(7, 5)) == ["decor-hedge-c0"])
    #expect(town.names(at: spot(9, 9)) == ["decor-bench-s"])
    #expect(town.pieces(at: spot(5, 9)).first?.action(forKey: BuildingMotion.key) != nil)
    let light = town.pieces(at: spot(9, 5)).first?.children.first
    #expect(light.map(town.name) == "decor-lamp-light-\(look)")
}

@MainActor
@Test("a culture's pieces freeze to their own winter pictures")
func cultureWinterTwins() {
    let town = Town(inWinter(street(of: .eastAsian)))
    let names = culturedTiles.flatMap { town.names(at: $0) }
    #expect(names.allSatisfy { $0.contains("-east-asian") && $0.hasSuffix("-winter") })
    #expect(town.names(at: spot(5, 9)) == ["decor-fountain-east-asian-winter"])
}

@MainActor
@Test("where a culture's art is missing, the northern piece stands")
func theNorthernPieceFillsIn() {
    let town = Town(meadow())
    town.scene.hasSprite = { !$0.contains("-middle-eastern") }
    town.show(street(of: .middleEastern))
    #expect(town.names(at: spot(9, 5)) == ["decor-lamp"])
    #expect(town.names(at: spot(5, 9)) == ["decor-fountain-operational-0"])
}

@MainActor
@Test("the held piece is the culture's own")
func theGhostFollowsTheCulture() throws {
    var world = meadow()
    world.culture = .mediterranean
    let town = Town(world)
    town.scene.ghostProvider = { .init(item: .decoration(.statue), tile: spot(8, 8), valid: true) }
    town.draw()
    let ghost = try #require(town.scene.ghostNode)
    #expect(ghost.userData?[IsoWorldScene.textureNameKey] as? String == "decor-statue-mediterranean")
}

@MainActor
@Test("a saved town loads with its culture's pieces")
func aSavedTownKeepsItsCulture() throws {
    let saved = try JSONEncoder().encode(street(of: .middleEastern))
    let town = try Town(JSONDecoder().decode(World.self, from: saved))
    #expect(town.names(at: spot(11, 5)) == ["decor-statue-middle-eastern"])
}

@Test("the culture's pictures are in the decoration atlases, filtered as renders")
func cultureArtIsKnown() {
    for name in ["decor-tree-east-asian-v2", "decor-fountain-middle-eastern-operational-3", "decor-lamp-light-mediterranean"] {
        #expect(SpriteAtlasRouting.atlasName(for: name) == DecorArt.atlasName)
        #expect(TextureFiltering.mode(for: name) == .linear, "\(name)")
    }
    #expect(DecorArt.winterName(for: "decor-lamp-light-mediterranean") == nil)
}
