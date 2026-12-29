import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence

// Scenarios from openspec/changes/add-decorations (persistence-save-load):
// the layer is an additive key, so no version bump and no migration step.

/// A single-island town with a house, a warehouse, a lumberjack hut and two
/// roads after a minute, written by the build before decorations.
private let oldSave = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Fixtures/saves/v12_before_decorations.json")

/// As `SaveStore` writes it.
private func written(_ world: World) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(SaveFile(world: world, writtenAt: Date(timeIntervalSinceReferenceDate: 0)))
}

@Test("scenario: an old town")
func scenarioAnOldTown() throws {
    let store = SaveStore(baseDirectory: FileManager.default.temporaryDirectory)
    let original = try Data(contentsOf: oldSave)
    let world = try store.decode(original)
    #expect(world.decorations == nil)
    let saved = try written(world)
    #expect(String(bytes: saved, encoding: .utf8)?.contains("decorations") == false)
    // Byte for byte but for the order of dictionaries with non-string keys.
    #expect(saved.count == original.count - 1, "but for the newline that ends the file")
    #expect(try store.decode(saved) == world)
}

@Test("a town saved before decorations takes them, and keeps them")
func anOldTownTakesDecorations() throws {
    let store = SaveStore(baseDirectory: FileManager.default.temporaryDirectory)
    var world = try store.decode(Data(contentsOf: oldSave))
    world.seedTestFunds(1000)
    let tile = try #require(world.tileToIslandMap().keys.sorted { ($0.y, $0.x) < ($1.y, $1.x) }
        .first { world.decorationRejection(.tree, at: $0) == nil })
    world.enqueue(.decorate(.tree, at: [tile]))
    _ = world.tick()
    #expect(try store.decode(written(world)).decorations?.anchors(of: .tree) == [tile])
}

@Test("scenario: everything is back")
func scenarioEverythingIsBack() throws {
    var world = World.fixtureWithTerrain(width: 20, height: 20, fill: .grass, seed: 1)
    world.economy.balance = 5000
    for (index, kind) in DecorationKind.allCases.enumerated() {
        world.enqueue(.decorate(kind, at: [TileCoordinate(x: 2 * index, y: 4)]))
    }
    world.enqueue(.decorate(.paving, at: [TileCoordinate(x: 0, y: 8)]))
    world.enqueue(.decorate(.lamp, at: [TileCoordinate(x: 0, y: 8)]))
    _ = world.tick()
    #expect(DecorationKind.allCases.allSatisfy { world.decorations?.anchors(of: $0).isEmpty == false })
    let loaded = try SaveStore(baseDirectory: FileManager.default.temporaryDirectory).decode(written(world))
    #expect(loaded == world)
    #expect(loaded.isTaken(TileCoordinate(x: 15, y: 5)), "the far corner of the fountain")
}

@Test("scenario: outside the map", arguments: ["[20,4]", "[-1,4]", "[4]"])
func scenarioOutsideTheMap(tiles: String) throws {
    var world = World.fixtureWithTerrain(width: 20, height: 20, fill: .grass, seed: 1)
    world.enqueue(.decorate(.tree, at: [TileCoordinate(x: 7, y: 4)]))
    _ = world.tick()
    let save = try #require(String(bytes: written(world), encoding: .utf8))
    #expect(save.contains("\"tree\":[7,4]"))
    let broken = Data(save.replacingOccurrences(of: "\"tree\":[7,4]", with: "\"tree\":" + tiles).utf8)
    #expect {
        try SaveStore(baseDirectory: FileManager.default.temporaryDirectory).decode(broken)
    } throws: { error in
        if case SaveError.integrityFailed = error { true } else { false }
    }
}

@Test("a save that names a decoration this build doesn't know is refused")
func anUnknownDecorationIsRefused() throws {
    var world = World.fixtureWithTerrain(width: 20, height: 20, fill: .grass, seed: 1)
    world.enqueue(.decorate(.tree, at: [TileCoordinate(x: 7, y: 4)]))
    _ = world.tick()
    let save = try #require(String(bytes: written(world), encoding: .utf8))
    let broken = Data(save.replacingOccurrences(of: "\"tree\":", with: "\"gnome\":").utf8)
    #expect(throws: SaveError.self) {
        try SaveStore(baseDirectory: FileManager.default.temporaryDirectory).decode(broken)
    }
}
