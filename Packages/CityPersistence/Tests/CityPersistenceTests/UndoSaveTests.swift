import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence

// Scenarios from openspec/changes/add-placement-undo
// (persistence-save-load / Saves leave the undo offer out).

/// The command names 0.2.15 can decode. A save with any other is one it
/// cannot open.
private let commandsOf0215: Set<String> = [
    "noop", "harvestForest", "place", "rivalPlace", "demolish", "chooseResearch",
    "createRoute", "editRoute", "deleteRoute", "assignShipToRoute", "unassignShip",
    "setRoutePaused", "commission", "setExport", "marketBuy", "marketSell",
    "rivalMarketBuy", "rivalMarketSell", "acceptOrder", "declineOrder",
    "abandonOrder", "dispatchOrder"
]

/// A town whose town center holds the four planks one house takes.
private struct Town {
    var world: World
    let center: EntityID
    let plot: TileCoordinate
}

private func town() throws -> Town {
    var world = World.newGame(layout: .singleIsland, seed: 0)
    world.testMaterialCredits = [:]
    let center = try #require(world.buildings.values.first { $0.kind == .townCenter }?.id)
    var stock = Stockpile(capacity: 40)
    _ = stock.deposit(.planks, amount: 4)
    world.stockpiles[center] = stock
    let plot = try #require(
        (0 ..< world.mapHeight).lazy.flatMap { y in (0 ..< world.mapWidth).lazy.map { TileCoordinate(x: $0, y: y) } }
            .first { world.canPlace(.house, at: $0) == .allowed }
    )
    return Town(world: world, center: center, plot: plot)
}

private func json(_ world: World) throws -> [String: Any] {
    let data = try JSONEncoder().encode(SaveFile(world: world))
    let file = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    return try #require(file["world"] as? [String: Any])
}

private func reloaded(_ world: World) throws -> World {
    let data = try JSONEncoder().encode(SaveFile(world: world))
    return try JSONDecoder().decode(SaveFile.self, from: data).world
}

/// Money and planks, the two things an undo moves.
private struct Holdings: Equatable {
    let money: Int64
    let planks: Int
    let houses: Int

    init(_ world: World, _ center: EntityID) {
        money = world.economy.balance
        planks = world.stockpiles[center]?.quantity(of: .planks) ?? 0
        houses = world.buildings.values.count { $0.kind == .house }
    }
}

/// The world before a house, with its step queued, built, with the undo
/// queued, and undone.
private func momentsAroundAnUndo() throws -> (center: EntityID, moments: [World]) {
    let start = try town()
    var world = start.world
    var moments = [world]
    world.enqueue(.beginUndoStep)
    world.enqueue(.place(.house, at: start.plot))
    moments.append(world)
    world.tick()
    moments.append(world)
    let step = try #require(world.undoOffer?.step)
    world.enqueue(.undoPlacement(step: step))
    moments.append(world)
    world.tick()
    moments.append(world)
    return (start.center, moments)
}

@Test("scenario: a save never holds the undo offer or its commands")
func scenarioASaveNeverHoldsTheUndoOfferOrItsCommands() throws {
    let (_, moments) = try momentsAroundAnUndo()
    let plain = try Set(json(moments[0]).keys)
    for world in moments {
        let saved = try json(world)
        #expect(Set(saved.keys) == plain)
        #expect(!saved.keys.contains { $0.localizedCaseInsensitiveContains("undo") })
        let commands = try #require(saved["pendingCommands"] as? [[String: Any]])
        #expect(commands.allSatisfy { Set($0.keys).isSubset(of: commandsOf0215) })
    }
    #expect(SaveFile.currentVersion == 12)
}

@Test("scenario: a queued undo is settled before the save")
func scenarioAQueuedUndoIsSettledBeforeTheSave() throws {
    let (center, moments) = try momentsAroundAnUndo()
    let (queued, undone) = (moments[3], moments[4])

    let loaded = try reloaded(queued)

    #expect(Holdings(loaded, center) == Holdings(undone, center))
    #expect(loaded.pendingCommands.isEmpty)
    // Saving leaves the game in play as it was.
    #expect(queued.pendingCommands.count == 1)
    #expect(queued.undoOffer != nil)
}

@Test("scenario: saving at any moment neither loses nor doubles money or materials")
func scenarioSavingAtAnyMomentNeitherLosesNorDoublesMoneyOrMaterials() throws {
    let (center, moments) = try momentsAroundAnUndo()
    let expected = [moments[0], moments[2], moments[2], moments[4], moments[4]].map { Holdings($0, center) }
    for (world, holdings) in zip(moments, expected) {
        var loaded = try reloaded(world)
        // A queued placement is still queued in the save and applies now.
        if !loaded.pendingCommands.isEmpty { loaded.tick() }
        #expect(Holdings(loaded, center) == holdings)
    }
}

@Test("scenario: a queued undo behind a demolish is not settled")
func scenarioAQueuedUndoBehindADemolishIsNotSettled() throws {
    let start = try town()
    var world = start.world
    world.enqueue(.beginUndoStep)
    world.enqueue(.place(.house, at: start.plot))
    world.tick()
    let step = try #require(world.undoOffer?.step)
    world.enqueue(.demolish(at: start.plot))
    world.enqueue(.undoPlacement(step: step))

    var loaded = try reloaded(world)
    loaded.tick()
    world.tick()

    #expect(Holdings(loaded, start.center) == Holdings(world, start.center))
}

@Test("scenario: a loaded town has nothing to undo")
func scenarioALoadedTownHasNothingToUndo() throws {
    let start = try town()
    var world = start.world
    world.enqueue(.beginUndoStep)
    world.enqueue(.place(.house, at: start.plot))
    world.tick()

    #expect(try reloaded(world).undoOffer == nil)
}
