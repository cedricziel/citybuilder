import Foundation

/// Spec: `calendar-and-events`.
public enum Season: Int, CaseIterable, Codable, Hashable, Sendable {
    case spring, summer, autumn, winter

    /// The case's name. Spelled out here and in the keys below: turning a case into text by
    /// reflection stalled the main thread for over a second the first time (#946).
    public var name: String {
        switch self {
        case .spring: "spring"
        case .summer: "summer"
        case .autumn: "autumn"
        case .winter: "winter"
        }
    }

    public var nameKey: String {
        "season.\(name)"
    }

    var next: Season {
        Season(rawValue: rawValue + 1) ?? .spring
    }
}

public struct GameDate: Hashable, Sendable {
    public let year: Int
    public let season: Season

    public init(year: Int, season: Season) {
        self.year = year
        self.season = season
    }
}

/// Only the start year is stored; the date is derived from the tick
/// count so the two can never disagree. `isActive` gates seasonal
/// farming and history events (design D2).
public struct CalendarState: Codable, Hashable, Sendable {
    public static let ticksPerSeason: UInt64 = 600
    public static let ticksPerYear: UInt64 = ticksPerSeason * 4

    public var startYear: Int
    public var isActive: Bool

    public init(startYear: Int, isActive: Bool) {
        self.startYear = startYear
        self.isActive = isActive
    }

    public static let inactive = CalendarState(startYear: 1200, isActive: false)

    public func date(atTick tick: UInt64) -> GameDate {
        let season = Season(rawValue: Int((tick / Self.ticksPerSeason) % 4)) ?? .spring
        return GameDate(year: startYear + Int(tick / Self.ticksPerYear), season: season)
    }
}

public enum HistoryEvent: Int, CaseIterable, Hashable, Sendable {
    case bountifulHarvest, tradeCaravan, travellingScholar, ratsInTheGranary

    public var isHarmful: Bool {
        self == .ratsInTheGranary
    }

    private var name: String {
        switch self {
        case .bountifulHarvest: "bountifulHarvest"
        case .tradeCaravan: "tradeCaravan"
        case .travellingScholar: "travellingScholar"
        case .ratsInTheGranary: "ratsInTheGranary"
        }
    }

    public var titleKey: String {
        "history.\(name).title"
    }

    /// The event's text, with the amounts the simulation applies.
    public var message: GameMessage {
        let key = "history.\(name).text"
        return switch self {
        case .bountifulHarvest: GameMessage(key, ["food": .int(World.harvestFood)])
        case .tradeCaravan: GameMessage(key, ["payment": .money(World.caravanPayment)])
        case .travellingScholar: GameMessage(key, ["knowledge": .int(World.scholarKnowledge)])
        case .ratsInTheGranary: GameMessage(key)
        }
    }
}

extension World {
    static let harvestFood = 8
    static let caravanPayment: Int64 = 150
    static let scholarKnowledge = 20

    public var date: GameDate {
        calendar.date(atTick: tickCount)
    }

    var isCropWinter: Bool {
        calendar.isActive && date.season == .winter
    }

    /// The event for the start of `year`, decided from the seed and the
    /// year alone so the world's own RNG is never consumed (design D4).
    public func historyEvent(forYear year: Int) -> HistoryEvent? {
        var rng = DeterministicRNG(seed: seed &+ UInt64(truncatingIfNeeded: year) &* 0x9E37_79B9_7F4A_7C15)
        guard rng.next() % 100 < difficulty.eventChancePercent else { return nil }
        // Harmful events are weighted by difficulty (design D2 of
        // `add-difficulty-and-goals`).
        let weighted = HistoryEvent.allCases.flatMap { event in
            Array(repeating: event, count: event.isHarmful ? difficulty.harmfulEventWeight : 1)
        }
        return weighted[Int(rng.next() % UInt64(weighted.count))]
    }

    public mutating func applyHistoryEvent(_ event: HistoryEvent) {
        switch event {
        case .bountifulHarvest:
            guard let buffer = goodsBuffers(of: .player).first(where: { $0.state == .operational }),
                  var stockpile = stockpiles[buffer.id]
            else { return }
            stockpile.deposit(.food, amount: Self.harvestFood)
            stockpiles[buffer.id] = stockpile
        case .tradeCaravan:
            economy.credit(Self.caravanPayment)
        case .travellingScholar:
            research.knowledge += Self.scholarKnowledge
        case .ratsInTheGranary:
            for store in playerFoodStores {
                stockpiles[store.id]?.withdraw(.food, amount: store.food / 2)
            }
        }
    }

    mutating func runCalendarSystem(events: inout [WorldEvent]) {
        guard tickCount > 0, tickCount.isMultiple(of: CalendarState.ticksPerSeason) else { return }
        let today = date
        events.append(.seasonChanged(today.season))
        market = MarketLedger()
        for index in rivals.indices {
            rivals[index].market = MarketLedger()
        }
        runRegularDelivery(events: &events)
        guard calendar.isActive, tickCount.isMultiple(of: CalendarState.ticksPerYear),
              let event = historyEvent(forYear: today.year),
              event != .ratsInTheGranary || playerFoodStores.contains(where: { $0.food >= 2 })
        else { return }
        applyHistoryEvent(event)
        events.append(.historyEvent(event))
    }

    /// Every operational player store but the granaries, which rats skip.
    private var playerFoodStores: [(id: EntityID, food: Int)] {
        goodsBuffers(of: .player).filter { $0.state == .operational && $0.kind != .granary }.map {
            ($0.id, stockpiles[$0.id]?.quantity(of: .food) ?? 0)
        }
    }
}
