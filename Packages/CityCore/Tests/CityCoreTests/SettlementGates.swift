@testable import CityCore

/// Gate 2 of `settle-a-new-island` D9 for one milestone: the growing towns that settle against
/// their twins, map by map, in ticks. A town that never gets there is later than any that does.
struct DelayGate {
    /// Every map later than its twin, with both times.
    let later: [String]
    /// Empty when the gate holds.
    let failures: [String]

    init(_ milestone: String, seeds: [UInt64], settlers: [Int?], twins: [Int?]) {
        let never = 2 * SettlementRun.hour
        let with = settlers.map { $0 ?? never }, without = twins.map { $0 ?? never }
        let behind = zip(seeds, zip(with, without)).filter { $1.0 > $1.1 }
        func line(_ seed: UInt64, _ times: (Int, Int)) -> String {
            "\(milestone), seed \(seed): \(times.0) against \(times.1)"
        }
        let middle = (with: with.sorted()[with.count / 2], without: without.sorted()[without.count / 2])
        let median = middle.with > middle.without ? ["median \(milestone): \(middle.with) against \(middle.without)"] : []
        later = behind.map(line)
        failures = median + behind.filter { $1.0 > $1.1 + SettlementRun.minute }.map(line)
    }
}

/// What the sweep says of one town at one difficulty: how many games bought a first and a second
/// island, and the money at minute 60. Only on Normal does a game have to buy (goal 1).
struct PurchaseReport {
    struct Game {
        let seed: UInt64
        let paid: [Int64]
        let money: Int64
    }

    let line: String
    /// The maps that miss goal 1.
    let failures: [UInt64]

    init(town: SweepTown, difficulty: Difficulty, games: [Game]) {
        let money = games.map(\.money).sorted()
        let spread = "\(money[0]),\(money[money.count / 2]),\(money[money.count - 1])"
        line = "SETTLE_SWEEP town=\(town.rawValue) difficulty=\(difficulty.rawValue) "
            + "bought=\(games.count { !$0.paid.isEmpty })/\(games.count) "
            + "twice=\(games.count { $0.paid.count > 1 })/\(games.count) money=\(spread)"
        failures = difficulty == .normal ? games.filter { $0.paid.first ?? 0 <= 1000 }.map(\.seed) : []
    }
}
