import Testing
@testable import CityCore

// The sweep's own judgement, on made-up games, so it is checked without playing any.

private let seeds: [UInt64] = [0, 1, 2, 3, 4]

@Test("scenario: a few ticks later is no failure")
func scenarioAFewTicksLaterIsNoFailure() {
    let gate = DelayGate(
        "Renaissance", seeds: seeds,
        settlers: [8040, 9000, 10000, 11000, 12000], twins: [8000, 9000, 10000, 11000, 12000]
    )
    #expect(gate.failures.isEmpty)
    #expect(gate.later == ["Renaissance, seed 0: 8040 against 8000"])
}

@Test("scenario: one map far behind")
func scenarioOneMapFarBehind() {
    let gate = DelayGate(
        "40th merchant", seeds: seeds,
        settlers: [20601, 20500, 21500, 22500, 23500], twins: [20000, 21000, 22000, 23000, 24000]
    )
    #expect(gate.failures == ["40th merchant, seed 0: 20601 against 20000"])
}

@Test("scenario: the median slips")
func scenarioTheMedianSlips() {
    let gate = DelayGate(
        "Renaissance", seeds: seeds,
        settlers: [8100, 9100, 10100, 11100, nil], twins: [8000, 9000, 10000, 11000, nil]
    )
    #expect(gate.failures == ["median Renaissance: 10100 against 10000"])
    #expect(gate.later.count == 4)
}

@Test("scenario: easy and hard are reported")
func scenarioEasyAndHardAreReported() {
    let games = (UInt64(0) ..< 10).map { PurchaseReport.Game(seed: $0, paid: [], money: Int64($0) * 100) }
    let hard = PurchaseReport(town: .small, difficulty: .hard, games: games)
    #expect(hard.line == "SETTLE_SWEEP town=small difficulty=hard bought=0/10 twice=0/10 money=0,500,900")
    #expect(hard.failures.isEmpty)
    // The same games on Normal fail, every one.
    #expect(PurchaseReport(town: .small, difficulty: .normal, games: games).failures == games.map(\.seed))
}
