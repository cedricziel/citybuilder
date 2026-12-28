import Foundation
import Testing
@testable import CityCore

// Spec: `platform-shells` / The goal lists what merchants need, Ticks come
// from the town, An old town's goal shows where it stands
// (openspec/changes/show-the-next-goal, M1a).

private let ticksPerSeason = CalendarState.ticksPerSeason

/// A medieval town: a town center and `houses` full citizen houses.
private func town(
    houses: Int = 5, age: Age = .medieval, culture: Culture = .northernEuropean
) -> (world: World, townCenter: EntityID) {
    var world = SignatureFixture.grass(width: 60)
    world.age = age
    world.culture = culture
    world.research = World.initialResearch(for: age)
    let townCenter = put(.townCenter, 2, 2, in: &world)
    world.stockpiles[townCenter] = Stockpile(capacity: 500)
    for index in 0 ..< houses {
        let house = addOperational(.house, at: at(2 + index * 3, 8), residents: 6, in: &world)
        world.populations[house]?.tier = .citizens
    }
    return (world, townCenter)
}

private func merchants(_ residents: UInt32, in world: inout World) {
    let house = addOperational(.house, at: at(2, 14), residents: residents, in: &world)
    world.populations[house]?.tier = .merchants
}

private func season(
    _ number: Int, residents: [HouseTier: Int] = [:], stored: [Good: Int] = [:], used: [Good: Int] = [:]
) -> SeasonStatistics {
    var record = SeasonStatistics()
    record.season = number
    record.residents = residents
    for (good, amount) in stored {
        record.goods[good, default: GoodFlow()].stored = amount
    }
    for (good, amount) in used {
        record.goods[good, default: GoodFlow()].usedByHouses = amount
    }
    return record
}

private func rows(_ world: World) -> [GoodGoal] {
    guard case let .merchants(rows) = world.nextGoal() else { return [] }
    return rows
}

private func row(_ good: Good, _ world: World) -> GoodGoal? {
    rows(world).first { $0.good == good }
}

private func ageGoal(_ world: World) -> AgeGoal? {
    guard case let .age(goal) = world.nextGoal() else { return nil }
    return goal
}

// MARK: - Which goal

@Test("scenario: first steps end")
func firstStepsEnd() {
    var (world, townCenter) = town()
    world.stockpiles[townCenter]?.deposit(.food, amount: 20)
    world.statistics.close(season(2, residents: [.citizens: 30]))
    world.statistics.close(season(3, residents: [.citizens: 30], stored: [.food: 4]))

    #expect(rows(world).map(\.good) == [.food, .bread, .cloth, .beer, .tools])
    #expect(rows(world).filter(\.isTicked).map(\.good) == [.food])
}

@Test("scenario: goods out of reach")
func goodsOutOfReach() {
    let world = town(age: .antiquity).world

    #expect(ageGoal(world) == AgeGoal(age: .medieval, research: .feudalOrder, tier: .citizens, required: 20, residents: 30))
}

@Test("scenario: cloth before its research")
func clothBeforeItsResearch() {
    let world = town().world

    #expect(row(.cloth, world)?.missingResearch == [.weaving])
    #expect(row(.tools, world)?.missingResearch == [.mining, .metallurgy])
    #expect(row(.beer, world)?.missingResearch == [.cultivation])
    #expect(row(.bread, world)?.missingResearch == [])
    #expect(row(.food, world)?.missingResearch == [])
}

@Test("scenario: cloth after its research")
func clothAfterItsResearch() {
    var world = town().world
    world.research.markResearched(.weaving)
    world.research.markResearched(.mining)

    #expect(row(.cloth, world)?.missingResearch == [])
    #expect(row(.tools, world)?.missingResearch == [.metallurgy])
}

@Test("scenario: the luxury follows the culture")
func theLuxuryFollowsTheCulture() {
    let world = town(culture: .mediterranean).world

    #expect(rows(world).map(\.good) == [.food, .bread, .cloth, .wine, .tools])
}

@Test func theRowsAreTheHousesOwnListWithFood() {
    let world = town(culture: .eastAsian).world
    let binding = world.bindingNeeds(of: .merchants, for: .player, advancing: true)
    let citizens = HouseTier.citizens.needs(in: world.culture)

    #expect(Set(rows(world).map(\.good)) == Set(binding.filter { !citizens.contains($0) } + [.food]))
}

@Test("scenario: a town with merchants")
func aTownWithMerchants() {
    var world = town().world
    merchants(8, in: &world)
    merchants(4, in: &world)

    #expect(ageGoal(world) == AgeGoal(
        age: .renaissance, research: .printingPress, tier: .merchants, required: 20, residents: 12
    ))
}

@Test func merchantsInAKeptSeasonSkipToTheNextAge() {
    var world = town().world
    world.statistics.close(season(0, residents: [.merchants: 3]))

    #expect(ageGoal(world)?.research == .printingPress)
    #expect(ageGoal(world)?.residents == 0)
}

@Test func merchantsLongGoneBringTheirGoalBack() {
    var world = town().world
    world.statistics.close(season(0, residents: [.merchants: 3]))
    for number in 1 ... StatisticsHistory.capacity {
        world.statistics.close(season(number, residents: [.citizens: 30]))
    }

    #expect(!rows(world).isEmpty)
}

@Test("scenario: the last age")
func theLastAge() {
    #expect(town(age: .modern).world.nextGoal() == nil)
}

// MARK: - Ticks

@Test("scenario: the first bread")
func theFirstBread() {
    var (world, townCenter) = town()
    #expect(row(.bread, world)?.isTicked == false)

    world.stockpiles[townCenter]?.deposit(.bread, amount: 1)
    #expect(row(.bread, world)?.isTicked == true)

    world.stockpiles[townCenter]?.withdraw(.bread, amount: 1)
    world.statistics.current.goods[.bread, default: GoodFlow()].usedByHouses = 1
    #expect(row(.bread, world)?.isTicked == true)
}

@Test func aRivalsStoreTicksNothing() {
    var world = town().world
    let other = addOperational(.townCenter, at: at(30, 20), owner: .rival(0), in: &world)
    world.stockpiles[other]?.deposit(.bread, amount: 5)

    #expect(row(.bread, world)?.isTicked == false)
}

@Test("scenario: the first winter without loss")
func theFirstWinterWithoutLoss() {
    var world = town().world
    world.statistics.close(season(2, residents: [.citizens: 30]))
    world.statistics.close(season(3, residents: [.citizens: 31], stored: [.food: 2]))

    #expect(row(.food, world)?.isTicked == true)
}

@Test("scenario: a winter with loss")
func aWinterWithLoss() {
    var world = town().world
    world.statistics.close(season(2, residents: [.citizens: 30]))
    world.statistics.close(season(3, residents: [.citizens: 13], stored: [.food: 2]))

    #expect(row(.food, world)?.isTicked == false)
}

@Test("scenario: the last winter decides the food tick")
func theLastWinterDecidesTheFoodTick() {
    var world = town().world
    world.statistics.close(season(2, residents: [.citizens: 30]))
    world.statistics.close(season(3, residents: [.citizens: 30], stored: [.food: 2]))
    world.statistics.close(season(6, residents: [.citizens: 30]))
    world.statistics.close(season(7, residents: [.citizens: 13], stored: [.food: 2]))
    #expect(row(.food, world)?.isTicked == false)

    world.statistics.close(season(10, residents: [.citizens: 13]))
    world.statistics.close(season(11, residents: [.citizens: 14], stored: [.food: 2]))
    #expect(row(.food, world)?.isTicked == true)
}

@Test(arguments: [
    // Food in store now says nothing about the winter.
    [season(0, residents: [.citizens: 30], stored: [.food: 9])],
    // The winter ended with empty stores.
    [season(2, residents: [.citizens: 30]), season(3, residents: [.citizens: 30])],
    // Nobody lived there the autumn before.
    [season(2), season(3, stored: [.food: 9])],
    // The oldest kept record is a winter: there is no autumn to compare.
    [season(3, residents: [.citizens: 30], stored: [.food: 9])]
])
func foodStaysOpenWithoutAWinterThatProvesIt(records: [SeasonStatistics]) {
    var (world, townCenter) = town()
    world.stockpiles[townCenter]?.deposit(.food, amount: 20)
    records.forEach { world.statistics.close($0) }

    #expect(row(.food, world)?.isTicked == false)
}

@Test("scenario: lines long done")
func linesLongDone() {
    var world = town().world
    world.statistics.close(season(0, stored: [.cloth: 2], used: [.bread: 7]))
    for number in 1 ... 12 {
        world.statistics.close(season(number))
    }

    #expect(rows(world).filter(\.isTicked).map(\.good) == [.bread, .cloth])
}

// MARK: - Old saves

private func reloaded(_ world: World, without key: String? = nil) throws -> World {
    var data = try JSONEncoder().encode(world)
    if let key {
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object.removeValue(forKey: key) != nil)
        data = try JSONSerialization.data(withJSONObject: object)
    }
    return try JSONDecoder().decode(World.self, from: data)
}

@Test("scenario: a save without statistics")
func aSaveWithoutStatistics() throws {
    var (world, townCenter) = town()
    world.stockpiles[townCenter]?.deposit(.bread, amount: 3)
    world.stockpiles[townCenter]?.deposit(.food, amount: 20)
    world.statistics.close(season(0, used: [.cloth: 1]))

    let old = try reloaded(world, without: "statistics")

    #expect(rows(old).filter(\.isTicked).map(\.good) == [.bread])
}

@Test func theGoalIsReadFromASaveAndChangesNothingInIt() throws {
    var world = World.newGame(layout: .singleIsland, seed: 11, age: .medieval)
    _ = world.testRun(ticks: Int(ticksPerSeason) * 4)
    var loaded = try reloaded(world)
    let before = loaded

    #expect(loaded.nextGoal() == world.nextGoal())
    #expect(loaded.nextGoal() != nil)
    #expect(loaded == before)
    #expect(try reloaded(loaded) == before)
    _ = loaded.testRun(ticks: 50)
    _ = world.testRun(ticks: 50)
    #expect(loaded == world)
}

// MARK: - The chain behind a row

@Test("the bread chain starts at the grain, with the mill the town can build")
func theBreadChain() {
    var world = town().world
    #expect(world.chain(for: .bread) == [.grainFarm, .quernHouse, .bakery])

    world.research.markResearched(.milling)
    #expect(world.chain(for: .bread) == [.grainFarm, .windmill, .bakery])
}

@Test("the tools chain lists every building that feeds the toolsmith")
func theToolsChain() {
    let chain = town().world.chain(for: .tools)

    #expect(chain.last == .toolsmith)
    #expect(chain.filter { [.mine, .charcoalBurner, .smelter].contains($0) } == [.mine, .charcoalBurner, .smelter])
    #expect(Set(chain) == [.mine, .lumberjackHut, .charcoalBurner, .smelter, .sawmill, .toolsmith])
}

@Test("a good out of reach has no chain")
func noChainOutOfReach() {
    #expect(town(age: .antiquity).world.chain(for: .tools) == [])
}
