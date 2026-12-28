import Foundation

/// The road missing between a building and what it needs one for. Spec:
/// `road-network` / The missing road link of a building.
public struct RoadGap: Equatable, Sendable {
    public struct Target: Equatable, Sendable {
        public let id: EntityID
        public let kind: BuildingKind
    }

    /// A tile of the way on which a road is refused.
    public struct Blocked: Equatable, Sendable {
        public let tile: TileCoordinate
        public let reason: PlacementRejection
    }

    /// The tiles to build, from the building's side, blocked ones among
    /// them. Empty when there is no way of `maximumTiles` at most.
    public let tiles: [TileCoordinate]
    /// The roads beside the building now, row by row; often none.
    public let ownRoad: [TileCoordinate]
    /// The road network to reach, row by row.
    public let joinedRoad: [TileCoordinate]
    /// The store or market hub the way leads to.
    public let target: Target
    /// What `tiles` cost to build.
    public let cost: Int64
    /// Empty when every tile may be built.
    public let blocked: [Blocked]

    /// The longest way offered.
    public static let maximumTiles = 60
}

public extension World {
    /// The shortest missing link of a player building with a road problem:
    /// no road beside it, no route to storage, or no road to a market. Nil
    /// without such a problem, or with nothing on its island to link to. A
    /// read-only query, for a tap: it never runs in a tick.
    func roadGap(of id: EntityID) -> RoadGap? {
        guard let building = buildings[id], building.owner == .player,
              building.kind != .road, building.kind != .ruins
        else { return nil }
        let map = tileToIslandMap()
        guard let island = islandFor(building: building, tileToIsland: map) else { return nil }
        let targets = roadTargets(of: building).filter { islandFor(building: $0, tileToIsland: map) == island }
        let own = accessRoads(of: building)
        let labels = roadGraph.componentLabels()
        let wanted = roadNetworks(beside: targets)
        guard !targets.isEmpty, hasRoadProblem(building, roads: own, reaching: wanted, tileToIsland: map)
        else { return nil }

        let joinable = Set(labels.filter { wanted.contains($0.value) }.keys)
        let ownRoad = Self.rowByRow(tiles(ofNetworks: Set(own.compactMap { labels[$0] }), labels: labels))
        var search = RoadGapSearch(world: self, island: island, tileToIsland: map)
        var goals = joinable
        if joinable.isEmpty {
            // No target has a road yet: a tile beside one is the goal.
            goals = Set(targets.flatMap { Self.tilesAround(anchor: $0.anchor, footprint: $0.footprint) })
        } else {
            goals.formUnion(freeTiles(besideRoadlessPorts: targets, search: search))
        }
        for road in ownRoad {
            search.start(at: road)
        }
        if own.first == nil {
            for tile in Self.tilesAround(anchor: building.anchor, footprint: building.footprint) {
                search.start(at: tile)
            }
        }
        let way = search.way(to: goals)
        // Without a way, name a road there is rather than a port's bare side.
        let end = way?.last ?? Self.nearest(of: joinable.isEmpty ? goals : joinable, to: building.anchor)
        guard let end, let target = Self.nearestBuilding(of: targets, on: end, world: self, labels: labels)
        else { return nil }
        let missing = (way ?? []).filter { !roadGraph.isConnected($0) }
        let joined = labels[end].map { tiles(ofNetworks: [$0], labels: labels) } ?? []
        return RoadGap(
            tiles: missing,
            ownRoad: ownRoad,
            joinedRoad: Self.rowByRow(joined),
            target: RoadGap.Target(id: target.id, kind: target.kind),
            cost: Int64(missing.count) * BuildingCatalog.spec(for: .road).cost,
            blocked: missing.compactMap { tile in
                search.rejection(at: tile).map { RoadGap.Blocked(tile: tile, reason: $0) }
            }
        )
    }
}

extension World {
    /// The stores a cut-off port must reach. Another port doesn't count.
    static let portRouteKinds: Set<BuildingKind> = [.townCenter, .marketplace, .warehouse]

    /// The buildings `building`'s road has to reach.
    private func roadTargets(of building: Building) -> [Building] {
        let targets = switch building.kind {
        case .house: operationalHubs().filter { $0.owner == .player }
        case .warehouse, .granary: townStores()
        case .marketplace: marketSuppliers(of: building, roads: nil) { hubService() }
        default: goodsBuffers(of: .player).filter { $0.state == .operational }
        }
        return targets.filter {
            $0.id != building.id && (building.kind != .port || Self.portRouteKinds.contains($0.kind))
        }
    }

    /// A port without a road is worth a link too: joined to it, a building
    /// has a store, and the port then reports that the town is not reached.
    /// No other store does, so a link to one would only look connected.
    private func freeTiles(besideRoadlessPorts targets: [Building], search: RoadGapSearch) -> [TileCoordinate] {
        targets
            .filter { $0.kind == .port && accessRoads(of: $0).first == nil }
            .flatMap { Self.tilesAround(anchor: $0.anchor, footprint: $0.footprint) }
            .filter { contains($0) && search.rejection(at: $0) == nil }
    }

    private func hasRoadProblem(
        _ building: Building, roads: AccessRoads, reaching wanted: Set<Int>,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> Bool {
        if roads.first == nil { return true }
        guard building.state == .operational, !Self.isPlanter(building.kind) else { return false }
        if building.kind == .port {
            return isCutOffPort(building, tileToIsland: tileToIsland)
        }
        return !isBeside(roads, networks: wanted) && (building.kind == .house || Self.storeKinds.contains(building.kind)
            || Self.activeRecipe(of: building) != nil)
    }

    /// An operational port with a road, on an island with a town center,
    /// marketplace or warehouse of the player's that none of its roads
    /// reaches. Spec: `warehouses-and-logistics` / A port cut off from the
    /// town reports it.
    func isCutOffPort(_ port: Building, tileToIsland: [TileCoordinate: IslandID]) -> Bool {
        guard port.kind == .port, port.state == .operational else { return false }
        let roads = accessRoads(of: port)
        guard roads.first != nil, let island = islandFor(building: port, tileToIsland: tileToIsland) else { return false }
        let stores = goodsBuffers(of: port.owner).filter {
            $0.state == .operational && Self.portRouteKinds.contains($0.kind)
                && islandFor(building: $0, tileToIsland: tileToIsland) == island
        }
        return !stores.isEmpty && !stores.contains { joinedRoads(roads, accessRoads(of: $0)) != nil }
    }

    private func tiles(ofNetworks networks: Set<Int>, labels: [TileCoordinate: Int]) -> [TileCoordinate] {
        labels.filter { networks.contains($0.value) }.map(\.key)
    }

    private static func rowByRow(_ tiles: [TileCoordinate]) -> [TileCoordinate] {
        tiles.sorted { ($0.y, $0.x) < ($1.y, $1.x) }
    }

    private static func distance(_ lhs: TileCoordinate, _ rhs: TileCoordinate) -> Int {
        abs(lhs.x - rhs.x) + abs(lhs.y - rhs.y)
    }

    private static func nearest(of tiles: Set<TileCoordinate>, to anchor: TileCoordinate) -> TileCoordinate? {
        tiles.min { (distance($0, anchor), $0.y, $0.x) < (distance($1, anchor), $1.y, $1.x) }
    }

    /// The target beside `road`'s network, or beside `road` itself while the
    /// target has none; the nearest of several, then the lowest ID.
    private static func nearestBuilding(
        of targets: [Building], on road: TileCoordinate, world: World, labels: [TileCoordinate: Int]
    ) -> Building? {
        targets.filter { target in
            if let network = labels[road] {
                return world.accessRoads(of: target).contains { labels[$0] == network }
            }
            return tilesAround(anchor: target.anchor, footprint: target.footprint).contains(road)
        }
        .min { (distance($0.anchor, road), $0.id.raw) < (distance($1.anchor, road), $1.id.raw) }
    }
}
