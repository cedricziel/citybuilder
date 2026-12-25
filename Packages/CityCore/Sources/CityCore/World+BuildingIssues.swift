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
    case noTreesInReach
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
    /// The first issue of each operational player house and producer, in
    /// the order a player has to fix them. A read-only query: it never
    /// touches simulation state.
    func buildingIssues() -> [EntityID: BuildingIssue] {
        buildingIssues(tileToIsland: tileToIslandMap(), service: hubService())
    }

    internal func buildingIssues(tileToIsland: [TileCoordinate: IslandID], service: HubService) -> [EntityID: BuildingIssue] {
        let components = roadComponents()
        let storageComponents = Set(goodsBuffers(of: .player).compactMap { buffer -> Int? in
            guard buffer.state == .operational else { return nil }
            let footprint = buffer.footprint
            return anyAdjacentRoad(anchor: buffer.anchor, footprint: footprint).flatMap { components[$0] }
        })
        let marketComponents = Set(service.hubs.filter { $0.owner == .player }.flatMap { hub in
            adjacentRoads(anchor: hub.anchor, footprint: hub.footprint).compactMap { components[$0] }
        })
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
            let recipe = Self.activeRecipe(of: building)
            guard building.kind == .house || recipe != nil else { continue }
            let footprint = building.footprint
            guard let road = anyAdjacentRoad(anchor: building.anchor, footprint: footprint) else {
                issues[building.id] = .noRoad
                continue
            }
            let lacksForest = building.kind == .lumberjackHut
                && firstForestInCatchment(of: building.kind, anchor: building.anchor) == nil
            if lacksForest {
                issues[building.id] = .noTreesInReach
                continue
            }
            if building.kind == .house {
                if service.hubOf[building.id] != nil {
                    issues[building.id] = shortageIssue(of: building)
                } else {
                    // Any of its roads will do, so all of them count.
                    let reachesMarket = adjacentRoads(anchor: building.anchor, footprint: footprint)
                        .contains { components[$0].map(marketComponents.contains) ?? false }
                    issues[building.id] = reachesMarket ? .noMarketInReach : .noRoadToMarket
                }
                continue
            }
            guard let component = components[road], storageComponents.contains(component) else {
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

    /// Connected-component label of every road tile.
    private func roadComponents() -> [TileCoordinate: Int] {
        var labels: [TileCoordinate: Int] = [:]
        var next = 0
        for start in roadGraph.roadTiles where labels[start] == nil {
            var stack = [start]
            labels[start] = next
            while let tile = stack.popLast() {
                for neighbor in roadGraph.adjacency[tile] ?? [] where labels[neighbor] == nil {
                    labels[neighbor] = next
                    stack.append(neighbor)
                }
            }
            next += 1
        }
        return labels
    }
}
