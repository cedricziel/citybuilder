import Foundation
import Testing
@testable import CityCore

// Whether an island game works out for a player who only buys the luxury and
// for one who sails for it (`add-reason-to-sail` D6). Like the other sweeps
// these games take minutes, so they run only with RIVAL_SWEEP=1, in the
// weekly `rival-sweep` workflow. ISLAND_WIDE=1 plays seeds 0 to 9 at every
// difficulty instead and only prints an ISLAND_SWEEP line for each game.

private let environment = ProcessInfo.processInfo.environment
private let isWide = environment["ISLAND_WIDE"] == "1"
private let isFullSweep = environment["RIVAL_SWEEP"] == "1" && !isWide

/// The ten games all three tests read, played once, side by side.
private let allGames = Task {
    await withTaskGroup(of: IslandRun.self) { group in
        for seed in UInt64(0) ..< 5 {
            for plan in LuxuryPlan.allCases {
                group.addTask { IslandRun(plan, seed: seed) }
            }
        }
        var runs: [IslandRun] = []
        for await run in group {
            print(run.line)
            runs.append(run)
        }
        return runs.sorted { $0.seed < $1.seed }
    }
}

private func games(_ plan: LuxuryPlan) async -> [IslandRun] {
    await allGames.value.filter { $0.plan == plan }
}

@Test("scenario: a player who never sails still advances", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioAPlayerWhoNeverSailsStillAdvances() async {
    for run in await games(.buys) {
        #expect(run.firstMerchant != nil, "seed \(run.seed)")
        #expect(run.renaissance != nil, "seed \(run.seed)")
        #expect(run.forty != nil, "seed \(run.seed)")
    }
}

@Test("scenario: sailing solves the wish for the luxury", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioSailingSolvesTheWishForTheLuxury() async {
    for (sails, buys) in await zip(games(.sails), games(.buys)) {
        #expect(sails.renaissance != nil, "seed \(sails.seed)")
        #expect(sails.heldByLuxuryAlone < buys.heldByLuxuryAlone, "seed \(sails.seed)")
    }
}

@Test("scenario: sailing costs no merchants", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioSailingCostsNoMerchants() async {
    let sails = await games(.sails).reduce(0) { $0 + $1.settledMerchants }
    let buys = await games(.buys).reduce(0) { $0 + $1.settledMerchants }
    #expect(sails >= 0.9 * buys, "sails \(sails / 5), buys \(buys / 5)")
}

@Test("scenario: a ship brings more than the delivery", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioAShipBringsMoreThanTheDelivery() async {
    let runs = await withTaskGroup(of: IslandRun.self) { group in
        for seed in UInt64(0) ..< 5 {
            group.addTask { IslandRun(.buys, importing: .delivery, seed: seed, isFed: true) }
            group.addTask { IslandRun(.sails, importing: .untilRoute, seed: seed, isFed: true) }
        }
        return await group.reduce(into: [IslandRun]()) { $0.append($1) }
    }
    for run in runs.sorted(by: { $0.seed < $1.seed }) {
        print(run.line)
    }
    let ship = runs.filter { $0.plan == .sails }.reduce(0) { $0 + $1.settledMerchants }
    let delivery = runs.filter { $0.plan == .buys }.reduce(0) { $0 + $1.settledMerchants }
    #expect(ship >= 1.25 * delivery, "ship \(ship / 5), delivery \(delivery / 5)")
}

@Test(
    "island games across seeds and difficulties, a report",
    .enabled(if: isWide, "set ISLAND_WIDE=1"),
    arguments: sweepSeeds(0 ..< 10), [Difficulty.easy, .normal, .hard]
)
func islandGamesReport(seed: UInt64, difficulty: Difficulty) {
    for plan in LuxuryPlan.allCases {
        print(IslandRun(plan, seed: seed, difficulty: difficulty).line)
    }
}
