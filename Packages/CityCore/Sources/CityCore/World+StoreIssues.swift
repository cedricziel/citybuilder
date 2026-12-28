import Foundation

/// The road issues of the kinds that hold goods and make none, ports among them. Spec: `warehouses-and-logistics`
/// / Buildings report why they are idle.
extension World {
    static let storeKinds: Set<BuildingKind> = [.warehouse, .granary, .marketplace]
    /// Where the goods of a warehouse or granary are of use to the town.
    static let townKinds: Set<BuildingKind> = [.townCenter, .marketplace, .port]

    /// What a port, warehouse, granary or marketplace lacks, nil while its road serves it.
    /// `townNetworks` are the road networks beside its owner's `townKinds`.
    func storeIssue(
        of store: Building, townNetworks: Set<Int>, service: HubService, tileToIsland: [TileCoordinate: IslandID]
    ) -> BuildingIssue? {
        // A port without a road reads "No road" on the map already.
        if store.kind == .port {
            return isCutOffPort(store, tileToIsland: tileToIsland) ? .noRouteToStorage : nil
        }
        let roads = accessRoads(of: store)
        guard roads.first != nil else { return .noRoad }
        let isMarket = store.kind == .marketplace
        let wanted = isMarket ? roadNetworks(beside: marketSuppliers(of: store) { service }) : townNetworks
        let labels = roadGraph.componentLabels()
        guard !roads.contains(where: { labels[$0].map(wanted.contains) ?? false }) else { return nil }
        return isMarket ? .nothingToStock : .noRoadToTown
    }

    /// What can fill `market` by road: the stores its carriers restock from, another marketplace
    /// among them only with goods to spare, and the workshops that make what houses need.
    /// `service` is asked for only where another marketplace stands.
    func marketSuppliers(of market: Building, service: () -> HubService) -> [Building] {
        var reserves: [EntityID: [Good: Int]]?
        let stores = restockSources(for: market).filter { source in
            guard source.kind == .marketplace else { return true }
            let kept = reserves ?? hubReserves(service: service())
            reserves = kept
            return Good.allCases.contains { spare($0, in: source.id, reserves: kept) > 0 }
        }
        let workshops = buildings.values.filter { building in
            building.owner == market.owner && building.state == .operational
                && Self.activeRecipe(of: building)?.outputs.keys.contains { awaitedByHouses($0, owner: market.owner) } == true
        }
        return stores + workshops
    }
}
