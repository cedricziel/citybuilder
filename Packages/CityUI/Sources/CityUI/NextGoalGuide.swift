import CityCore

/// The guide for a town that knows the basics: the world's next goal, with the
/// ticks the session holds. Spec: `platform-shells` / A next goal follows First
/// steps, Ticks come from the town.
struct NextGoalGuide: Equatable {
    let goal: NextGoal
    let culture: Culture
    /// The windmill has replaced the quern house, so the bread row names it.
    let hasWindmill: Bool
    /// The luxury's crop grows on another island.
    let isIslandGame: Bool
    /// The card's foot, set as the card is shown.
    var settlement: SettlementLine?
    /// Goods ticked at any time this session (`show-the-next-goal` D4).
    private let ticked: Set<Good>

    init(goal: NextGoal, ticked: Set<Good>, in world: World) {
        self.goal = goal
        self.ticked = ticked
        culture = world.culture
        hasWindmill = world.chain(for: .bread).contains(.windmill)
        isIslandGame = world.isIslandGame
    }

    /// The row's tick as the card shows it: not `GoodGoal.isTicked`, which drops when a store runs empty.
    func isTicked(_ good: Good) -> Bool {
        ticked.contains(good)
    }

    var metCount: Int {
        switch goal {
        case let .merchants(rows): rows.count { isTicked($0.good) }
        // Research is never ticked: with it the next age begins.
        case let .age(age): age.residents >= age.required ? 1 : 0
        }
    }

    var rowCount: Int {
        switch goal {
        case let .merchants(rows): rows.count
        case .age: 2
        }
    }
}

/// What the session remembers between two answers.
struct NextGoalMemory {
    /// The tick the world was last asked at.
    var askedAt: UInt64?
    /// Goods ticked so far; a ticked good stays ticked, food aside.
    var ticks: Set<Good> = []
}

extension GameSession {
    /// Ticks between two questions to the world. An answer costs up to 0.7 ms
    /// in a large town, and a card can be a second late.
    static let nextGoalInterval: UInt64 = 10

    /// Only a free game with an age still to come has a next goal: chapters
    /// and scenarios have goals of their own.
    var hasNextGoal: Bool {
        !isGameOver && world.chapterRules.chapterID == nil && world.goals.isEmpty && world.age.next != nil
    }

    func refreshNextGoal() {
        guard isFirstStepsDone, hasNextGoal else {
            if nextGoalGuide != nil { nextGoalGuide = nil }
            return
        }
        if let asked = nextGoalMemory.askedAt, world.tickCount < asked + Self.nextGoalInterval { return }
        nextGoalMemory.askedAt = world.tickCount
        let goal = world.nextGoal()
        if case let .merchants(rows) = goal {
            // "All year round" has to stay true, so food's tick is not held.
            nextGoalMemory.ticks.remove(.food)
            nextGoalMemory.ticks.formUnion(rows.filter(\.isTicked).map(\.good))
        }
        let guide = goal.map { NextGoalGuide(goal: $0, ticked: nextGoalMemory.ticks, in: world) }
        if guide != nextGoalGuide { nextGoalGuide = guide }
    }
}
