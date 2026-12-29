import Foundation
import Testing
@testable import CityCore

// Whether settling a new island is worth its price (`settle-a-new-island` D9).
// A game takes minutes in a debug build. The gates run with RIVAL_SWEEP=1, in
// the weekly `rival-sweep` workflow. SETTLE_SWEEP=1 runs the report, which
// only prints a SETTLE_SWEEP line a game: SETTLE_TOWNS, SETTLE_DIFFICULTIES,
// SETTLE_ARMS, SETTLE_SEEDS (as 0-9) and SETTLE_EVENTS=1 split it into parts.
// See `scripts/sweeps/README.md`.

private let environment = ProcessInfo.processInfo.environment
private let isFullSweep = environment["RIVAL_SWEEP"] == "1"

private func chosen<Value: RawRepresentable>(_ key: String, of all: [Value]) -> [Value] where Value.RawValue == String {
    environment[key].map { $0.split(separator: ",").compactMap { Value(rawValue: String($0)) } } ?? all
}

private var chosenSeeds: [UInt64] {
    let ends = (environment["SETTLE_SEEDS"] ?? "0-9").split(separator: "-").compactMap { UInt64($0) }
    return sweepSeeds(Array((ends.first ?? 0) ... (ends.last ?? 9)))
}

/// Plays the games side by side, printing each one's line as it ends.
private func play(
    towns: [SweepTown], difficulties: [Difficulty], seeds: [UInt64], arms: [SweepArm], events: Bool
) async -> [SettlementRun] {
    await withTaskGroup(of: SettlementRun.self) { group in
        for town in towns {
            for difficulty in difficulties {
                for seed in seeds {
                    // Buying only the first island is the small town's measure.
                    for arm in arms where arm != .one || town == .small {
                        group.addTask {
                            SettlementRun(town: town, seed: seed, difficulty: difficulty, events: events, arm: arm)
                        }
                    }
                }
            }
        }
        var runs: [SettlementRun] = []
        for await run in group {
            printSweepLine(run.line)
            runs.append(run)
        }
        return runs.sorted { $0.seed < $1.seed }
    }
}

@Test("island settlement games, a report", .enabled(if: environment["SETTLE_SWEEP"] == "1", "set SETTLE_SWEEP=1"))
func islandSettlementReport() async {
    _ = await play(
        towns: chosen("SETTLE_TOWNS", of: SweepTown.allCases),
        difficulties: chosen("SETTLE_DIFFICULTIES", of: Difficulty.allCases),
        seeds: chosenSeeds,
        arms: chosen("SETTLE_ARMS", of: SweepArm.allCases),
        events: environment["SETTLE_EVENTS"] == "1"
    )
}

private let gateDifficulties: [Difficulty] = [.normal, .hard]

/// The games all the gates read, at the game's own prices, played once.
private let gateGames = Task {
    await play(
        towns: SweepTown.allCases, difficulties: gateDifficulties, seeds: sweepSeeds(0 ..< 5),
        arms: [.settles, .twin], events: false
    )
}

private func name(_ run: SettlementRun) -> Comment {
    "\(run.town.rawValue) \(run.difficulty.rawValue) seed \(run.seed)"
}

@Test("scenario: a town on Normal can pay for a new island", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioATownCanPayForANewIsland() async {
    for run in await gateGames.value where run.arm == .settles && run.difficulty == .normal {
        #expect(run.paid.first ?? 0 > 1000, name(run))
    }
}

@Test("scenario: paying for an island breaks no town", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioPayingForAnIslandBreaksNoTown() async {
    for run in await gateGames.value {
        #expect(!run.isBankrupt, name(run))
        #expect(run.lowestAfterPaying >= 0, name(run))
    }
}

@Test("scenario: settling does not hold a growing town back", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioSettlingDoesNotHoldAGrowingTownBack() async {
    let milestones = [("Renaissance", \SettlementRun.renaissance), ("40th merchant", \SettlementRun.forty)]
    // A town that never gets there is later than any that does.
    let never = 2 * SettlementRun.hour
    let oneMinute = 600
    for difficulty in gateDifficulties {
        let games = await gateGames.value.filter { $0.town == .growing && $0.difficulty == difficulty }
        let settlers = games.filter { $0.arm == .settles }
        let twins = games.filter { $0.arm == .twin }
        for (milestone, tick) in milestones {
            let with = settlers.map { $0[keyPath: tick] ?? never }
            let without = twins.map { $0[keyPath: tick] ?? never }
            #expect(with.sorted()[with.count / 2] <= without.sorted()[without.count / 2], "\(difficulty.rawValue) \(milestone)")
            for (run, (late, early)) in zip(settlers, zip(with, without)) {
                #expect(late <= early + oneMinute, "\(milestone), \(name(run))")
            }
        }
    }
}
