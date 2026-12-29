import Foundation
import Testing
@testable import CityCore

// Whether settling a new island is worth its price (`settle-a-new-island` D9).
// The games take minutes, so they run only with SETTLE_SWEEP=1 and only print
// a SETTLE_SWEEP line each. SETTLE_TOWNS, SETTLE_DIFFICULTIES, SETTLE_ARMS,
// SETTLE_SEEDS (as 0-9) and SETTLE_EVENTS=1 split a run into parts; see
// `scripts/sweeps/README.md`.

private let environment = ProcessInfo.processInfo.environment

private func chosen(_ key: String, of all: [String]) -> [String] {
    environment[key].map { $0.split(separator: ",").map(String.init) } ?? all
}

private var chosenSeeds: [UInt64] {
    let ends = (environment["SETTLE_SEEDS"] ?? "0-9").split(separator: "-").compactMap { UInt64($0) }
    return sweepSeeds(Array((ends.first ?? 0) ... (ends.last ?? 9)))
}

@Test("island settlement games, a report", .enabled(if: environment["SETTLE_SWEEP"] == "1", "set SETTLE_SWEEP=1"))
func islandSettlementReport() async {
    let towns = chosen("SETTLE_TOWNS", of: SweepTown.allCases.map(\.rawValue)).compactMap(SweepTown.init(rawValue:))
    let difficulties = chosen("SETTLE_DIFFICULTIES", of: ["easy", "normal", "hard"]).compactMap(Difficulty.init(rawValue:))
    let arms = chosen("SETTLE_ARMS", of: SweepArm.allCases.map(\.rawValue)).compactMap(SweepArm.init(rawValue:))
    let events = environment["SETTLE_EVENTS"] == "1"
    await withTaskGroup(of: String.self) { group in
        for town in towns {
            for difficulty in difficulties {
                for seed in chosenSeeds {
                    // Buying only the first island is the small town's measure.
                    for arm in arms where arm != .one || town == .small {
                        group.addTask {
                            SettlementRun(town: town, seed: seed, difficulty: difficulty, events: events, arm: arm).line
                        }
                    }
                }
            }
        }
        for await line in group {
            printSweepLine(line)
        }
    }
}
