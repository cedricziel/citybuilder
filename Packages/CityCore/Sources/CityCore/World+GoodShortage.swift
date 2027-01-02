/// The word that a family of merchants moved back down for want of a good.
/// An island game's luxury has its own, in `World+LuxuryShortage.swift`.
/// Spec: `population-and-needs` / A good that costs a family its standing is
/// reported.
public extension World {
    /// Whether the player's stores hold `good` or a route brings it home: then
    /// there is nothing to tell about it.
    func townGets(_ good: Good) -> Bool {
        storesHold(good) || (good == culture.luxury ? shipsLuxuryHome : shipsHome { $0 == good })
    }
}

extension World {
    /// A good is told no sooner than this after its last notice.
    static let shortageRetellTicks: UInt64 = 6000
    /// No notice follows another sooner than this, so one shortage doesn't
    /// tell all its goods in a row.
    static let shortageQuietTicks = CalendarState.ticksPerSeason

    /// Reports the first good `family` was short of past its grace that no
    /// store holds and no route brings. Nothing when it also went hungry,
    /// which has its own word.
    mutating func noteLostGood(_ house: Building, family: HousePopulation, events: inout [WorldEvent]) {
        guard house.owner == .player else { return }
        let grace = declineGrace(of: family.tier)
        // In the order the goods are told: the tier's needs, then the luxury.
        let short = bindingNeeds(of: family.tier, for: house.owner, advancing: false)
            .filter { family.shortIntervals(of: $0) >= grace }
        let told = toldShortages ?? [:]
        guard !short.contains(.food), tickCount >= told.values.map({ $0 + Self.shortageQuietTicks }).max() ?? 0,
              let good = short.first(where: isWorthTelling),
              tickCount >= told[good.rawValue].map({ $0 + Self.shortageRetellTicks }) ?? 0
        else { return }
        markShortageTold(good)
        events.append(.familyLostGood(house: house.id, good: good))
    }

    mutating func markShortageTold(_ good: Good) {
        var told = toldShortages ?? [:]
        told[good.rawValue] = tickCount
        toldShortages = told
    }

    private func isWorthTelling(_ good: Good) -> Bool {
        !(good == culture.luxury && isIslandGame) && !townGets(good)
    }
}
