import CityCore
import SwiftUI
import Testing
@testable import CityUI

// The renderer learns from the environment that Demolish is armed, so a tap on a roof may
// stand for its building. Spec: `rendering-2_5d` / Input mapping.

@Test("the renderer is told when Demolish is armed")
@MainActor
func rendererIsToldWhenDemolishIsArmed() {
    let registry = SnapshotRendererRegistry.shared
    let previous = registry.factory
    defer { registry.factory = previous }
    var demolishing: SnapshotRendererRegistry.DemolishingProvider?
    registry.factory = { _, _, _, _, _, _, _, _, _, _, provider, _ in
        demolishing = provider
        return AnyView(Color.clear)
    }

    let session = GameSession(world: World.fixtureWithTerrain(width: 4, height: 4, fill: .grass, seed: 1))
    _ = ImageRenderer(content: session.worldView.reportingDemolish(of: session).frame(width: 10, height: 10)).cgImage

    #expect(demolishing?() == false)
    session.selectedTool = .demolish
    #expect(demolishing?() == true)
    session.selectedTool = .place(.house)
    #expect(demolishing?() == false)
}
