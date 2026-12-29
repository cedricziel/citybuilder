@testable import CityCore

/// Gate 2 of `settle-a-new-island` D9 for one milestone: each growing town that settles
/// against the twin on its own map, in ticks.
struct DelayGate {
    /// Every map later than its twin, with both times.
    let later: [String]
    /// Empty when the gate holds.
    let failures: [String]

    init(_ milestone: String, seeds: [UInt64], settlers: [Int?], twins: [Int?]) {
        let games = zip(seeds, zip(settlers, twins)).map { seed, times in
            let (with, without) = (Self.written(times.0), Self.written(times.1))
            let line = "\(milestone), seed \(seed): \(with) against \(without)"
            return (behind: Self.behind(settler: times.0, twin: times.1), line: line)
        }
        let middle = games.map(\.behind).sorted()[games.count / 2]
        let by = middle == .max ? "never gets there" : "\(middle) ticks"
        later = games.filter { $0.behind > 0 }.map(\.line)
        failures = (middle > 0 ? ["middle \(milestone) difference: \(by)"] : [])
            + games.filter { $0.behind > SettlementRun.minute }.map(\.line)
    }

    /// Ticks the settlers come after their twin. A town that never gets there is
    /// later than any limit when its twin does, and level when neither does.
    private static func behind(settler: Int?, twin: Int?) -> Int {
        switch (settler, twin) {
        case let (settler?, twin?): settler - twin
        case (nil, nil): 0
        case (nil, _): .max
        case (_, nil): .min
        }
    }

    private static func written(_ tick: Int?) -> String {
        tick.map(String.init) ?? "never"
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
