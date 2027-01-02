import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/let-a-wood-last: goods-and-production and
// forestry.

private let hutAnchor = TileCoordinate(x: 6, y: 4)

/// A lumberjack with `trees` trees in the first open tiles of its reach, on a
/// grass map. Nobody carries its wood off, so the tests empty its store.
private struct Camp {
    var world = World.fixtureWithTerrain(width: 16, height: 12, fill: .grass, seed: 1)
    let hut: EntityID

    init(trees: Int, calendar: Bool = false) {
        world.calendar = CalendarState(startYear: 1200, isActive: calendar)
        var grown = 0
        for y in 2 ... 7 {
            for x in 4 ... 9 where grown < trees && !(6 ... 7 ~= x && 4 ... 5 ~= y) {
                world.terrainGrid[y * world.mapWidth + x] = .forest
                grown += 1
            }
        }
        hut = Self.stand(.lumberjackHut, at: hutAnchor, in: &world)
    }

    static func stand(_ kind: BuildingKind, at anchor: TileCoordinate, in world: inout World) -> EntityID {
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw &+= 1
        world.buildings[id] = Building(id: id, kind: kind, anchor: anchor, state: .operational)
        for tile in BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor) {
            world.occupiedTiles[tile] = id
        }
        world.stockpiles[id] = World.newStockpile(for: kind)
        return id
    }

    /// A forester touching the lumberjack's east side.
    mutating func addForester() {
        _ = Self.stand(.forester, at: TileCoordinate(x: 8, y: 4), in: &world)
    }

    var treesInReach: Int {
        world.catchmentCount(kind: .lumberjackHut, anchor: hutAnchor, owner: .player)
    }

    /// One tick, the store emptied after it: the wood the tick added.
    mutating func tick() -> Int {
        world.tick()
        let wood = world.stockpiles[hut]?.quantity(of: .wood) ?? 0
        world.stockpiles[hut] = World.newStockpile(for: .lumberjackHut)
        return wood
    }
}

@Test("scenario: eleven trees last a lone lumberjack a minute")
func scenarioElevenTreesLastALoneLumberjackAMinute() {
    var camp = Camp(trees: 11)
    var wood = 0
    var fewest = camp.treesInReach
    for _ in 0 ..< 650 {
        wood += camp.tick()
        fewest = min(fewest, camp.treesInReach)
    }
    #expect(fewest > 0)
    for _ in 0 ..< 200 {
        wood += camp.tick()
    }
    #expect(camp.treesInReach == 0)
    #expect(wood == 22)
}

@Test("scenario: one forester keeps one lumberjack supplied all year")
func scenarioOneForesterKeepsOneLumberjackSuppliedAllYear() {
    var camp = Camp(trees: 9, calendar: true)
    camp.addForester()
    let season = Int(CalendarState.ticksPerSeason)
    for index in 0 ..< 16 {
        var wood = 0
        var fewest = camp.treesInReach
        for _ in 0 ..< season {
            wood += camp.tick()
            fewest = min(fewest, camp.treesInReach)
        }
        #expect(fewest >= (index < 4 ? 1 : 6), "season \(index)")
        #expect(wood >= 18, "season \(index)")
    }
}

@Test("scenario: a late forester still catches up")
func scenarioALateForesterStillCatchesUp() {
    var camp = Camp(trees: 9)
    for _ in 0 ..< 420 {
        _ = camp.tick()
    }
    #expect(camp.treesInReach == 2)
    camp.addForester()
    var fewest = camp.treesInReach
    var most = 0
    for _ in 0 ..< 1200 {
        _ = camp.tick()
        fewest = min(fewest, camp.treesInReach)
        most = max(most, camp.treesInReach)
    }
    #expect(fewest > 0)
    #expect(most >= 6, "\(most)")
}

private struct YearFromWinter {
    let left: Int
    let fewest: Int
    let most: Int
}

/// The year after a forester comes on the first day of winter to a lumberjack
/// that has worked alone for `alone` ticks: the trees it found, and the fewest
/// and the most there were afterwards.
private func yearFromWinter(alone: Int) -> YearFromWinter {
    var camp = Camp(trees: 9, calendar: true)
    camp.world.tickCount = UInt64(3 * Int(CalendarState.ticksPerSeason) - alone)
    for _ in 0 ..< alone {
        _ = camp.tick()
    }
    let left = camp.treesInReach
    camp.addForester()
    var fewest = left
    var most = 0
    for _ in 0 ..< 4 * Int(CalendarState.ticksPerSeason) {
        _ = camp.tick()
        fewest = min(fewest, camp.treesInReach)
        most = max(most, camp.treesInReach)
    }
    return YearFromWinter(left: left, fewest: fewest, most: most)
}

@Test("scenario: a forester that comes in winter holds a wood of 5 trees")
func scenarioAForesterThatComesInWinterHoldsAWoodOf5Trees() {
    let year = yearFromWinter(alone: 240)
    #expect(year.left == 5)
    #expect(year.fewest > 0)
    #expect(year.most >= 6, "\(year.most)")
}

@Test("scenario: a wood with fewer trees recovers after winter")
func scenarioAWoodWithFewerTreesRecoversAfterWinter() {
    let year = yearFromWinter(alone: 420)
    #expect(year.left == 2)
    #expect(year.fewest == 0)
    #expect(year.most >= 6, "\(year.most)")
}

@Test("scenario: a lumberjack with room for one wood waits")
func scenarioALumberjackWithRoomForOneWoodWaits() {
    var camp = Camp(trees: 9)
    camp.world.stockpiles[camp.hut]?.deposit(.wood, amount: 15)
    for _ in 0 ..< 200 {
        camp.world.tick()
    }
    #expect(camp.world.stockpiles[camp.hut]?.quantity(of: .wood) == 15)
    #expect(camp.treesInReach == 9)
    #expect(camp.world.productions[camp.hut]?.isStalled == true)
}

@Test("scenario: a lumberjack with room for one wood says its store is full")
func scenarioALumberjackWithRoomForOneWoodSaysItsStoreIsFull() {
    var camp = Camp(trees: 9)
    camp.world.testMaterialCredits = [:]
    _ = Camp.stand(.warehouse, at: TileCoordinate(x: 10, y: 7), in: &camp.world)
    for x in 6 ... 12 {
        camp.world.enqueue(.place(.road, at: TileCoordinate(x: x, y: 6)))
    }
    camp.world.tick()
    camp.world.stockpiles[camp.hut] = World.newStockpile(for: .lumberjackHut)
    camp.world.stockpiles[camp.hut]?.deposit(.wood, amount: 15)
    #expect(camp.world.buildingIssues()[camp.hut] == .outputStuck(.wood))
}

@Test("scenario: a town saved in mid-cycle goes on")
func scenarioATownSavedInMidCycleGoesOn() throws {
    var camp = Camp(trees: 9)
    for _ in 0 ..< 20 {
        camp.world.tick()
    }
    camp.world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(camp.world))
    #expect(camp.treesInReach == 9)
    #expect(camp.world.productions[camp.hut]?.ticksThisCycle == 20)
    var wood = 0
    for _ in 0 ..< 39 {
        wood += camp.tick()
    }
    #expect(wood == 0)
    #expect(camp.tick() == 2)
}
