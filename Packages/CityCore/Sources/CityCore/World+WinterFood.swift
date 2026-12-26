import Foundation

/// Whether an island's food lasts a winter. Spec: `goods-and-production` /
/// The world knows whether food lasts the winter.
public struct WinterFood: Equatable, Sendable {
    /// The player's finished farms whose road reaches a store.
    public let farms: Int
    /// The people those farms feed in winter.
    public let feeds: Int
    /// The people living in the player's houses there.
    public let residents: Int
    /// Whether the stores and the farms cover every meal of a winter.
    public let lasts: Bool
    /// Whether winter costs the houses more food than summer already
    /// lacked, so that a hungry house may name it.
    public let isWinterTheMainCause: Bool
}

public extension World {
    /// What a winter does to `island`'s food. Speed-ups, blight and the way
    /// to the houses are left out. A read-only query that walks the
    /// buildings once; it never runs in a tick.
    func winterFood(on island: IslandID) -> WinterFood {
        let map = tileToIslandMap()
        let here = { (building: Building) in
            building.owner == .player && building.state == .operational
                && self.islandFor(building: building, tileToIsland: map) == island
        }
        let stores = goodsBuffers(of: .player).filter(here)
        let labels = roadGraph.componentLabels()
        let joined = roadNetworks(beside: stores)
        var farms = 0, residents = 0, mealFood = 0
        for building in buildings.values where here(building) {
            if building.kind == .farm, accessRoads(of: building).contains(where: { labels[$0].map(joined.contains) ?? false }) {
                farms += 1
            } else if building.kind == .house, let household = populations[building.id] {
                residents += Int(household.population)
                mealFood += household.consumption(of: .food, in: culture)
            }
        }

        let recipe = ProductionCatalog.recipe(for: .farm)
        let perCycle = recipe?.outputs[.food] ?? 0
        let summerCycle = Int(recipe?.cycleTicks ?? 1)
        // Crops take twice as long in winter.
        let winterCycle = 2 * summerCycle
        let season = Int(CalendarState.ticksPerSeason)
        let meals = Int(HousePopulation.consumptionIntervalTicks)

        let eaten = mealFood * (season / meals)
        let summerOutput = farms * perCycle * season / summerCycle
        // A farm delivers whole units, so each one's winter is rounded down.
        let winterOutput = farms * (perCycle * season / winterCycle)
        let stored = stores.reduce(0) { $0 + (stockpiles[$1.id]?.quantity(of: .food) ?? 0) }
        return WinterFood(
            farms: farms,
            feeds: farms * perCycle * meals * HousePopulation.residentsPerFood / winterCycle,
            residents: residents,
            lasts: stored + winterOutput >= eaten,
            isWinterTheMainCause: 2 * eaten <= 3 * summerOutput
        )
    }
}
