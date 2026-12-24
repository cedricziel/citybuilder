import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence

// Scenarios from openspec/changes/add-reason-to-sail (persistence-save-load):
// the flag is an additive key, so no version bump and no migration step.

/// An archipelago save written by the build before island games: seed 0,
/// Cultivation researched, a hop garden just placed on the tropical home
/// island and one ship.
private let oldSave = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Fixtures/saves/v12_archipelago_hops.json")

private func store() -> SaveStore {
    SaveStore(baseDirectory: FileManager.default.temporaryDirectory)
}

@Test("scenario: an old archipelago save keeps its rules")
func scenarioAnOldArchipelagoSaveKeepsItsRules() throws {
    var world = try store().decode(Data(contentsOf: oldSave))
    #expect(!world.isIslandGame)
    let ships = world.ships.keys.sorted { $0.raw < $1.raw }
    #expect(ships.count == 1)
    for _ in 0 ..< 2400 {
        _ = world.tick()
    }
    let garden = try #require(world.buildings.values.first { $0.kind == .hopGarden })
    let island = world.islands.first { $0.id == world.islandID(at: garden.anchor) }
    #expect(island?.climate == .tropical)
    let hops = world.stockpiles.values.reduce(0) { $0 + $1.quantity(of: .hops) }
    #expect(hops > 0)
    #expect(world.marketLeft(.beer, .bought) == 0)
    #expect(world.ships.keys.sorted { $0.raw < $1.raw } == ships)
}

@Test("scenario: an island game stays one")
func scenarioAnIslandGameStaysOne() throws {
    var world = World.newGame(layout: .archipelago, seed: 0, islandGame: true)
    world.research.markResearched(.cultivation)
    let data = try JSONEncoder().encode(SaveFile(world: world, writtenAt: Date(timeIntervalSinceReferenceDate: 0)))
    let loaded = try store().decode(data)
    #expect(loaded == world)
    #expect(loaded.isIslandGame)

    // A hop garden beside the home town center is still refused for its climate.
    let home = try #require(loaded.homeIslandID(in: loaded.tileToIslandMap()))
    let center = try #require(loaded.buildings.values.first {
        $0.kind == .townCenter && loaded.islandID(at: $0.anchor) == home
    })
    let refusals = (-12 ... 12).flatMap { dy in
        (-12 ... 12).map { dx in
            loaded.canPlace(.hopGarden, at: TileCoordinate(x: center.anchor.x + dx, y: center.anchor.y + dy))
        }
    }
    #expect(refusals.contains(.rejected(.wrongClimate(.hopGarden, on: home))))
    #expect(!refusals.contains(.allowed))
}
