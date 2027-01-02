import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/add-placement-undo
// (buildings-and-construction / Undoing the last placement).

private let plot = TileCoordinate(x: 10, y: 10)
private let otherPlot = TileCoordinate(x: 20, y: 10)
private let road = (0 ..< 3).map { TileCoordinate(x: 10 + $0, y: 20) }

/// A grass town with $1,000 and one warehouse holding `planks`, where
/// materials come from stores only.
private func town(planks: Int = 10) -> (world: World, store: EntityID) {
    var world = SignatureFixture.grass()
    world.testMaterialCredits = [:]
    world.economy.balance = 1000
    let store = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 0, y: 0), in: &world)
    _ = world.stockpiles[store]?.deposit(.planks, amount: planks)
    return (world, store)
}

private func place(_ kind: BuildingKind, at tile: TileCoordinate, in world: inout World) {
    world.enqueue(.beginUndoStep)
    world.enqueue(.place(kind, at: tile))
    world.tick()
}

private func undo(_ step: UInt32?, in world: inout World) {
    guard let step else { return }
    world.enqueue(.undoPlacement(step: step))
    world.tick()
}

private func building(at tile: TileCoordinate, in world: World) -> EntityID? {
    world.occupiedTiles[tile]
}

private func planks(in store: EntityID, of world: World) -> Int {
    world.stockpiles[store]?.quantity(of: .planks) ?? 0
}

/// Trees beside `plot`, so a lumberjack there has something to fell.
private func plantTrees(in world: inout World) {
    for x in 12 ..< 16 {
        world.terrainGrid[plot.y * world.mapWidth + x] = .forest
    }
}

@Test("scenario: undo takes a building back in full")
func scenarioUndoTakesABuildingBackInFull() {
    var (world, store) = town()
    place(.house, at: plot, in: &world)
    #expect(world.economy.balance == 950)
    #expect(planks(in: store, of: world) == 6)

    undo(world.undoOffer?.step, in: &world)

    #expect(world.economy.balance == 1000)
    #expect(planks(in: store, of: world) == 10)
    #expect(building(at: plot, in: world) == nil)
    #expect(world.buildings.count == 1)
    #expect(world.undoOffer == nil)
}

@Test("scenario: the offer says what an undo gives back")
func scenarioTheOfferSaysWhatAnUndoGivesBack() {
    var (world, store) = town()
    place(.house, at: plot, in: &world)
    #expect(world.undoOffer?.refund == 50)
    #expect(world.undoOffer?.placements.map(\.kind) == [.house])
    #expect(world.undoOffer?.placements.first?.materials == [store: [.planks: 4]])
}

@Test("scenario: undo takes a whole road stretch")
func scenarioUndoTakesAWholeRoadStretch() {
    var (world, _) = town()
    world.enqueue(.beginUndoStep)
    for tile in road {
        world.enqueue(.place(.road, at: tile))
        world.tick()
    }
    #expect(world.economy.balance == 985)
    #expect(world.undoOffer?.placements.count == 3)

    undo(world.undoOffer?.step, in: &world)

    #expect(world.economy.balance == 1000)
    #expect(road.allSatisfy { building(at: $0, in: world) == nil })
    #expect(road.allSatisfy { !world.roadGraph.isConnected($0) })
}

@Test("scenario: materials go back to the stores that gave them")
func scenarioMaterialsGoBackToTheStoresThatGaveThem() {
    var (world, near) = town(planks: 3)
    let far = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 30, y: 0), in: &world)
    _ = world.stockpiles[far]?.deposit(.planks, amount: 80)
    place(.house, at: plot, in: &world)
    #expect(planks(in: near, of: world) == 0)
    #expect(planks(in: far, of: world) == 79)
    // The far store fills up again before the undo.
    _ = world.stockpiles[far]?.deposit(.planks, amount: 1)

    undo(world.undoOffer?.step, in: &world)

    #expect(planks(in: near, of: world) == 3)
    #expect(planks(in: far, of: world) == 81)
}

@Test("scenario: a new placement moves the offer on")
func scenarioANewPlacementMovesTheOfferOn() {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    let first = world.undoOffer?.step
    place(.house, at: otherPlot, in: &world)

    undo(first, in: &world)

    #expect(building(at: plot, in: world) != nil)
    #expect(building(at: otherPlot, in: world) != nil)
    #expect(world.economy.balance == 900)
    #expect(world.undoOffer?.placements.map(\.anchor) == [otherPlot])
}

@Test("scenario: something built outside a step ends the offer")
func scenarioSomethingBuiltOutsideAStepEndsTheOffer() {
    var (world, _) = town()
    place(.road, at: road[0], in: &world)
    place(.house, at: plot, in: &world)
    world.enqueue(.place(.house, at: otherPlot))
    world.tick()
    #expect(world.undoOffer == nil)
}

@Test("scenario: a refused placement keeps the offer")
func scenarioARefusedPlacementKeepsTheOffer() {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    let step = world.undoOffer?.step
    place(.house, at: plot, in: &world)
    #expect(world.undoOffer?.step == step)
}

@Test("scenario: a placement without a step offers nothing")
func scenarioAPlacementWithoutAStepOffersNothing() {
    var (world, _) = town()
    world.enqueue(.place(.house, at: plot))
    world.tick()
    #expect(building(at: plot, in: world) != nil)
    #expect(world.undoOffer == nil)
}

@Test("scenario: demolishing ends the offer")
func scenarioDemolishingEndsTheOffer() {
    var (world, store) = town()
    place(.house, at: plot, in: &world)
    let step = world.undoOffer?.step
    world.enqueue(.demolish(at: world.buildings[store]?.anchor ?? plot))
    world.tick()

    #expect(world.undoOffer == nil)
    undo(step, in: &world)
    #expect(building(at: plot, in: world) != nil)
}

@Test("scenario: a fire ends the offer")
func scenarioAFireEndsTheOffer() throws {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    let step = world.undoOffer?.step
    let house = try #require(building(at: plot, in: world))
    world.buildings[house]?.state = .burning
    let balance = world.economy.balance

    undo(step, in: &world)

    #expect(world.undoOffer == nil)
    #expect(world.economy.balance == balance)
    #expect(building(at: plot, in: world) != nil)
}

@Test("scenario: goods moving in or out ends the offer")
func scenarioGoodsMovingInOrOutEndsTheOffer() {
    var (world, _) = town()
    plantTrees(in: &world)
    place(.lumberjackHut, at: plot, in: &world)
    #expect(world.undoOffer != nil)
    // Its first wood comes one cycle after it is built.
    SignatureFixture.run(&world, ticks: WoodPace.hutBuild + WoodPace.hutCycle + 15)
    #expect(world.undoOffer == nil)
}

@Test("scenario: a delivery on its way ends the offer")
func scenarioADeliveryOnItsWayEndsTheOffer() throws {
    var (world, store) = town()
    _ = world.stockpiles[store]?.deposit(.wood, amount: 4)
    place(.granary, at: plot, in: &world)
    let step = world.undoOffer?.step
    let granary = try #require(building(at: plot, in: world))
    let carrier = EntityID(raw: 9000)
    world.carriers[carrier] = Carrier(
        id: carrier, path: road,
        mission: .deliver(good: .food, amount: 1, fromProducer: store, toWarehouse: granary)
    )

    undo(step, in: &world)

    #expect(building(at: plot, in: world) != nil)
    #expect(world.undoOffer == nil)
}

@Test("scenario: a house with residents can still be undone")
func scenarioAHouseWithResidentsCanStillBeUndone() throws {
    var (world, store) = town()
    place(.house, at: plot, in: &world)
    SignatureFixture.run(&world, ticks: 25)
    let house = try #require(building(at: plot, in: world))
    world.populations[house]?.population = 2

    undo(world.undoOffer?.step, in: &world)

    #expect(building(at: plot, in: world) == nil)
    #expect(world.populations[house] == nil)
    #expect(world.economy.balance == 1000)
    #expect(planks(in: store, of: world) == 10)
}

@Test("scenario: a house that has been supplied can not be undone")
func scenarioAHouseThatHasBeenSuppliedCanNotBeUndone() throws {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    SignatureFixture.run(&world, ticks: 25)
    let house = try #require(building(at: plot, in: world))
    _ = world.populations[house]?.addStock(.food, amount: 1)
    let step = world.undoOffer?.step

    undo(step, in: &world)

    #expect(building(at: plot, in: world) != nil)
}

@Test("scenario: a met goal ends the offer")
func scenarioAMetGoalEndsTheOffer() {
    var (world, _) = town()
    world.goals = [GoalState(goal: .buildings(.house, 1)), GoalState(goal: .treasury(1_000_000))]
    place(.house, at: plot, in: &world)
    let step = world.undoOffer?.step
    #expect(step != nil)
    SignatureFixture.run(&world, ticks: 40)
    #expect(world.goals[0].isMet)

    undo(step, in: &world)

    #expect(world.undoOffer == nil)
    #expect(building(at: plot, in: world) != nil)
}

@Test("scenario: the offer runs out")
func scenarioTheOfferRunsOut() {
    var (world, _) = town()
    place(.road, at: road[0], in: &world)
    SignatureFixture.run(&world, ticks: Int(UndoOffer.windowTicks) - 2)
    #expect(world.undoOffer != nil)
    SignatureFixture.run(&world, ticks: 1)
    #expect(world.undoOffer == nil)
}

@Test("scenario: an undone building used no materials")
func scenarioAnUndoneBuildingUsedNoMaterials() {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    SignatureFixture.run(&world, ticks: 25)
    #expect(world.statistics.current.goods[.planks]?.usedByConstruction == 4)

    undo(world.undoOffer?.step, in: &world)

    #expect(world.statistics.current.goods[.planks]?.usedByConstruction == 0)
}

@Test("scenario: the same commands undo the same way")
func scenarioTheSameCommandsUndoTheSameWay() {
    func play() -> World {
        var (world, _) = town()
        place(.house, at: plot, in: &world)
        undo(world.undoOffer?.step, in: &world)
        place(.road, at: road[0], in: &world)
        return world
    }
    #expect(play() == play())
}

@Test("a route sailing to a placement ends the offer")
func aRouteSailingToAPlacementEndsTheOffer() throws {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    let house = try #require(building(at: plot, in: world))
    let route = RouteID(raw: 8000)
    world.routes[route] = Route(id: route, waypoints: [.port(id: house)], manifest: [:], speed: .one, state: .paused)

    world.tick()

    #expect(world.undoOffer == nil)
}

@Test("a saved game holds no undo offer")
func aSavedGameHoldsNoUndoOffer() throws {
    var (world, _) = town()
    place(.house, at: plot, in: &world)

    let data = try JSONEncoder().encode(world)
    let loaded = try JSONDecoder().decode(World.self, from: data)

    #expect(world.undoOffer != nil)
    #expect(loaded.undoOffer == nil)
    let json = try #require(String(bytes: data, encoding: .utf8))
    #expect(!json.contains("undo"))
}

/// The house town with its undo queued, after `before` in the queue.
private func queuedUndo(after before: [Command] = []) -> World {
    var (world, _) = town()
    place(.house, at: plot, in: &world)
    guard let step = world.undoOffer?.step else { return world }
    for command in before {
        world.enqueue(command)
    }
    world.enqueue(.undoPlacement(step: step))
    return world
}

@Test("settling for a save does a queued undo")
func settlingForASaveDoesAQueuedUndo() {
    var world = queuedUndo()
    world.enqueue(.beginUndoStep)

    let settled = world.settledForSave()

    #expect(building(at: plot, in: settled) == nil)
    #expect(settled.economy.balance == 1000)
    #expect(settled.pendingCommands.isEmpty)
    #expect(settled.undoOffer == nil)
}

@Test("settling for a save drops an undo behind another command of the player's")
func settlingForASaveDropsAnUndoBehindAnotherCommand() {
    let other = Command.place(.road, at: road[0])

    let settled = queuedUndo(after: [other]).settledForSave()

    #expect(building(at: plot, in: settled) != nil)
    #expect(settled.economy.balance == 950)
    #expect(settled.pendingCommands == [other])
}

@Test("settling for a save does an undo behind a rival's turn")
func settlingForASaveDoesAnUndoBehindARivalsTurn() {
    let rival = Command.rivalMarketBuy(RivalID(1), .wood, 1)

    let settled = queuedUndo(after: [rival]).settledForSave()

    #expect(building(at: plot, in: settled) == nil)
    #expect(settled.pendingCommands == [rival])
}

@Test("settling for a save undoes nothing once the game is over")
func settlingForASaveUndoesNothingOnceTheGameIsOver() {
    var world = queuedUndo()
    world.economy.gameOver = true

    let settled = world.settledForSave()

    #expect(building(at: plot, in: settled) != nil)
    #expect(settled.pendingCommands.isEmpty)
}
