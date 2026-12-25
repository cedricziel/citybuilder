/// Waiting building sites and their island's stores. Spec:
/// `buildings-and-construction` / A waiting site draws on the island's
/// stores, Waiting sites come before workshops and houses.
extension World {
    /// Each waiting site, oldest first, takes what it still misses from the
    /// stores, as placing it did. Runs before anything else leaves a store.
    mutating func serveWaitingSites(events: inout [WorldEvent]) {
        let waiting = buildings.values
            .filter { $0.state == .constructing && $0.constructionState == .waitingForMaterials }
            .sorted { $0.id.raw < $1.id.raw }
        guard !waiting.isEmpty else { return }
        let inbound = InboundGoods(carriers.values)
        for var site in waiting {
            var missing: [Good: Int] = [:]
            for (good, need) in BuildingCatalog.spec(for: site.kind).materialCost {
                missing[good] = need - (site.materialsDelivered[good] ?? 0) - inbound.count(of: good, to: site.id)
            }
            let taken = deductMaterialsPartial(cost: missing, for: site).delivered.filter { $0.value > 0 }
            guard !taken.isEmpty else { continue }
            site.materialsDelivered.merge(taken, uniquingKeysWith: +)
            events.append(.materialsDeducted(building: site.id, cost: taken))
            if site.hasAllMaterials {
                site.constructionState = .actively
                events.append(.constructionStarted(building: site.id))
            }
            buildings[site.id] = site
        }
    }
}
