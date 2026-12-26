import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / Building-problem hint.

/// The anchor that puts `kind`'s bottom row beside the road on row 6.
private func besideRoad(_ kind: BuildingKind, x: Int) -> TileCoordinate {
    let rows = Set(BuildingCatalog.spec(for: kind).footprint.tiles(anchor: TileCoordinate(x: 0, y: 0)).map(\.y))
    return TileCoordinate(x: x, y: 6 - rows.count)
}

/// A grass world with `owner`'s sawmill on a road to a town center that holds no wood.
@MainActor
private func sessionWithWaitingSawmill(owner: Owner = .player) -> (GameSession, EntityID) {
    var world = World.fixtureWithTerrain(width: 20, height: 12, fill: .grass, seed: 1)
    placeOperational(.townCenter, at: besideRoad(.townCenter, x: 2), owner: owner, in: &world)
    for x in 2 ... 12 {
        let tile = TileCoordinate(x: x, y: 6)
        placeOperational(.road, at: tile, owner: owner, in: &world)
        world.roadGraph.addRoad(at: tile)
    }
    let id = placeOperational(.sawmill, at: besideRoad(.sawmill, x: 8), owner: owner, in: &world)
    if owner == .player {
        #expect(world.buildingIssues()[id] == .missingInputs([.wood]), "the precondition: it waits for wood")
    }
    let session = GameSession(world: world)
    session.hideFirstSteps()
    return (session, id)
}

@MainActor
private func step(_ session: GameSession, _ ticks: Int) {
    for _ in 0 ..< ticks {
        session.step()
    }
}

@MainActor
private let delay = Int(GameSession.problemHintDelayTicks)

@MainActor
@Test("scenario: a standing problem names the building")
func standingProblemIsNamed() {
    let (session, _) = sessionWithWaitingSawmill()
    step(session, delay)
    #expect(session.banner == nil)
    session.step()
    #expect(session.banner?.title == "Sawmill has a problem")
    #expect(session.banner?.description == "Waiting for wood. Tap it for details.")
}

@MainActor
@Test("scenario: a problem that clears is not named")
func clearedProblemIsNotNamed() {
    let (session, id) = sessionWithWaitingSawmill()
    step(session, delay / 2)
    session.world.stockpiles[id]?.deposit(.wood, amount: 10)
    step(session, delay)
    #expect(session.banner == nil)
}

@MainActor
@Test("scenario: a road problem raises no banner")
func roadProblemRaisesNoBanner() {
    var world = World.fixtureWithTerrain(width: 20, height: 12, fill: .grass, seed: 1)
    let id = placeOperational(.farm, at: TileCoordinate(x: 6, y: 4), in: &world)
    let session = GameSession(world: world)
    session.hideFirstSteps()
    #expect(session.world.snapshot().roadDisconnectedBuildings.contains(id))
    step(session, delay + 10)
    #expect(session.banner == nil)
}

@MainActor
@Test("scenario: each problem is named once")
func eachProblemIsNamedOnce() {
    let (session, _) = sessionWithWaitingSawmill()
    step(session, delay + 1)
    #expect(session.banner?.title == "Sawmill has a problem")
    step(session, Int(GameSession.bannerTicks) + 5)
    #expect(session.banner == nil)
    step(session, 300)
    #expect(session.banner == nil)
}

@MainActor
@Test("scenario: the problem banner skips a rival's building")
func problemBannerSkipsRivalBuildings() {
    let (session, _) = sessionWithWaitingSawmill(owner: .rival(1))
    step(session, delay + 11)
    #expect(session.banner == nil)
}
