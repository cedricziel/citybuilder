import Testing
@testable import CityCore

// Spec: `platform-shells` / A first step stays met: a town past the first hour.

private let fortySeasons = UInt64(StatisticsHistory.capacity) * CalendarState.ticksPerSeason

/// One house of peasants, with the research a new game in `age` starts with.
private func town(age: Age = .medieval, ticks: UInt64 = 0) -> (world: World, house: EntityID) {
    var world = SignatureFixture.grass(width: 30)
    world.age = age
    world.research = World.initialResearch(for: age)
    world.tickCount = ticks
    let house = addOperational(.house, at: at(2, 8), residents: 4, in: &world)
    return (world, house)
}

private func keep(residents: [HouseTier: Int], in world: inout World) {
    var season = SeasonStatistics()
    season.residents = residents
    world.statistics.close(season)
}

@Test("a town with merchants is past the first steps")
func townWithMerchantsIsPastFirstSteps() {
    var (world, house) = town()
    world.populations[house]?.tier = .merchants
    #expect(world.isPastFirstSteps)
}

@Test("merchants of a kept season count after they are gone")
func townThatHadMerchantsIsPastFirstSteps() {
    var (world, _) = town()
    keep(residents: [.merchants: 8], in: &world)
    #expect(world.isPastFirstSteps)
}

/// A house of `tier` with `residents`, the `index`th of a row.
private func addHouse(_ index: Int, tier: HouseTier = .citizens, residents: UInt32 = 4, owner: Owner = .player, to world: inout World) {
    let house = addOperational(.house, at: at(4 + index * 2, 12), residents: residents, owner: owner, in: &world)
    world.populations[house]?.tier = tier
}

@Test("citizens in ten houses are past the first steps, in nine they are not")
func townWithTenHousesOfCitizensIsPastFirstSteps() {
    var (world, _) = town()
    for index in 0 ..< 9 {
        addHouse(index, to: &world)
    }
    #expect(!world.isPastFirstSteps)
    addHouse(9, to: &world)
    #expect(world.isPastFirstSteps)
}

@Test("an empty house or a rival's is not a tenth")
func emptyAndRivalHousesDoNotCount() {
    var (world, _) = town()
    for index in 0 ..< 9 {
        addHouse(index, to: &world)
    }
    addHouse(9, residents: 0, to: &world)
    addHouse(10, owner: .rival(1), to: &world)
    #expect(!world.isPastFirstSteps)
}

@Test("a few citizens, now or in a kept season, are no sign of it")
func townWithCitizensIsNotPastFirstSteps() {
    var (world, house) = town()
    world.populations[house]?.tier = .citizens
    keep(residents: [.citizens: 6], in: &world)
    #expect(!world.isPastFirstSteps)
}

@Test("a young town is not, whatever its age and research")
func youngTownIsNotPastFirstSteps() {
    var (world, _) = town(age: .renaissance, ticks: fortySeasons - 1)
    world.research = World.initialResearch(for: .industrial)
    #expect(!world.isPastFirstSteps)
}

@Test("an old medieval town with only the research it started with is not")
func oldTownThatStoodStillIsNotPastFirstSteps() {
    #expect(!town(ticks: fortySeasons).world.isPastFirstSteps)
}

@Test("an old town that has researched past its start is")
func oldTownThatResearchedIsPastFirstSteps() {
    var (world, _) = town(ticks: fortySeasons)
    world.research = ResearchState(researched: world.research.researched + [.seafaring])
    #expect(world.isPastFirstSteps)
}

@Test("an old town past the medieval age is")
func oldTownInALaterAgeIsPastFirstSteps() {
    #expect(town(age: .renaissance, ticks: fortySeasons).world.isPastFirstSteps)
}
