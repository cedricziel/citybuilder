import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Words a player in their first hour can act on (#844).

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// A session on open grass with `standing` built at (5, 5).
@MainActor
private func session(with standing: BuildingKind) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.economy.balance = 100_000
    world.enqueue(.place(standing, at: tile(5, 5)))
    _ = world.tick()
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    return session
}

@MainActor
@Test("an occupied site names the building in the way", arguments: [BuildingKind.road, .warehouse])
func anOccupiedSiteNamesWhatStandsThere(standing: BuildingKind) {
    let session = session(with: standing)
    session.beginPendingPlacement(kind: .house, at: tile(5, 5))
    #expect(session.placementBar?.reason == "Already here: \(standing.displayName)")
}

@MainActor
@Test("a missing road tile under a building says which building it is")
func aBlockedRoadNamesTheBuilding() {
    let session = session(with: .warehouse)
    #expect(session.placementRefusal(.road, at: tile(5, 5))?.message(in: session.world) == "Already here: Warehouse")
}
