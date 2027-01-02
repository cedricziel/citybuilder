import Foundation

/// Why a building isn't doing its job. Spec: `warehouses-and-logistics`
/// / Buildings report why they are idle.
public enum BuildingIssue: Hashable, Sendable {
    case noRoad
    /// Its road doesn't reach a warehouse, port, town center or marketplace.
    case noRouteToStorage
    /// A house whose road reaches a market hub of its owner, but farther
    /// than that hub's radius (visible-distribution D10).
    case noMarketInReach
    /// A house whose road network reaches no market hub of its owner: a
    /// marketplace would not help, a connection does.
    case noRoadToMarket
    /// A warehouse or granary whose road reaches no town center, marketplace or port of its
    /// owner: what it holds stays where it is.
    case noRoadToTown
    /// A marketplace whose road reaches nothing that could fill it.
    case nothingToStock
    case noTreesInReach
    /// A lumberjack without a tree in reach, whose forester finds no ground there.
    case noRoomForTrees
    /// A forester's catchment holds no open grass.
    case noRoomToPlant
    case missingInputs([Good])
    /// Its own store is full of what it makes and no store, consumer or
    /// site has room for it, so it stopped. Names the good it holds most
    /// of (`per-good-storage`).
    case outputStuck(Good)
    /// A house is short of a need that binds it, for `intervals` of the
    /// `grace` consumption intervals it may wait (`decline-grace`).
    case runningShort(Good, intervals: Int, grace: Int)

    /// The shortage has outlasted the grace, so residents are leaving.
    public var isDeclining: Bool {
        if case let .runningShort(_, intervals, grace) = self { intervals >= grace } else { false }
    }
}

public extension World {
    /// The first issue of each operational player house, producer, port, warehouse, granary and
    /// marketplace, in the order a player has to fix them. A read-only query: it never
    /// touches simulation state.
    func buildingIssues() -> [EntityID: BuildingIssue] {
        buildingIssues(tileToIsland: tileToIslandMap(), service: hubService())
    }

    internal func buildingIssues(tileToIsland: [TileCoordinate: IslandID], service: HubService) -> [EntityID: BuildingIssue] {
        let stores = goodsBuffers(of: .player).filter { $0.state == .operational }
        let storageComponents = roadNetworks(beside: stores)
        let townComponents = roadNetworks(beside: townStores())
        let marketComponents = roadNetworks(beside: service.hubs.filter { $0.owner == .player })
        let foresters = planters()
        var issues: [EntityID: BuildingIssue] = [:]
        for building in buildings.values where building.owner == .player && building.state == .operational {
            // A forester needs no road and no route to storage.
            if Self.isPlanter(building.kind) {
                let isOpen = openGrass(for: building.owner, tileToIsland: tileToIsland)
                if firstInCatchment(of: building.kind, anchor: building.anchor, where: isOpen) == nil {
                    issues[building.id] = .noRoomToPlant
                }
                continue
            }
            if building.kind == .port || Self.storeKinds.contains(building.kind) {
                issues[building.id] = storeIssue(
                    of: building, townNetworks: townComponents, service: service, tileToIsland: tileToIsland
                )
                continue
            }
            let recipe = Self.activeRecipe(of: building)
            guard Self.needsRoad(building.kind), building.kind == .house || recipe != nil else { continue }
            let roads = accessRoads(of: building)
            guard roads.first != nil else {
                issues[building.id] = .noRoad
                continue
            }
            if let issue = forestIssue(of: building, foresters: foresters, tileToIsland: tileToIsland) {
                issues[building.id] = issue
                continue
            }
            if building.kind == .house {
                if service.hubOf[building.id] != nil {
                    issues[building.id] = shortageIssue(of: building)
                } else {
                    let reachesMarket = isBeside(roads, networks: marketComponents)
                    issues[building.id] = reachesMarket ? .noMarketInReach : .noRoadToMarket
                }
                continue
            }
            guard isBeside(roads, networks: storageComponents) else {
                issues[building.id] = .noRouteToStorage
                continue
            }
            guard let recipe, let issue = productionIssue(of: building.id, recipe: recipe) else { continue }
            issues[building.id] = issue
        }
        return issues
    }
}

extension World {
    /// What a lumberjack without a tree in reach lacks; nil while a forester
    /// will grow its next one.
    private func forestIssue(
        of building: Building, foresters: [Building], tileToIsland: [TileCoordinate: IslandID]
    ) -> BuildingIssue? {
        guard building.kind == .lumberjackHut,
              firstForestInCatchment(of: building.kind, anchor: building.anchor) == nil
        else { return nil }
        let outlook = woodOutlook(
            anchor: building.anchor, owner: building.owner, foresters: foresters, tileToIsland: tileToIsland
        )
        return switch outlook {
        case .forester: nil
        case .foresterWithoutRoom: .noRoomForTrees
        case .regrows, .runsOut: .noTreesInReach
        }
    }

    /// The binding need of a house with residents that has been short the
    /// longest, ties in the tier's order of needs.
    private func shortageIssue(of building: Building) -> BuildingIssue? {
        guard let pop = populations[building.id], pop.population > 0 else { return nil }
        let worst = bindingNeeds(of: pop.tier, for: building.owner, advancing: false)
            .filter { pop.shortIntervals(of: $0) > 0 }
            .max { pop.shortIntervals(of: $0) < pop.shortIntervals(of: $1) }
        return worst.map { .runningShort($0, intervals: pop.shortIntervals(of: $0), grace: declineGrace(of: pop.tier)) }
    }

    private func productionIssue(of id: EntityID, recipe: ProductionRecipe) -> BuildingIssue? {
        let stockpile = stockpiles[id] ?? Stockpile(capacity: 16)
        // A store full of its own output stops it whatever it is given,
        // so that comes before missing inputs.
        let made = Good.allCases.filter { recipe.outputs[$0] != nil }
        let full = recipe.outputs.contains { good, amount in stockpile.room(for: good) < amount }
        let most = made.max { stockpile.quantity(of: $0) < stockpile.quantity(of: $1) }
        if full, let most, stockpile.quantity(of: most) > 0 {
            return .outputStuck(most)
        }
        let missing = recipe.inputs
            .filter { good, amount in stockpile.quantity(of: good) < amount }
            .map(\.key)
            .sorted { $0.rawValue < $1.rawValue }
        if !missing.isEmpty { return .missingInputs(missing) }
        if full, let first = made.first {
            return .outputStuck(first)
        }
        return nil
    }
}
