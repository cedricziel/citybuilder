import Testing
@testable import CityCore

// Spec: `platform-shells` / Sailing steps. Which steps the world meets; the
// card itself is CityUI's.

private let gardenSpots = [TileCoordinate(x: 3, y: 3), TileCoordinate(x: 3, y: 10)]
private let brewerySpot = TileCoordinate(x: 18, y: 5)

@Test("scenario: built at home first")
func scenarioBuiltAtHomeFirst() throws {
    var sea = TwoIslands.islandGame()
    sea.world.buildings[sea.colonyPort]?.owner = .rival(1)
    #expect(sea.world.sailingSteps?.met == [])
    sea.add(.brewery, at: brewerySpot)
    let steps = try #require(sea.world.sailingSteps)
    #expect(steps.met == [.homePortAndWorkshop])
    #expect(steps.islandID == sea.world.colonyIslandID)
    #expect(steps.homeIslandID == sea.world.tileToIslandMap()[TwoIslands.homePortSpot])
    #expect(steps.chain == sea.world.culture.luxuryChain)
}

@Test("scenario: ports count on their island")
func scenarioPortsCountOnTheirIsland() {
    var sea = TwoIslands.islandGame()
    sea.world.buildings[sea.colonyPort]?.state = .constructing
    #expect(sea.world.sailingSteps?.met == [])
    sea.world.buildings[sea.colonyPort]?.state = .operational
    #expect(sea.world.sailingSteps?.met == [.port])
}

@Test("A brewery at home needs a port beside it for the third step, and one garden is not two")
func halfAStepIsNotMet() {
    var sea = TwoIslands.islandGame(homePort: false)
    sea.add(.brewery, at: brewerySpot)
    sea.add(.hopGarden, at: gardenSpots[0])
    #expect(sea.world.sailingSteps?.met == [.port])
    sea.add(.hopGarden, at: gardenSpots[1])
    #expect(sea.world.sailingSteps?.met == [.port, .gardens])
    sea.homePort = sea.add(.port, at: TwoIslands.homePortSpot)
    #expect(sea.world.sailingSteps?.met == [.port, .gardens, .homePortAndWorkshop])
}

@Test("scenario: the route meets the last step")
func scenarioTheRouteMeetsTheLastStep() {
    var sea = TwoIslands.islandGame()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    #expect(sea.world.sailingSteps?.met == [.port, .bringHome])
}

@Test("A route that lands hops it never loads does not meet the last step")
func aRouteThatLoadsNothingDoesNotMeetTheLastStep() throws {
    var sea = TwoIslands.islandGame()
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    let route = try #require(sea.world.routes.keys.first)
    sea.world.routes[route]?.manifest[sea.colonyPort] = []
    #expect(sea.world.sailingSteps?.met == [.port])
}

@Test("Hops that land without the route loading them leave the last step open until a trip that does")
func aLandingTheRouteDoesNotLoadLeavesTheLastStepOpen() {
    var sea = TwoIslands.islandGame()
    sea.addShip(cargo: [.hops: 5])
    sea.store(1, .wood, in: sea.colonyPort)
    sea.bringHome(.wood)
    sea.run(1200)
    #expect(sea.stock(.hops, in: sea.homePort) > 0)
    #expect(sea.world.sailingSteps?.met == [.port])

    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(1200)
    #expect(sea.world.islandGame?.luxuryFrom == sea.world.colonyIslandID)
    #expect(sea.world.sailingSteps?.met == [.port, .bringHome])
}

@Test("scenario: a loaded game shows what it had done")
func scenarioALoadedGameShowsWhatItHadDone() throws {
    var sea = TwoIslands.islandGame()
    sea.add(.brewery, at: brewerySpot)
    for spot in gardenSpots {
        sea.add(.hopGarden, at: spot)
    }
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(1200)
    // The hops are home, so the step holds although the route is gone.
    let route = try #require(sea.world.routes.keys.first)
    sea.world.enqueue(.deleteRoute(id: route))
    sea.run(1)
    #expect(!sea.world.shipsLuxuryHome)
    try sea.saveAndLoad()
    #expect(sea.world.sailingSteps?.met == Set(SailingSteps.Step.allCases))
}

@Test("A step whose buildings are gone is open again, and a landing stays met")
func demolishedBuildingsReopenTheirStep() throws {
    var sea = TwoIslands.islandGame()
    sea.add(.brewery, at: brewerySpot)
    for spot in gardenSpots {
        sea.add(.hopGarden, at: spot)
    }
    sea.addShip()
    sea.store(12, .hops, in: sea.colonyPort)
    sea.bringHome(.hops)
    sea.run(1200)
    #expect(sea.world.sailingSteps?.met == Set(SailingSteps.Step.allCases))

    sea.world.enqueue(.demolish(at: gardenSpots[0]))
    sea.world.enqueue(.demolish(at: TwoIslands.homePortSpot))
    sea.run(1)
    #expect(!sea.world.shipsLuxuryHome)
    #expect(sea.world.sailingSteps?.met == [.port, .bringHome])
    try sea.saveAndLoad()
    #expect(sea.world.sailingSteps?.met == [.port, .bringHome])
}

@Test("Other games have no sailing steps")
func otherGamesHaveNoSailingSteps() {
    #expect(TwoIslands().world.sailingSteps == nil)
}
