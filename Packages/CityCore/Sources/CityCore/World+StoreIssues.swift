import Foundation

/// The road issues of the kinds that hold goods and make none, ports among them. Spec: `warehouses-and-logistics`
/// / Buildings report why they are idle.
extension World {
    static let storeKinds: Set<BuildingKind> = [.warehouse, .granary, .marketplace]
    /// Where the goods of a warehouse or granary are of use to the town.
    static let townKinds: Set<BuildingKind> = [.townCenter, .marketplace, .port]

    /// The stores a warehouse's or granary's road has to reach.
    func townStores() -> [Building] {
        goodsBuffers(of: .player).filter { $0.state == .operational && Self.townKinds.contains($0.kind) }
    }

    /// What a port, warehouse, granary or marketplace lacks, nil while its road serves it.
    /// `townNetworks` are the road networks beside `townStores`.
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
        let wanted = isMarket ? roadNetworks(beside: marketSuppliers(of: store, roads: roads) { service }) : townNetworks
        guard !isBeside(roads, networks: wanted) else { return nil }
        return isMarket ? .nothingToStock : .noRoadToTown
    }

    /// What can fill `market` by road: the stores its carriers restock from and the workshops
    /// that make what houses need. Another marketplace counts only with goods to spare.
    ///
    /// With `roads`, it looks no further than it must to tell whether they are joined: the hub
    /// service is asked for only where another marketplace shares them and nothing else does.
    /// Without, it lists everything.
    func marketSuppliers(of market: Building, roads: AccessRoads?, service: () -> HubService) -> [Building] {
        func isJoined(_ source: Building) -> Bool {
            roads.map { joinedRoads($0, accessRoads(of: source)) != nil } ?? false
        }
        let sources = restockSources(for: market)
        let stores = sources.filter { $0.kind != .marketplace }
        if stores.contains(where: isJoined) { return stores }
        let awaited = Set(HouseTier.allNeeds(in: culture(of: market.owner)))
        let feeders = stores + buildings.values.filter { building in
            building.owner == market.owner && building.state == .operational
                && Self.activeRecipe(of: building)?.outputs.keys.contains(where: awaited.contains) == true
        }
        if feeders.contains(where: isJoined) { return feeders }
        let others = sources.filter { $0.kind == .marketplace && (roads == nil || isJoined($0)) }
        guard !others.isEmpty else { return feeders }
        let reserves = hubReserves(service: service())
        return feeders + others.filter { other in
            Good.allCases.contains { spare($0, in: other.id, reserves: reserves) > 0 }
        }
    }
}
