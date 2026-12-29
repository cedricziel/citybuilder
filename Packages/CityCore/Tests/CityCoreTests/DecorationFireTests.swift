import Testing
@testable import CityCore

// Scenarios of openspec/changes/add-decorations: fire leaves decorations alone.

/// A house with a tree and a hedge beside it, and the next house behind the hedge, after the first has burned.
private func burnedBesideAHedge() -> (World, houses: [EntityID]) {
    var world = eventsWorld(difficulty: .normal, size: 24)
    world.tickCount = firstTick(of: .summer, 1202)
    world.seasonalEvents.active = ActiveSeasonalEvent(
        event: .fire, startTick: world.tickCount, lastTick: firstTick(of: .winter, 1202) - 1
    )
    world.seasonalEvents.fire = FireEventState(ignitionTicks: [])
    let first = addOperational(.house, at: TileCoordinate(x: 0, y: 0), residents: 2, in: &world)
    let next = addOperational(.house, at: TileCoordinate(x: 3, y: 0), residents: 2, in: &world)
    world.economy.credit(1000)
    world.applyDecorate(.hedge, at: [TileCoordinate(x: 2, y: 0), TileCoordinate(x: 2, y: 1)])
    world.applyDecorate(.tree, at: [TileCoordinate(x: 0, y: 2)])
    var events: [WorldEvent] = []
    world.ignite(first, events: &events)
    _ = runEvents(&world, untilTick: world.tickCount + 320)
    return (world, [first, next])
}

@Test("scenario: the garden stays")
func theGardenStaysWhenTheHouseBurnsDown() {
    let (world, houses) = burnedBesideAHedge()
    #expect(world.buildings[houses[0]]?.kind == .ruins)
    #expect(world.decorations?.anchors(of: .hedge).count == 2)
    #expect(world.decorations?.anchors(of: .tree).count == 1)
}

@Test("scenario: a hedge keeps houses apart")
func aHedgeKeepsHousesApart() {
    let (world, houses) = burnedBesideAHedge()
    #expect(world.buildings[houses[0]]?.kind == .ruins)
    #expect(world.buildings[houses[1]]?.state == .operational)
}
