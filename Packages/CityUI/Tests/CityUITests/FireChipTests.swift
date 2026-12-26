import Testing
@testable import CityCore
@testable import CityUI

/// A town where the buildings at `anchors` burn, in that order; the camera looks elsewhere.
@MainActor
private func burningTown(_ fires: [(BuildingKind, TileCoordinate)]) -> GameSession {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false, seasonalEvents: true)
    world.seasonalEvents.active = ActiveSeasonalEvent(event: .fire, startTick: 0, lastTick: 1199)
    var state = FireEventState(ignitionTicks: [])
    for (kind, anchor) in fires {
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw += 1
        world.buildings[id] = Building(id: id, kind: kind, anchor: anchor, state: .burning)
        state.fires.append(Fire(building: id, ignitionTick: 0))
    }
    world.seasonalEvents.fire = state
    world.camera = Camera(centerX: 40, centerY: 40, zoom: 1)
    return GameSession(world: world)
}

/// The tile the camera's middle is over, after a tap on the chip.
@MainActor
private func tapChip(_ session: GameSession) -> TileCoordinate {
    session.replaySeasonalWarning(animated: false)
    return session.world.camera.centerTile()
}

@MainActor
@Test("scenario: the chip moves the view to the fire")
func chipMovesTheViewToTheFire() {
    let session = burningTown([(.lumberjackHut, TileCoordinate(x: 3, y: 5))])

    #expect(tapChip(session) == TileCoordinate(x: 3, y: 5))
    #expect(session.world.camera.zoom == 1)
}

@MainActor
@Test("scenario: with several fires each tap goes to the next")
func chipGoesToTheNextFire() {
    let first = TileCoordinate(x: 3, y: 5), second = TileCoordinate(x: 20, y: 8)
    let session = burningTown([(.lumberjackHut, first), (.sawmill, second)])

    #expect(tapChip(session) == first)
    #expect(tapChip(session) == second)
    // The banner names the building now in view.
    #expect(session.banner?.description.hasPrefix("A sawmill is burning.") == true)
    #expect(tapChip(session) == first)
    // Earlier replays don't wait behind the one asked for.
    #expect(session.bannerQueue.isEmpty)
}
