/// Waiting building sites and their island's stores. Spec:
/// `buildings-and-construction` / A waiting site draws on the island's
/// stores, Waiting sites come before workshops and houses.
extension World {
    /// Each waiting site, oldest first, takes what it still misses from the
    /// stores, as placing it did. Runs before anything else leaves a store.
    mutating func serveWaitingSites(events: inout [WorldEvent]) {
        let waiting = buildings.values
            .filter(\.isWaitingForMaterials)
            .sorted { $0.id.raw < $1.id.raw }
        guard !waiting.isEmpty else { return }
        let inbound = InboundGoods(carriers.values)
        for var site in waiting {
            var missing: [Good: Int] = [:]
            for good in BuildingCatalog.spec(for: site.kind).materialCost.keys {
                missing[good] = unsent(good, to: site, inbound: inbound)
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

    /// Whether a site placed before `site` on its island still waits for `good`, and so is served
    /// first. Spec: `platform-shells` / A waiting site's card says what helps.
    public func olderSiteWaits(for good: Good, than site: Building) -> Bool {
        let map = tileToIslandMap()
        guard let island = islandFor(building: site, tileToIsland: map) else { return false }
        let inbound = InboundGoods(carriers.values)
        return buildings.values.contains {
            $0.id.raw < site.id.raw && $0.isWaitingForMaterials
                && islandFor(building: $0, tileToIsland: map) == island && unsent(good, to: $0, inbound: inbound) > 0
        }
    }

    /// What `site` misses of `good` beyond what a carrier is bringing.
    private func unsent(_ good: Good, to site: Building, inbound: InboundGoods) -> Int {
        let need = BuildingCatalog.spec(for: site.kind).materialCost[good] ?? 0
        return need - (site.materialsDelivered[good] ?? 0) - inbound.count(of: good, to: site.id)
    }
}
