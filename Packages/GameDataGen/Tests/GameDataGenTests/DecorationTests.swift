import GameDataModel
import Testing

// decorations / Eight pieces (openspec/changes/add-decorations).

private func pack(_ items: [[String: String]]) -> InMemorySource {
    Fixtures.withExtraPack(Fixtures.pack(items.map { $0.merging(["kind": "Decoration"]) { $1 } }))
}

private let gnome = ["id": "garden-gnome", "footprint": "[2, 1]", "cost": "5", "onPaving": "true"]
private let shrub = ["id": "shrub", "footprint": "[1, 1]", "cost": "15"]

@Test func decorationsEmitTheirPriceSizeAndGround() throws {
    let source = try emitted("Decoration+Generated.swift", from: pack([gnome, shrub]))
    #expect(source.contains("public enum DecorationKind: String, CaseIterable, Codable, Hashable, Sendable"))
    #expect(source.contains("case gardenGnome = \"garden-gnome\"\n    case shrub\n"))
    #expect(source.contains("case .gardenGnome: 5"))
    #expect(source.contains("case .gardenGnome: Footprint(width: 2, height: 1)"))
    #expect(source.contains("case .gardenGnome: true"))
    #expect(source.contains("case .shrub: false"))
}

@Test func packsWithoutDecorationsEmitNoKind() throws {
    let source = try emitted("Decoration+Generated.swift", from: Fixtures.withCore(Fixtures.core))
    #expect(!source.contains("DecorationKind"))
}

@Test(arguments: [
    (["id": "gnome", "footprint": "[1]", "cost": "5"], "`footprint` must be [width, height]"),
    (["id": "gnome", "footprint": "[0, 1]", "cost": "5"], "`footprint` must be positive"),
    (["id": "gnome", "footprint": "[1, 1]", "cost": "0"], "`cost` must be positive")
])
func invalidDecorationsAreRejected(item: [String: String], message: String) {
    let errors = Fixtures.errors(pack([item]))
    #expect(errors.contains { $0.contains(message) }, "\(errors)")
}

@Test func decorationIdsAreUnique() {
    let errors = Fixtures.errors(pack([shrub, shrub]))
    #expect(errors.contains { $0.contains("duplicate Decoration id") }, "\(errors)")
}
