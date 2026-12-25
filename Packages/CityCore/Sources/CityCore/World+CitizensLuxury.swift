import Foundation

/// The citizens' houses that may keep a unit of the luxury, noted while the
/// population system visits them. Spec: `population-and-needs` / Citizens keep
/// one of their luxury.
struct LuxuryTakers {
    /// Hubs whose luxury is for merchants and for houses that lack nothing else to join them.
    private var spokenFor: Set<EntityID> = []
    private var waiting: [(house: Building, hub: EntityID)] = []

    var served: [(house: Building, hub: EntityID)] {
        waiting.filter { !spokenFor.contains($0.hub) }
    }

    mutating func note(_ house: Building, _ pop: HousePopulation, luxury: Good, missing: [Good]?, hub: EntityID) {
        if pop.tier == .merchants || missing?.allSatisfy({ $0 == luxury }) == true {
            spokenFor.insert(hub)
        } else if pop.tier == .citizens, pop.population > 0, pop.stock(of: luxury) == 0 {
            waiting.append((house, hub))
        }
    }
}

extension World {
    /// What a citizens' house pays on top for each resident while it keeps
    /// its luxury, half of the step to the merchants' tax.
    static let citizensLuxuryTax: Int64 = 1

    /// Whether a citizens' house of an island game has a unit of the luxury.
    func keepsLuxury(_ pop: HousePopulation, owner: Owner) -> Bool {
        isIslandGame && owner == .player && pop.tier == .citizens && pop.stock(of: culture.luxury) > 0
    }

    /// Hands each citizens' house without the luxury one unit from its hub, in entity ID order.
    mutating func serveCitizensLuxury(_ takers: LuxuryTakers, events: inout [WorldEvent]) {
        for (house, hub) in takers.served where hubHolds(culture.luxury, hub) {
            stockpiles[hub]?.withdraw(culture.luxury, amount: 1)
            populations[house.id]?.addStock(culture.luxury, amount: 1)
            thankTheShip(house, events: &events)
        }
    }
}
