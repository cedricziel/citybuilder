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

@Test("scenario: an old town is saved without any mention of decorations")
func scenarioAnOldTown() throws {
    let store = SaveStore(baseDirectory: FileManager.default.temporaryDirectory)
    let original = try Data(contentsOf: oldSave)
    let world = try store.decode(original)
    let saved = try written(world)
    #expect(!String(decoding: saved, as: UTF8.self).contains("decorations"))
    // Byte for byte but for the order of dictionaries with non-string keys.
    #expect(saved.count == original.count)
    #expect(try store.decode(saved) == world)
}
