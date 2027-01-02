import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// openspec/changes/add-decorations, spec rendering-2_5d / The town enjoys its decorations.

private func spot(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

private let noon: UInt64 = 180
private let midnight: UInt64 = 780
private let fountain = spot(10, 10)

/// Where the houses of `town` go, nine to a row, each row below a road.
private let plots = [5, 8, 17].flatMap { y in (0 ..< 9).map { spot(2 + $0 * 3, y) } }
private let roads = [4, 7, 16].flatMap { y in (2 ... 27).map { spot($0, y) } }

/// A meadow with houses of `residents` along roads, and the pieces.
private func town(
    residents: [UInt32], tick: UInt64 = noon, zoom: Double = 1, road: [TileCoordinate] = roads,
    pieces: [(DecorationKind, [TileCoordinate])] = [(.fountain, [fountain])]
) -> WorldSnapshot {
    var world = World.fixtureWithTerrain(width: 30, height: 30, fill: .grass, seed: 1)
    world.economy.balance = 100_000
    for tile in road {
        world.enqueue(.place(.road, at: tile))
        _ = world.tick()
    }
    for index in residents.indices {
        world.enqueue(.place(.house, at: plots[index]))
        _ = world.tick()
    }
    for (kind, tiles) in pieces {
        world.enqueue(.decorate(kind, at: tiles))
    }
    for _ in 0 ..< 30 {
        _ = world.tick()
    }
    for (index, count) in residents.enumerated() {
        var population = HousePopulation()
        population.population = count
        if let house = world.occupiedTiles[plots[index]] {
            world.populations[house] = population
        }
    }
    var snapshot = world.snapshot()
    snapshot.tickCount = tick
    snapshot.camera = Camera(centerX: 10, centerY: 10, zoom: zoom)
    return snapshot
}

private func crowd(_ snapshot: WorldSnapshot, reduceMotion: Bool = false) -> [DecorCrowdPlanner.Figure] {
    DecorCrowdPlanner.figures(in: snapshot, xRange: 0 ... 29, yRange: 0 ... 29, reduceMotion: reduceMotion)
}

@Test("scenario: a fountain in a busy town")
func aFountainInABusyTown() {
    let snapshot = town(residents: [6, 6, 6, 6])
    for tick in stride(from: noon, to: noon + 300, by: 7) {
        var later = snapshot
        later.tickCount = tick
        let figures = crowd(later)
        #expect(figures.count == 4)
        #expect(Set(figures.map { "\($0.col),\($0.row)" }).count == 4, "tick \(tick)")
        // Around the basin, inside the fountain's own four tiles.
        #expect(figures.allSatisfy { (9.5 ... 11.5).contains($0.col) && (9.5 ... 11.5).contains($0.row) })
    }
}

@Test("a house sends one person at most, and none when only one is out walking")
func oneFromAHouse() {
    #expect(crowd(town(residents: [30])).count == 1)
    #expect(crowd(town(residents: [30, 30])).count == 2)
    #expect(crowd(town(residents: [3, 3, 3, 3, 3, 3])).isEmpty)
}

@Test("a fountain stands alone without residents, and when the map is far out")
func nobodyAtTheFountain() {
    #expect(crowd(town(residents: [])).isEmpty)
    #expect(crowd(town(residents: [9], zoom: 0.4)).isEmpty)
}

@Test("scenario: night")
func nobodyAtNight() {
    let pieces: [(DecorationKind, [TileCoordinate])] = [(.fountain, [fountain]), (.bench, [bench])]
    let day = town(residents: [9, 9], pieces: pieces)
    #expect(Set(crowd(day).map(\.anchor)) == [fountain, bench], "the control: by day both are used")
    #expect(crowd(town(residents: [9, 9], tick: midnight, pieces: pieces)).isEmpty)
}

@Test("scenario: one from each house")
func oneFromEachHouse() {
    let snapshot = town(residents: [30])
    #expect(crowd(snapshot).count == 1)
    #expect(StrollerPlanner.strollers(in: snapshot).count == 2)
}

@Test("with Reduce Motion nobody moves")
func reducedMotionStandsStill() {
    var later = town(residents: [9])
    let first = crowd(later, reduceMotion: true)
    later.tickCount += 97
    #expect(crowd(later, reduceMotion: true) == first)
    #expect(first.allSatisfy { !$0.walking })
}

/// Where `figure` is in tiles from the fountain's far corner.
private func offset(_ figure: DecorCrowdPlanner.Figure) -> (u: Double, v: Double) {
    (figure.col - Double(fountain.x) + 0.5, figure.row - Double(fountain.y) + 0.5)
}

private func apart(_ one: (u: Double, v: Double), _ other: (u: Double, v: Double)) -> Double {
    ((one.u - other.u) * (one.u - other.u) + (one.v - other.v) * (one.v - other.v)).squareRoot()
}

@Test("people stand only in the middle of a side, and pass no pot, basin or far corner", arguments: 1 ... 4)
func theyKeepClear(people: Int) {
    var snapshot = town(residents: Array(repeating: 6, count: people))
    let sides = [(u: 0.15, v: 1.0), (u: 1, v: 1.85), (u: 1.85, v: 1), (u: 1, v: 0.15)]
    let pots = [(u: 0.25, v: 0.25), (u: 1.75, v: 0.25), (u: 1.75, v: 1.75), (u: 0.25, v: 1.75)]
    var walked = false
    for tick in noon ..< noon + 300 {
        snapshot.tickCount = tick
        let figures = crowd(snapshot)
        #expect(figures.count == people)
        let places = figures.map(offset)
        for (figure, place) in zip(figures, places) {
            walked = walked || figure.walking
            if !figure.walking {
                #expect(sides.contains { apart($0, place) < 0.001 }, "tick \(tick) stands at \(place)")
            }
            #expect(pots.allSatisfy { apart($0, place) > 0.24 }, "tick \(tick) in a pot at \(place)")
            #expect(apart((u: 1, v: 1), place) > 0.82, "tick \(tick) in the basin at \(place)")
            #expect(place.u + place.v > 1.1, "tick \(tick) at the far corner")
        }
        for (index, place) in places.enumerated() {
            #expect(places.dropFirst(index + 1).allSatisfy { apart($0, place) > 0.5 }, "tick \(tick) two share a place")
        }
    }
    // With all four places taken there is nowhere to step to.
    #expect(walked == (people < 4))
}

@Test("no more than 24 people stand on screen")
func atMostTwentyFour() {
    let fountains = stride(from: 6, to: 22, by: 2).flatMap { x in [spot(x, 11), spot(x, 13)] }
    let snapshot = town(residents: Array(repeating: 6, count: 27), pieces: [(.fountain, fountains)])
    #expect(crowd(snapshot).count == 24)
}

@Test("whoever stands at a fountain is not out walking as well")
func noExtraFigures() {
    let quiet = town(residents: [9, 9, 9], pieces: [])
    let busy = town(residents: [9, 9, 9])
    #expect(StrollerPlanner.strollers(in: quiet).count == 9)
    #expect(crowd(busy).count == 3)
    #expect(StrollerPlanner.strollers(in: busy).count == 6)
    // Nobody is drawn at the fountain from far out, so everybody walks.
    #expect(StrollerPlanner.strollers(in: town(residents: [9, 9, 9], zoom: 0.4)).count == 9)
}

@Test("scenario: across the square")
func strollersUsePaving() throws {
    let lamp = spot(4, 9)
    let snapshot = town(
        residents: [9], road: [spot(3, 4), spot(4, 4)],
        pieces: [(.paving, (5 ... 10).map { spot(4, $0) }), (.lamp, [lamp])]
    )
    let house = try #require(snapshot.occupiedTiles[plots[0]])
    let ways = StrollerPlanner.ways(in: snapshot)
    #expect(ways.contains(spot(4, 6)))
    #expect(!ways.contains(lamp))
    let route = try StrollerPlanner.nearbyRoads(of: #require(snapshot.buildings[house]), in: ways)
    #expect(route.contains { snapshot.decorations?.paving(at: $0) != nil })
}

@MainActor
@Test("the scene shows the people at the fountain, and takes them away with it")
func theSceneShowsThem() {
    var snapshot = town(residents: [9, 9])
    let source = FixedSnapshotSource(snapshot)
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1400, height: 1000)
    scene.hasSprite = { _ in true }
    scene.dataSource = source
    scene.update(1)
    #expect(scene.decorFigures.count == 2)
    #expect(scene.decorFigures.values.allSatisfy { $0.node.parent === scene })

    snapshot.tickCount = midnight
    source.snapshot = snapshot
    scene.update(2)
    #expect(scene.decorFigures.isEmpty)
}

private let bench = spot(8, 10)

@Test("a bench takes two, who sit inside its arms and stay")
func twoOnABench() {
    var snapshot = town(residents: [30, 30, 30], pieces: [(.bench, [bench])])
    let first = crowd(snapshot)
    #expect(first.count == 2)
    #expect(first.allSatisfy { $0.seated && !$0.walking && $0.inFront })
    // It faces +y unless told otherwise, so they sit side by side along x.
    #expect(Set(first.map { $0.col - Double(bench.x) }) == [-0.125, 0.125])
    #expect(first.allSatisfy { $0.facing == SpriteAtlas.WalkerFacing(stepX: 0, stepY: 1) })
    snapshot.tickCount += 211
    #expect(crowd(snapshot) == first)

    let east = DecorCrowdPlanner.figures(
        in: snapshot, xRange: 0 ... 29, yRange: 0 ... 29, reduceMotion: false, facingEast: [bench]
    )
    #expect(Set(east.map { $0.row - Double(bench.y) }) == [-0.125, 0.125])
    #expect(east.allSatisfy { $0.facing == SpriteAtlas.WalkerFacing(stepX: 1, stepY: 0) })
}

@Test("scenario: nobody lives near")
func anEmptyBench() {
    #expect(crowd(town(residents: [], pieces: [(.bench, [bench])])).isEmpty)
}

@Test("when there are fewer people than places, each piece gets one in turn")
func oneEachInTurn() {
    let snapshot = town(residents: [9, 9], pieces: [(.fountain, [fountain]), (.bench, [bench])])
    #expect(Set(crowd(snapshot).map(\.anchor)) == [fountain, bench])
    #expect(StrollerPlanner.strollers(in: snapshot).count == 4)
}

@Test("the four residents' seated sprites are known, filtered and in the kit")
func seatedSprites() {
    let names = SpriteAtlas.WalkerLook.allCases.flatMap { look in
        [false, true].map { DecorCrowdPlanner.seatedSprite(look: look, east: $0) }
    }
    #expect(Set(names) == ["walker-sit-sw-0", "walker-sit-se-0", "walker-sit-woman-sw-0", "walker-sit-woman-se-0"])
    for name in names {
        #expect(SpriteAtlasRouting.atlasName(for: name) == SpriteAtlasRouting.kitAtlasName)
        #expect(TextureFiltering.mode(for: name) == .linear)
        #expect(SpriteAtlas.catalogSpriteNames.contains(name))
    }
}

@MainActor
@Test("the scene seats them over the bench, facing its way")
func theSceneSeatsThem() {
    // A road east of the bench, so it faces +x.
    let snapshot = town(residents: [30, 30], road: roads + [spot(9, 10)], pieces: [(.bench, [bench])])
    let source = FixedSnapshotSource(snapshot)
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1400, height: 1000)
    scene.hasSprite = { _ in true }
    scene.dataSource = source
    scene.update(1)
    let seat = scene.decor.nodes.first { $0.key.kind == .bench }
    #expect(seat?.key.picture == "decor-bench-e")
    #expect(scene.decorFigures.count == 2)
    for figure in scene.decorFigures.values {
        #expect(figure.pose.seated)
        // A node with no size shows nothing.
        #expect(figure.node.size.width > 0 && figure.node.size.height > 0)
        #expect(figure.pose.facing == SpriteAtlas.WalkerFacing(stepX: 1, stepY: 0))
        #expect(figure.node.zPosition > (seat?.value.zPosition ?? .infinity))
    }
}
