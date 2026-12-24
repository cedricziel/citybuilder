import CityCore

/// What the iPhone's stocks panel lists first. Spec: `platform-shells` / The stocks panel shows
/// what matters first.
extension WorldSnapshot {
    /// The goods the houses of the player on `island` need, and the player's buildings there take in.
    func goodsInUse(onIsland island: IslandID) -> Set<Good> {
        var goods: Set<Good> = []
        for building in buildings.values where building.owner == .player && self.island(at: building.anchor) == island {
            if let house = housePopulations[building.id] { goods.formUnion(house.tier.needs(in: culture)) }
            if let recipe = ProductionCatalog.recipe(for: building.kind) { goods.formUnion(recipe.inputs.keys) }
        }
        return goods
    }
}
