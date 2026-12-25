import Foundation
@testable import CityCore

/// One island game of the scripted player (`add-reason-to-sail` tasks 8.2 to
/// 8.5). Ticks count from the start of the game.
struct IslandRun {
    let plan: LuxuryPlan
    let importing: ImportHabit
    let seed: UInt64
    let difficulty: Difficulty
    private(set) var firstMerchant: Int?
    private(set) var renaissance: Int?
    /// 40 merchants at once in the Renaissance or later, which steam power asks for.
    private(set) var forty: Int?
    /// 60 merchants at once, which electricity asks for.
    private(set) var sixty: Int?
    private(set) var isBankrupt = false
    private var merchants = Tally()
    private var luxuryOnly = Tally()
    private var turnsInAge: [Age: Int] = [:]
    private var taps: [Age: Int] = [:]

    /// The years after which a town should have settled, as the design's runs
    /// count them: 6 to 8.
    static let settledYears = 6 ... 8
    static let years = 15
    /// In a game that is fed, the goods that never run out from year 4 on, so
    /// that the luxury alone decides how many merchants live in the town.
    private static let fedGoods: [Good] = [.food, .planks, .bread, .tools, .cloth]
    private static let turn = 50

    /// The average merchants of years 6 to 8.
    var settledMerchants: Double {
        merchants.mean
    }

    /// Of the full citizen houses that lack something merchants need, over
    /// years 6 to 8, the share that lacks the luxury and nothing else.
    var heldByLuxuryAlone: Double {
        luxuryOnly.mean
    }

    private struct Tally {
        var sum = 0
        var count = 0

        var mean: Double {
            Double(sum) / Double(max(count, 1))
        }
    }

    /// Plays until 60 merchants live in the town, at least to the end of year
    /// 8 and at most `years`. A fed game ends with year 8.
    init(
        _ plan: LuxuryPlan, importing: ImportHabit = .byHand, seed: UInt64, difficulty: Difficulty = .normal, isFed: Bool = false
    ) {
        self.plan = plan
        self.importing = importing
        self.seed = seed
        self.difficulty = difficulty
        var world = World.newGame(layout: .archipelago, seed: seed, difficulty: difficulty, islandGame: true)
        guard var kit = IslandKit(world, plan: plan, importing: importing) else { return }
        var bot = PlayerBot(center: kit.home, tradesAtMarket: true, firstSteps: PlayerBot.guideSteps, midGame: .careful, luxury: plan)
        kit.keepMineSite(for: bot, in: &world)
        let year = Int(CalendarState.ticksPerYear)
        for tick in 1 ... (isFed ? Self.settledYears.upperBound : Self.years) * year {
            if tick.isMultiple(of: Self.turn) {
                if isFed, tick > 3 * year { Self.feed(&world, on: kit.home) }
                if kit.takeTurn(&world) { bot.takeTurn(&world) }
                note(world, tick: tick, isSettled: Self.settledYears.contains((tick - 1) / year + 1))
            }
            world.tick()
            isBankrupt = world.economy.gameOver
            if isBankrupt || (sixty != nil && tick >= Self.settledYears.upperBound * year) { break }
        }
        taps = kit.importTaps
    }

    /// Fills every hub on the home island up to 40 of each fed good.
    private static func feed(_ world: inout World, on home: Building) {
        let map = world.tileToIslandMap()
        for hub in world.goodsBuffers(of: .player) where hub.kind.hub != nil && map[hub.anchor] == map[home.anchor] {
            for good in fedGoods {
                let held = world.stockpiles[hub.id]?.quantity(of: good) ?? 0
                world.stockpiles[hub.id]?.deposit(good, amount: max(0, 40 - held))
            }
        }
    }

    private mutating func note(_ world: World, tick: Int, isSettled: Bool) {
        let count = world.residents(atLeast: .merchants)
        if firstMerchant == nil, count > 0 { firstMerchant = tick }
        if firstMerchant != nil { turnsInAge[world.age, default: 0] += 1 }
        if world.age >= .renaissance {
            if renaissance == nil { renaissance = tick }
            if forty == nil, count >= 40 { forty = tick }
            if sixty == nil, count >= 60 { sixty = tick }
        }
        guard isSettled else { return }
        merchants.sum += count
        merchants.count += 1
        let hubs = world.hubService().hubOf
        for house in world.buildings.values where house.owner == .player && house.kind == .house {
            guard let people = world.populations[house.id], people.tier == .citizens, people.population >= people.capacity else { continue }
            let missing = [Good.bread, .tools, .cloth, world.culture.luxury].filter { !world.hubHolds($0, hubs[house.id]?.hub) }
            guard !missing.isEmpty else { continue }
            luxuryOnly.count += 1
            if missing == [world.culture.luxury] { luxuryOnly.sum += 1 }
        }
    }

    /// One line for the sweep's report, times in minutes of play at 1×.
    var line: String {
        func minute(_ tick: Int?) -> String {
            tick.map { String(format: "%.1f", Double($0) / 600) } ?? "-"
        }
        let tapsAMinute = turnsInAge.sorted { $0.key < $1.key }
            .map { "\($0.key.rawValue):" + String(format: "%.1f", Double(taps[$0.key, default: 0] * 600) / Double($0.value * Self.turn)) }
        return "ISLAND_SWEEP seed=\(seed) difficulty=\(difficulty.rawValue) plan=\(plan.rawValue) import=\(importing.rawValue) "
            + "firstMerchant=\(minute(firstMerchant)) renaissance=\(minute(renaissance)) forty=\(minute(forty)) sixty=\(minute(sixty)) "
            + "bankrupt=\(isBankrupt) merchants=\(String(format: "%.1f", settledMerchants)) "
            + "luxuryOnly=\(String(format: "%.2f", heldByLuxuryAlone)) tapsPerMinute=\(tapsAMinute.joined(separator: ","))"
    }
}
