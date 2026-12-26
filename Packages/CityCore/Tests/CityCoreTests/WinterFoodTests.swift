import Testing
@testable import CityCore

// Spec: `goods-and-production` / The world knows whether food lasts the winter.

private struct Town {
    var world: World
    let townCenter: EntityID
    let houses: [EntityID]
    let farms: [EntityID]

    var forecast: WinterFood {
        world.winterFood(on: world.tileToIslandMap()[at(2, 2)] ?? 0)
    }
}

/// A town center, `houses` citizen houses of 6 and `farms` farms along one
/// road, with no food anywhere.
private func town(houses: Int = 3, farms: Int = 3) -> Town {
    var world = joinedWorld(width: 40, height: 24)
    let townCenter = put(.townCenter, 2, 2, in: &world)
    world.stockpiles[townCenter]?.withdraw(.food, amount: 999)
    layRoads(row(5, 2 ... 37), in: &world)
    let homes = (0 ..< houses).map { index in
        let house = addOperational(.house, at: at(2 + index * 3, 6), residents: 6, in: &world)
        world.populations[house]?.tier = .citizens
        return house
    }
    let fields = (0 ..< farms).map { put(.farm, 2 + (houses + $0) * 3, 6, in: &world) }
    return Town(world: world, townCenter: townCenter, houses: homes, farms: fields)
}

@Test("scenario: three farms and eighteen people")
func threeFarmsAndEighteenPeople() {
    let forecast = town().forecast

    #expect(forecast.farms == 3)
    #expect(forecast.feeds == 7)
    #expect(forecast.residents == 18)
    #expect(!forecast.lasts)
}

@Test(arguments: [(1, 2), (2, 5), (3, 7)])
func farmsFeedTwoAndAHalfPeopleEachInWinter(farms: Int, people: Int) {
    #expect(town(farms: farms).forecast.feeds == people)
}

@Test func aMealIsRoundedUpWithoutOverflowing() {
    #expect(HousePopulation.amount(of: .food, residents: 5) == 3)
    #expect(HousePopulation.amount(of: .food, residents: .max - 1) == Int(UInt32.max / 2))
}

@Test("scenario: a full store covers the winter")
func aFullStoreCoversTheWinter() {
    var town = town()
    // 6 meals of 3 food for each of the 3 houses.
    town.world.stockpiles[town.townCenter]?.deposit(.food, amount: 54)

    #expect(town.forecast.lasts)
}

@Test("scenario: a farm without a road feeds nobody")
func aFarmWithoutARoadFeedsNobody() {
    var town = town(farms: 2)
    put(.farm, 20, 14, in: &town.world)

    #expect(town.forecast.farms == 2)
    #expect(town.forecast.feeds == 5)
}

@Test("scenario: winter is the main cause")
func winterIsTheMainCause() {
    // 54 food eaten a season, 45 made in summer.
    #expect(town().forecast.isWinterTheMainCause)
}

@Test("scenario: far too few farms")
func farTooFewFarms() {
    #expect(!town(farms: 1).forecast.isWinterTheMainCause)
}

@Test("scenario: an exact match counts")
func anExactMatchCounts() {
    // 90 eaten, 60 made: twice 90 is three times 60.
    #expect(town(houses: 5, farms: 4).forecast.isWinterTheMainCause)
}

@Test func theLastUnitDecidesWhetherFoodLasts() {
    var town = town()
    // Three farms make 7 whole food each in a winter.
    town.world.stockpiles[town.townCenter]?.deposit(.food, amount: 54 - 21 - 1)
    #expect(!town.forecast.lasts)

    town.world.stockpiles[town.townCenter]?.deposit(.food, amount: 1)
    #expect(town.forecast.lasts)
}

/// Runs `town` through a winter that starts with `food` in the town center,
/// and returns the most meals in a row any house went short.
private func longestShortage(of town: inout Town, food: Int) -> Int {
    town.world.calendar.isActive = true
    town.world.tickCount = 3 * CalendarState.ticksPerSeason
    town.world.stockpiles[town.townCenter]?.deposit(.planks, amount: 40)
    town.world.stockpiles[town.townCenter]?.deposit(.food, amount: food)

    var longest = 0
    for _ in 0 ..< CalendarState.ticksPerSeason {
        town.world.tick()
        for house in town.houses {
            longest = max(longest, town.world.populations[house]?.shortIntervals(of: .food) ?? 0)
        }
    }
    return longest
}

@Test("scenario: the forecast matches the winter")
func theForecastMatchesTheWinter() {
    var lasting = town()
    var starving = town()
    lasting.world.stockpiles[lasting.townCenter]?.deposit(.food, amount: 54 - 21)
    #expect(lasting.forecast.lasts)

    #expect(longestShortage(of: &lasting, food: 0) <= 1)
    // The same winter without that food does run short.
    #expect(longestShortage(of: &starving, food: 0) > 1)
}

@Test func onlyThePlayersFinishedBuildingsOnTheIslandCount() {
    var town = town(farms: 1)
    for tile in column(30, 0 ... 23) {
        town.world.terrainGrid[tile.y * town.world.mapWidth + tile.x] = .water
    }
    town.world.islands = IslandDetector.detectIslands(
        width: 40, height: 24, terrain: town.world.terrainGrid, mapHeightForClimate: 24, seed: 1
    )
    // Across the water, unfinished, and a rival's.
    put(.farm, 33, 6, in: &town.world)
    addOperational(.house, at: at(33, 10), residents: 6, in: &town.world)
    SignatureFixture.inject(.farm, at: at(14, 6), in: &town.world, state: .constructing)
    SignatureFixture.inject(.farm, at: at(17, 6), in: &town.world, owner: .rival(0))

    #expect(town.forecast.farms == 1)
    #expect(town.forecast.residents == 18)
}

@Test func askingChangesNothing() {
    let town = town()
    let before = town.world

    _ = town.forecast

    #expect(town.world == before)
}
