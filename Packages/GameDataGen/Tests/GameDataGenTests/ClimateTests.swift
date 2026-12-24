import GameDataModel
import Testing

// world-terrain / Garden climates (openspec/changes/add-reason-to-sail): the
// climate a building needs is content.

private func core(climate: String) -> String {
    Fixtures.core.replacingOccurrences(of: "storage: 8\n", with: "storage: 8\n    climate: \(climate)\n")
}

@Test func climateIsEmitted() throws {
    let source = try emitted("BuildingKind+Generated.swift", from: Fixtures.withCore(core(climate: "temperate")))
    #expect(source.contains("public var climate: Climate? {"))
    #expect(source.contains("case .house: .temperate"))
    #expect(source.contains("case .sawmill: nil"))
}

@Test func climateIsOneOfTwo() {
    let errors = Fixtures.errors(Fixtures.withCore(core(climate: "arctic")))
    #expect(errors.contains { $0.contains("Building house") && $0.contains("arctic") }, "\(errors)")
}
