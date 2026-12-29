import Foundation

public extension World {
    /// The town is past the first hour, whatever it has lost since: it has or had merchants,
    /// citizens live in many of its houses, or it is older than the kept history and has moved on
    /// from how a game starts. A few citizens' houses are no sign of it, since a first house becomes
    /// citizens by itself. Spec: `platform-shells` / A first step stays met.
    var isPastFirstSteps: Bool {
        if hasHad(.merchants) { return true }
        let citizenHouses = populations(of: .player).filter { $0.tier >= .citizens && $0.population > 0 }
        if citizenHouses.count >= 10 { return true }
        // A game can start in a later age with its research, so this counts for old towns only.
        // The age of the town, not of its history: an old save starts recording when it loads.
        guard tickCount >= UInt64(StatisticsHistory.capacity) * CalendarState.ticksPerSeason else { return false }
        let granted = Set(World.initialResearch(for: age).researched)
        return age > .medieval || !granted.isSuperset(of: research.researched)
    }
}

extension World {
    /// Residents at `tier` or above now, or in a kept season.
    func hasHad(_ tier: HouseTier) -> Bool {
        residents(atLeast: tier) > 0
            || statistics.seasons.contains { record in record.residents.contains { $0.key >= tier && $0.value > 0 } }
    }
}
