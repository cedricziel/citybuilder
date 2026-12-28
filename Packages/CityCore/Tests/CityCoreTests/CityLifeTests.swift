import Foundation
import Testing
@testable import CityCore

// Scenarios from openspec/changes/add-city-life.

/// The tick at `fraction` of the first day, where 0.5 is noon.
private func tick(at fraction: Double) -> UInt64 {
    let intoDay = (fraction - TimeOfDay.startFraction + 1).truncatingRemainder(dividingBy: 1)
    return UInt64((intoDay * Double(TimeOfDay.ticksPerDay)).rounded())
}

/// The share of a season's ticks in full daylight, `year` 0 being the first.
private func daylight(_ season: Season, year: UInt64) -> Double {
    let start = year * CalendarState.ticksPerYear + UInt64(season.rawValue) * CalendarState.ticksPerSeason
    let ticks = start ..< start + CalendarState.ticksPerSeason
    return Double(ticks.count { TimeOfDay(tick: $0).phase == .day }) / Double(ticks.count)
}

@Test("scenario: midday is bright")
func scenarioMiddayIsBright() {
    let time = TimeOfDay(tick: tick(at: 0.5))
    #expect(time.phase == .day)
    #expect(time.darkness == 0)
}

@Test("scenario: midnight is dark")
func scenarioMidnightIsDark() {
    let time = TimeOfDay(tick: tick(at: 0))
    #expect(time.phase == .night)
    #expect(time.darkness == 0.4)
    #expect(TimeOfDay(tick: tick(at: 0.25)).phase == .dawn)
    #expect(TimeOfDay(tick: tick(at: 0.8)).phase == .dusk)
    #expect(abs(TimeOfDay(tick: tick(at: 0.25)).darkness - 0.2) < 1e-9)
    #expect(TimeOfDay(tick: 0).phase == .day)
}

@Test("scenario: every season gets daylight", arguments: Season.allCases)
func scenarioEverySeasonGetsDaylight(season: Season) {
    #expect((daylight(season, year: 0) + daylight(season, year: 1)) / 2 >= 0.4)
}

@Test("scenario: the first winter is mostly day")
func scenarioTheFirstWinterIsMostlyDay() {
    #expect(daylight(.winter, year: 0) > 0.5)
}

@Test("scenario: names are stable")
func scenarioNamesAreStable() throws {
    let world = World.newGame(layout: .singleIsland, seed: 0, culture: .eastAsian)
    let house = EntityID(raw: 42)
    let names = world.residentNames(for: house, count: 3)
    #expect(names.count == 3)
    #expect(Set(names).count == 3)
    let data = try JSONEncoder().encode(world)
    let reloaded = try JSONDecoder().decode(World.self, from: data)
    #expect(reloaded.residentNames(for: house, count: 3) == names)
    #expect(names.allSatisfy { ResidentNames.list(for: .eastAsian).contains($0) })
}

@Test("scenario: citizen wants planks")
func scenarioCitizenWantsPlanks() {
    var pop = HousePopulation()
    pop.tier = .citizens
    pop.setSatisfied(.food, true)
    pop.setSatisfied(.planks, false)
    #expect(pop.wish(in: .northernEuropean) == .planks)
    pop.setSatisfied(.planks, true)
    #expect(pop.wish(in: .northernEuropean) == nil)
}
