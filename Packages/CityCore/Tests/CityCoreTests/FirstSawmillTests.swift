import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/first-sawmill-without-plank
// (buildings-and-construction / The player's first sawmill needs no plank).

private let first = TileCoordinate(x: 10, y: 10)
private let second = TileCoordinate(x: 20, y: 10)
private let full: [Good: Int] = [.wood: 4, .planks: 1]
private let waived: [Good: Int] = [.wood: 4]

/// A grass island with one warehouse, where materials come from stores only.
private struct Town {
    var world: World
    let store: EntityID

    init(wood: Int = 0, planks: Int = 0) {
        world = SignatureFixture.grass()
        world.testMaterialCredits = [:]
        store = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 0, y: 0), in: &world)
        stock(wood: wood, planks: planks)
    }

    mutating func stock(wood: Int = 0, planks: Int = 0) {
        world.stockpiles[store]?.deposit(.wood, amount: wood)
        world.stockpiles[store]?.deposit(.planks, amount: planks)
    }

    /// A wood producer, so a sawmill may be placed before the wood is there.
    mutating func addLumberjack() {
        SignatureFixture.inject(.lumberjackHut, at: TileCoordinate(x: 30, y: 20), in: &world)
    }

    var wood: Int {
        world.stockpiles[store]?.quantity(of: .wood) ?? 0
    }

    var planks: Int {
        world.stockpiles[store]?.quantity(of: .planks) ?? 0
    }

    @discardableResult
    mutating func placeSawmill(at anchor: TileCoordinate) -> Building? {
        world.enqueue(.beginUndoStep)
        world.enqueue(.place(.sawmill, at: anchor))
        world.tick()
        return sawmill(at: anchor)
    }

    func sawmill(at anchor: TileCoordinate) -> Building? {
        world.occupiedTiles[anchor].flatMap { world.buildings[$0] }
    }

    mutating func run(_ ticks: Int) {
        for _ in 0 ..< ticks {
            world.tick()
        }
    }
}

@Test("scenario: a town without a plank gets its sawmill")
func scenarioATownWithoutAPlankGetsItsSawmill() {
    var town = Town(wood: 4)
    #expect(town.world.canPlace(.sawmill, at: first) == .allowed)

    let sawmill = town.placeSawmill(at: first)

    #expect(sawmill?.constructionState == .actively)
    #expect(town.wood == 0)
}

@Test("scenario: planks in store stay there")
func scenarioPlanksInStoreStayThere() {
    var town = Town(wood: 4, planks: 2)
    town.placeSawmill(at: first)
    #expect(town.planks == 2)
}

@Test("scenario: the second sawmill needs its plank")
func scenarioTheSecondSawmillNeedsItsPlank() {
    var town = Town(wood: 4)
    town.placeSawmill(at: first)
    town.stock(wood: 4)

    #expect(town.world.canPlace(.sawmill, at: second) == .rejected(.insufficientMaterials([.planks: 1])))
}

@Test("scenario: a sawmill under construction counts")
func scenarioASawmillUnderConstructionCounts() {
    var town = Town()
    town.addLumberjack()
    #expect(town.world.materialCost(of: .sawmill, for: .player) == waived)

    let sawmill = town.placeSawmill(at: first)

    #expect(sawmill?.isWaitingForMaterials == true)
    #expect(town.world.materialCost(of: .sawmill, for: .player) == full)
}

@Test("scenario: two placements in one tick")
func scenarioTwoPlacementsInOneTick() {
    var town = Town(wood: 8, planks: 1)
    town.world.enqueue(.place(.sawmill, at: first))
    town.world.enqueue(.place(.sawmill, at: second))
    town.world.tick()

    #expect(town.sawmill(at: first)?.materialCost == waived)
    #expect(town.sawmill(at: second)?.materialCost == full)
    #expect(town.planks == 0)
}

@Test("scenario: a second sawmill does not change the first")
func scenarioASecondSawmillDoesNotChangeTheFirst() {
    var town = Town()
    town.addLumberjack()
    town.placeSawmill(at: first)
    // A working sawmill with planks to give, joined to the waiting one by road.
    let worker = SignatureFixture.inject(.sawmill, at: second, in: &town.world)
    town.world.stockpiles[worker]?.deposit(.planks, amount: 4)
    for x in first.x ... second.x {
        let tile = TileCoordinate(x: x, y: first.y + 2)
        SignatureFixture.inject(.road, at: tile, in: &town.world)
        town.world.roadGraph.addRoad(at: tile)
    }
    town.stock(planks: 2)
    town.run(20)
    #expect(town.sawmill(at: first)?.materialsDelivered[.planks] == nil)
    #expect(town.planks >= 2)

    town.stock(wood: 4)
    town.run(2)

    #expect(town.sawmill(at: first)?.constructionState == .actively)
    #expect(town.sawmill(at: first)?.materialsDelivered[.planks] == nil)
}

@Test("scenario: a save made while the first sawmill waits")
func scenarioASaveMadeWhileTheFirstSawmillWaits() throws {
    var town = Town()
    town.addLumberjack()
    town.placeSawmill(at: first)

    town.world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(town.world))
    town.world.testMaterialCredits = [:]
    town.stock(wood: 4)
    town.run(2)

    #expect(town.sawmill(at: first)?.constructionState == .actively)
    #expect(town.sawmill(at: first)?.materialCost == waived)
}

@Test("scenario: a burnt sawmill does not count")
func scenarioABurntSawmillDoesNotCount() {
    var town = Town()
    let ruin = SignatureFixture.inject(.sawmill, at: first, in: &town.world)
    town.world.buildings[ruin] = Building(id: ruin, kind: .ruins, anchor: first, state: .operational, ruinOf: .sawmill)

    #expect(town.world.materialCost(of: .sawmill, for: .player) == waived)
}

private func json(_ building: Building) throws -> [String: Any] {
    let data = try JSONEncoder().encode(building)
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func building(from json: [String: Any]) throws -> Building {
    try JSONDecoder().decode(Building.self, from: JSONSerialization.data(withJSONObject: json))
}

@Test("scenario: an older save")
func scenarioAnOlderSave() throws {
    var town = Town(wood: 8, planks: 1)
    town.placeSawmill(at: first)
    town.placeSawmill(at: second)
    let older = try json(#require(town.sawmill(at: second)))
    #expect(older["waivedMaterials"] == nil)

    let loaded = try building(from: older)

    #expect(loaded.materialCost == full)
    #expect(try json(loaded)["waivedMaterials"] == nil)
}

@Test("scenario: an older app")
func scenarioAnOlderApp() throws {
    var town = Town()
    town.addLumberjack()
    town.placeSawmill(at: first)
    var saved = try json(#require(town.sawmill(at: first)))
    #expect(saved["waivedMaterials"] != nil)

    // A key the reader does not know is no error.
    saved["aKeyFromALaterVersion"] = 1
    #expect(try building(from: saved).materialCost == waived)

    // Without knowledge of the waiver the sawmill needs its plank.
    saved["waivedMaterials"] = nil
    var older = try building(from: saved)
    older.materialsDelivered = waived
    #expect(!older.hasAllMaterials)
}

@Test("scenario: demolishing a first sawmill returns nothing")
func scenarioDemolishingAFirstSawmillReturnsNothing() {
    var town = Town(wood: 4)
    town.placeSawmill(at: first)

    town.world.enqueue(.demolish(at: first))
    town.world.tick()

    #expect(town.sawmill(at: first) == nil)
    #expect(town.wood == 0)
    #expect(town.planks == 0)
    #expect(town.world.materialCost(of: .sawmill, for: .player) == waived)
}

@Test("scenario: undo returns what the stores gave a first sawmill")
func scenarioUndoReturnsWhatTheStoresGaveAFirstSawmill() throws {
    var town = Town(wood: 4, planks: 2)
    town.placeSawmill(at: first)

    let step = try #require(town.world.undoOffer?.step)
    town.world.enqueue(.undoPlacement(step: step))
    town.world.tick()

    #expect(town.sawmill(at: first) == nil)
    #expect(town.wood == 4)
    #expect(town.planks == 2)
}

@Test("scenario: the statistics count what a first sawmill used")
func scenarioTheStatisticsCountWhatAFirstSawmillUsed() throws {
    var town = Town(wood: 4)
    town.placeSawmill(at: first)
    town.run(Int(BuildingCatalog.spec(for: .sawmill).buildDurationTicks))
    #expect(town.sawmill(at: first)?.state == .operational)
    #expect(town.world.statistics.current.goods[.wood]?.usedByConstruction == 4)
    #expect(town.world.statistics.current.goods[.planks]?.usedByConstruction ?? 0 == 0)

    let step = try #require(town.world.undoOffer?.step)
    town.world.enqueue(.undoPlacement(step: step))
    town.world.tick()

    #expect(town.sawmill(at: first) == nil)
    #expect(town.world.statistics.current.goods[.wood]?.usedByConstruction == 0)
}
