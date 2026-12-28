import CityCore
import Testing
@testable import CityUI

// Whose art the map loads ahead. Spec: `rendering-2_5d` / The armed building's art is loaded ahead.

@Test("only an armed building the player can pay for is loaded ahead")
@MainActor
func kindToPrepare() {
    let session = GameSession(world: World.fixtureWithTerrain(width: 4, height: 4, fill: .grass, seed: 1))
    #expect(session.kindToPrepare == nil)
    session.selectedTool = .place(.house)
    #expect(session.world.economy.balance >= session.armedToolCost)
    #expect(session.kindToPrepare == .house)
    session.selectedTool = .demolish
    #expect(session.kindToPrepare == nil)
}
