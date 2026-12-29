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

/// One line for each town and difficulty among `runs`, over the games that settle.
private func reports(on runs: [SettlementRun]) -> [PurchaseReport] {
    SweepTown.allCases.flatMap { town in
        Difficulty.allCases.compactMap { difficulty in
            let games = runs
                .filter { $0.town == town && $0.difficulty == difficulty && $0.arm == .settles }
                .map { PurchaseReport.Game(seed: $0.seed, paid: $0.paid, money: $0.money) }
            return games.isEmpty ? nil : PurchaseReport(town: town, difficulty: difficulty, games: games)
        }
    }
}

@Test("island settlement games, a report", .enabled(if: environment["SETTLE_SWEEP"] == "1", "set SETTLE_SWEEP=1"))
func islandSettlementReport() async {
    let runs = await play(
        towns: chosen("SETTLE_TOWNS", of: SweepTown.allCases),
        difficulties: chosen("SETTLE_DIFFICULTIES", of: Difficulty.allCases),
        seeds: chosenSeeds,
        arms: chosen("SETTLE_ARMS", of: SweepArm.allCases),
        events: environment["SETTLE_EVENTS"] == "1"
    )
    for report in reports(on: runs) {
        printSweepLine(report.line)
    }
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
    for report in await reports(on: gateGames.value) {
        printSweepLine(report.line)
        #expect(report.failures.isEmpty, "\(report.line), maps \(report.failures)")
    }
}

@Test("scenario: the sweep really settles", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioTheSweepReallySettles() async throws {
    let runs = await gateGames.value.filter { $0.difficulty == .normal && $0.seed == 0 && $0.arm == .settles }
    for run in runs {
        #expect(!run.landings.isEmpty, name(run))
        // A home route starts at a port there.
        #expect(run.woodRoutes >= 1, name(run))
        #expect(run.islandHuts >= 1, name(run))
    }
    // The small town's wood stores are full at home, so its ship waits there with the load.
    let growing = try #require(runs.first { $0.town == .growing })
    #expect(growing.woodHome > 0, name(growing))
}

@Test("scenario: paying ruins nobody", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioPayingRuinsNobody() async {
    for run in await gateGames.value {
        #expect(!run.isBankrupt, name(run))
        #expect(run.lowestAfterPaying >= 0, name(run))
    }
}

@Test("scenario: settling does not hold a growing town back", .enabled(if: isFullSweep, "set RIVAL_SWEEP=1"))
func scenarioSettlingDoesNotHoldAGrowingTownBack() async {
    let milestones = [("Renaissance", \SettlementRun.renaissance), ("40th merchant", \SettlementRun.forty)]
    for difficulty in gateDifficulties {
        let games = await gateGames.value.filter { $0.town == .growing && $0.difficulty == difficulty }
        let settlers = games.filter { $0.arm == .settles }
        let twins = games.filter { $0.arm == .twin }
        for (milestone, tick) in milestones {
            let gate = DelayGate(
                milestone, seeds: settlers.map(\.seed),
                settlers: settlers.map { $0[keyPath: tick] }, twins: twins.map { $0[keyPath: tick] }
            )
            for line in gate.later {
                printSweepLine("SETTLE_SWEEP later difficulty=\(difficulty.rawValue) \(line)")
            }
            #expect(gate.failures.isEmpty, "\(difficulty.rawValue): \(gate.failures)")
        }
    }
}
