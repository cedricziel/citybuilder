import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / A next goal follows First steps and Ticks come from the
// town (openspec/changes/show-the-next-goal, M1b).

/// A town that has met every First step: a town center, a farm, the planks
/// buildings and three houses of citizens on a road.
func knowsTheBasics(age: Age = .medieval, culture: Culture = .northernEuropean) -> World {
    var world = town([.farm, .lumberjackHut, .sawmill, .townCenter])
    world.culture = culture
    world.age = age
    world.research = World.initialResearch(for: age)
    addHousesOnRoad(3, in: &world)
    for house in world.populations.keys {
        world.populations[house]?.tier = .citizens
    }
    world.market.record(5, of: .planks, .sold)
    return world
}

/// An autumn with 18 residents, and a winter that ended with `residents` and food in store.
private func recordWinter(in world: inout World, year: Int = 0, residents: Int = 18) {
    var autumn = SeasonStatistics()
    autumn.season = year * Season.allCases.count + Season.autumn.rawValue
    autumn.residents = [.citizens: 18]
    var winter = autumn
    winter.season = year * Season.allCases.count + Season.winter.rawValue
    winter.residents = [.citizens: residents]
    winter.goods[.food, default: GoodFlow()].stored = 4
    world.statistics.close(autumn)
    world.statistics.close(winter)
}

private func townCenter(of world: World) throws -> EntityID {
    try #require(world.buildings.values.first { $0.kind == .townCenter }?.id)
}

@MainActor
private func count(_ session: GameSession) -> [Int] {
    session.nextGoalGuide.map { [$0.metCount, $0.rowCount] } ?? []
}

@MainActor
private func step(_ session: GameSession, ticks: UInt64) {
    for _ in 0 ..< ticks {
        session.step()
    }
}

@MainActor
@Test("scenario: first steps come before the next goal")
func firstStepsComeBeforeTheNextGoal() {
    var world = knowsTheBasics()
    world.market = MarketLedger()
    let session = GameSession(world: world)
    #expect(session.nextGoalGuide == nil)

    session.world.market.record(5, of: .planks, .sold)
    session.step()

    #expect(session.isFirstStepsDone)
    #expect(session.nextGoalGuide != nil)
}

@MainActor
@Test("scenario: first steps end with only food")
func firstStepsEndWithOnlyFood() {
    var world = knowsTheBasics()
    recordWinter(in: &world)

    #expect(count(GameSession(world: world)) == [1, 5])
}

@MainActor
@Test("scenario: the first bread stays ticked")
func theFirstBreadStaysTicked() throws {
    let session = GameSession(world: knowsTheBasics())
    let store = try townCenter(of: session.world)
    session.world.stockpiles[store]?.deposit(.bread, amount: 1)
    step(session, ticks: GameSession.nextGoalInterval)
    #expect(session.nextGoalGuide?.isTicked(.bread) == true)

    session.world.stockpiles[store] = Stockpile(capacity: 500)
    session.world.statistics.current = SeasonStatistics()
    step(session, ticks: GameSession.nextGoalInterval)

    #expect(session.nextGoalGuide?.isTicked(.bread) == true)
    #expect(count(session) == [1, 5])
}

@MainActor
@Test("scenario: a winter with loss takes the food tick away")
func aWinterWithLossTakesTheFoodTickAway() {
    var world = knowsTheBasics()
    recordWinter(in: &world)
    let session = GameSession(world: world)
    #expect(session.nextGoalGuide?.isTicked(.food) == true)

    recordWinter(in: &session.world, year: 1, residents: 8)
    step(session, ticks: GameSession.nextGoalInterval)

    #expect(session.nextGoalGuide?.isTicked(.food) == false)
    #expect(count(session) == [0, 5])
}

@MainActor
@Test("the session asks the world for the next goal once an interval")
func theSessionAsksOnceAnInterval() throws {
    let session = GameSession(world: knowsTheBasics())
    let store = try townCenter(of: session.world)
    session.world.stockpiles[store]?.deposit(.bread, amount: 1)

    step(session, ticks: GameSession.nextGoalInterval - 1)
    #expect(count(session) == [0, 5])
    session.step()
    #expect(count(session) == [1, 5])
}

@MainActor
@Test("scenario: the next age counts its residents and its research")
func theNextAgeCountsItsRows() {
    // The age opens with 20 citizens; three full houses hold 18.
    let session = GameSession(world: knowsTheBasics(age: .antiquity))
    #expect(count(session) == [0, 2])

    let house = insert(.house, at: TileCoordinate(x: 20, y: 20), in: &session.world)
    session.world.populations[house]?.tier = .citizens
    step(session, ticks: GameSession.nextGoalInterval)

    #expect(count(session) == [1, 2])
}

@MainActor
@Test("scenario: a scenario has its own goals")
func aScenarioHasItsOwnGoals() {
    var world = knowsTheBasics()
    world.goals = Scenario.firstHarvest.goals.map { GoalState(goal: $0) }

    #expect(GameSession(world: world).nextGoalGuide == nil)
}

@MainActor
@Test("scenario: a chapter has its own goals")
func aChapterHasItsOwnGoals() throws {
    let chapter = try #require(testProgress().chapter("c1"))
    let world = World.newGame(chapter: chapter, difficulty: .normal, culture: .northernEuropean)

    #expect(GameSession(world: world).nextGoalGuide == nil)
}

@MainActor
@Test("a bankrupt town has no next goal")
func aBankruptTownHasNoNextGoal() {
    let session = GameSession(world: knowsTheBasics())

    session.world.economy.gameOver = true
    session.refreshFirstSteps()

    #expect(session.nextGoalGuide == nil)
}
