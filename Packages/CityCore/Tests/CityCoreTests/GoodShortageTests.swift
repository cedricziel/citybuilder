import Foundation
import Testing
@testable import CityCore

// Spec: `population-and-needs` / A good that costs a family its standing is
// reported.

/// A home town whose merchants have all they need but `missing`, and no store
/// holds it.
private struct ShortTown {
    /// Long enough for a house to use up its grace and fall back.
    static let untilTheFall = 500

    var sea: TwoIslands
    private let missing: Set<Good>
    private(set) var house = EntityID(raw: 0)
    private var spot = 17

    init(without missing: Set<Good>, islandGame: Bool = true) {
        sea = islandGame ? TwoIslands.islandGame() : TwoIslands()
        self.missing = missing
        _ = sea.addHomeStore(without: missing)
        house = addMerchants()
    }

    var tier: HouseTier? {
        sea.world.populations[house]?.tier
    }

    /// Another house of merchants, short of `missing` or of the town's own.
    @discardableResult
    mutating func addMerchants(without own: Set<Good>? = nil) -> EntityID {
        let added = sea.addCitizens(at: TileCoordinate(x: spot, y: 5))
        spot += 2
        var population = HousePopulation()
        population.tier = .merchants
        population.population = population.capacity
        for good in HouseTier.merchants.needs(in: sea.world.culture) where !(own ?? missing).contains(good) {
            population.addStock(good, amount: 60)
        }
        sea.world.populations[added] = population
        return added
    }

    /// Runs `ticks` and returns what was reported about goods.
    mutating func reported(within ticks: Int = untilTheFall) -> [WorldEvent] {
        (0 ..< ticks).flatMap { _ in
            sea.world.tick().events.filter {
                if case .familyLostGood = $0 { true } else { false }
            }
        }
    }

    /// Ten minutes pass in a blink.
    mutating func skipTheRetellTime() {
        sea.world.tickCount += World.shortageRetellTicks
    }
}

private func lost(_ good: Good, _ house: EntityID) -> WorldEvent {
    .familyLostGood(house: house, good: good)
}

@Test("scenario: a family that falls for want of bread is reported", arguments: [Good.planks, .bread, .tools])
func scenarioAFamilyThatFallsIsReported(good: Good) {
    var town = ShortTown(without: [good])
    #expect(town.reported() == [lost(good, town.house)])
    #expect(town.tier == .citizens)
}

@Test("scenario: one fall tells one good")
func scenarioOneFallTellsOneGood() {
    var town = ShortTown(without: [.planks, .bread, .tools])
    #expect(town.reported() == [lost(.planks, town.house)])
}

@Test("cloth is told once Weaving lets it bind")
func clothIsToldOnceItBinds() {
    var town = ShortTown(without: [.cloth])
    town.sea.world.research.markResearched(.weaving)
    #expect(town.reported() == [lost(.cloth, town.house)])
}

@Test("scenario: hunger has its own word")
func scenarioHungerHasItsOwnWord() {
    var town = ShortTown(without: [.food, .bread])
    #expect(town.reported().isEmpty)
    #expect(town.tier != .merchants)
}

@Test("scenario: a good in any store is not told")
func scenarioAGoodInAStoreIsNotTold() {
    var town = ShortTown(without: [.planks, .bread])
    town.sea.store(5, .planks, in: town.sea.colonyPort)
    #expect(town.reported() == [lost(.bread, town.house)])

    var stocked = ShortTown(without: [.bread])
    stocked.sea.store(5, .bread, in: stocked.sea.colonyPort)
    #expect(stocked.reported().isEmpty)
    #expect(stocked.tier == .citizens)
}

@Test("scenario: a good on its way by ship is not told")
func scenarioAGoodOnItsWayIsNotTold() {
    var town = ShortTown(without: [.bread])
    town.sea.addShip()
    town.sea.store(12, .bread, in: town.sea.colonyPort)
    town.sea.bringHome(.bread)
    _ = town.sea.world.stockpiles[town.sea.colonyPort]?.withdraw(.bread, amount: 12)
    #expect(town.reported().isEmpty)
    #expect(town.tier == .citizens)
}

@Test("scenario: a good is told again after ten minutes")
func scenarioAGoodIsToldAgainAfterTenMinutes() {
    var town = ShortTown(without: [.bread])
    #expect(town.reported() == [lost(.bread, town.house)])
    town.addMerchants()
    #expect(town.reported().isEmpty)
    town.skipTheRetellTime()
    let third = town.addMerchants()
    #expect(town.reported() == [lost(.bread, third)])
}

@Test("scenario: another good does not follow right behind")
func scenarioAnotherGoodDoesNotFollowRightBehind() {
    var town = ShortTown(without: [.bread, .tools])
    town.sea.world.populations[town.house]?.addStock(.tools, amount: 60)
    town.addMerchants(without: [.tools])
    #expect(town.reported() == [lost(.bread, town.house)])
    town.sea.run(Int(World.shortageQuietTicks))
    let third = town.addMerchants(without: [.tools])
    #expect(town.reported() == [lost(.tools, third)])
}

@Test("scenario: what was told is saved")
func scenarioWhatWasToldIsSaved() throws {
    var town = ShortTown(without: [.bread])
    let before = try #require(String(bytes: JSONEncoder().encode(town.sea.world), encoding: .utf8))
    #expect(!before.contains("toldShortages"), "a save without the value is what an older game wrote")
    try town.sea.saveAndLoad()
    #expect(town.reported() == [lost(.bread, town.house)])
    try town.sea.saveAndLoad()
    town.addMerchants()
    #expect(town.reported().isEmpty)
}

@Test("scenario: outside island games the luxury is told too")
func scenarioOutsideIslandGamesTheLuxuryIsToldToo() {
    var town = ShortTown(without: [.beer], islandGame: false)
    #expect(town.reported() == [lost(.beer, town.house)])
}

@Test("scenario: an island game keeps its own word about the luxury")
func scenarioAnIslandGameKeepsItsOwnWordAboutTheLuxury() {
    var town = ShortTown(without: [.beer, .bread])
    var events: [WorldEvent] = []
    for _ in 0 ..< ShortTown.untilTheFall {
        events += town.sea.world.tick().events
    }
    #expect(events.contains(.familyLostLuxury(house: town.house)))
    #expect(!events.contains(lost(.beer, town.house)))
    #expect(!events.contains(lost(.bread, town.house)))
    // Its word starts the quiet time too.
    town.addMerchants(without: [.bread])
    #expect(town.reported(within: ShortTown.untilTheFall - 100).isEmpty)
}

@Test("A rival's family and a citizen's fall are not reported")
func onlyThePlayersMerchantsAreReported() {
    var town = ShortTown(without: [.planks])
    town.sea.world.buildings[town.house]?.owner = .rival(1)
    #expect(town.reported().isEmpty)

    var citizens = ShortTown(without: [.planks])
    citizens.sea.world.populations[citizens.house]?.tier = .citizens
    #expect(citizens.reported().isEmpty)
    #expect(citizens.tier == .peasants)
}
