import Foundation

/// Placement-time material-cost helpers. Lives in its own file so the
/// World struct body stays under SwiftLint's `type_body_length` ceiling.
/// Spec: `add-build-materials-cost` (buildings-and-construction,
/// warehouses-and-logistics).
public extension World {
    /// Building kinds whose stockpiles back placement material checks and
    /// the snapshot's island totals: every store and the shipyard, not
    /// the producers' in-transit output buffers.
    static let placementBufferKinds: Set<BuildingKind> = [
        .warehouse, .port, .shipyard, .townCenter, .granary
    ]

    /// A store whose stock building sites can draw on: not one on fire.
    static func givesMaterials(_ building: Building) -> Bool {
        placementBufferKinds.contains(building.kind) && building.state != .burning
    }

    /// The island a `kind` placed at `anchor` belongs to, the one that pays
    /// for it: that of its footprint's first land tile, by `y`, then by `x`.
    /// The anchor of a port or shipyard may lie over water.
    func islandID(
        for kind: BuildingKind,
        at anchor: TileCoordinate,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> IslandID? {
        Self.island(under: BuildingCatalog.spec(for: kind).footprint, at: anchor, tileToIsland: tileToIsland)
    }

    /// Sum of goods across every goods-buffer building (warehouse,
    /// port, shipyard, town center) on the island, plus any virtual
    /// `testMaterialCredits`. Empty without an island.
    func islandStockpile(
        on islandID: IslandID?,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> [Good: Int] {
        guard let islandID else { return [:] }
        var totals: [Good: Int] = [:]
        for (id, building) in buildings where Self.givesMaterials(building) {
            guard buildingIsOnIsland(building, islandID: islandID, tileToIsland: tileToIsland),
                  let stockpile = stockpiles[id]
            else { continue }
            for (good, amount) in stockpile.contents where amount > 0 {
                totals[good, default: 0] += amount
            }
        }
        for (good, amount) in testMaterialCredits where amount > 0 {
            totals[good, default: 0] += amount
        }
        return totals
    }

    /// Tile-to-island map used to scope placement lookups to a single
    /// island. Served from `IslandMapCache`, which only rescans when the
    /// water mask changes.
    func tileToIslandMap() -> [TileCoordinate: IslandID] {
        IslandMapCache.shared.map(width: mapWidth, height: mapHeight, terrain: terrainGrid)
    }
}

extension World {
    static func island(
        under footprint: Footprint,
        at anchor: TileCoordinate,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> IslandID? {
        footprint.tiles(anchor: anchor).lazy.compactMap { tileToIsland[$0] }.first
    }

    /// Returns per-good shortfall (need − have) for the given recipe
    /// against the island. A good is considered satisfiable when either
    /// (a) the island's goods buffers hold enough or (b) at least one
    /// operational producer on the island outputs it
    /// (`add-construction-stalls`: queueable). Empty result means the
    /// placement can proceed — possibly entering the
    /// waiting-for-materials substate. Per spec
    /// `buildings-and-construction` / "canPlace allowed when production
    /// exists".
    func materialShortfall(
        cost: [Good: Int],
        island islandID: IslandID?,
        tileToIsland map: [TileCoordinate: IslandID]
    ) -> [Good: Int] {
        let availability = islandStockpile(on: islandID, tileToIsland: map)
        var shortfall: [Good: Int] = [:]
        for (good, need) in cost {
            let have = availability[good] ?? 0
            guard have < need else { continue }
            if let islandID, producesGood(onIsland: islandID, good: good, tileToIsland: map) {
                // A producer covers this good — placement is allowed,
                // the building will queue on the missing units.
                continue
            }
            shortfall[good] = need - have
        }
        return shortfall
    }

    /// True when at least one operational producer anchored on the
    /// given island has a recipe that outputs `good`. The producer's
    /// stockpile is irrelevant — current emptiness is what makes the
    /// placement queueable rather than satisfied.
    public func producesGood(
        onIsland islandID: IslandID,
        good: Good,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> Bool {
        buildings.values.contains { makes($0, good, onIsland: islandID, tileToIsland: tileToIsland) }
    }

    /// The producers `producesGood` counts, oldest first.
    public func producers(
        of good: Good,
        onIsland islandID: IslandID,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> [Building] {
        buildings.values
            .filter { makes($0, good, onIsland: islandID, tileToIsland: tileToIsland) }
            .sorted { $0.id.raw < $1.id.raw }
    }

    private func makes(
        _ building: Building,
        _ good: Good,
        onIsland islandID: IslandID,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> Bool {
        building.state == .operational
            && ProductionCatalog.recipe(for: building.kind)?.outputs[good] ?? 0 > 0
            && buildingIsOnIsland(building, islandID: islandID, tileToIsland: tileToIsland)
    }

    /// Withdraws as much of `cost` as `building`'s island can supply from its
    /// goods-buffer buildings, sorted by Manhattan distance (v0
    /// stand-in for true road-graph distance), tiebreak ascending
    /// `EntityID`. Returns what each store gave, for an undo, and the per-good
    /// actually-taken map so
    /// `applyPlace` can seed `Building.materialsDelivered` and decide
    /// whether the placement enters the waiting substate. Spec design
    /// D3 (`add-construction-stalls`) — when the island falls short,
    /// the caller proceeds with a partial deduction.
    mutating func deductMaterialsPartial(
        cost: [Good: Int],
        for building: Building
    ) -> MaterialDraw {
        var draw = MaterialDraw()
        let tileToIsland = tileToIslandMap()
        guard let islandID = islandFor(building: building, tileToIsland: tileToIsland) else { return draw }
        let sortedBuffers = sortedGoodsBuffers(
            islandID: islandID,
            anchor: building.anchor,
            tileToIsland: tileToIsland
        )
        for good in Good.allCases {
            guard let needed = cost[good], needed > 0 else { continue }
            draw.delivered[good] = withdraw(good: good, amount: needed, from: sortedBuffers, into: &draw)
        }
        return draw
    }

    private mutating func withdraw(
        good: Good,
        amount: Int,
        from sortedBuffers: [EntityID],
        into draw: inout MaterialDraw
    ) -> Int {
        var remaining = amount
        for bufferID in sortedBuffers where remaining > 0 {
            guard var stockpile = stockpiles[bufferID] else { continue }
            let taken = stockpile.withdraw(good, amount: remaining)
            stockpiles[bufferID] = stockpile
            if taken > 0 { draw.fromStores[bufferID, default: [:]][good] = taken }
            remaining -= taken
        }
        // Virtual test credits absorb any remaining shortfall — see
        // `seedUnlimitedTestInventory` on World+Fixture for the
        // reasoning. In production code with no credits granted,
        // this never executes.
        if remaining > 0, let credit = testMaterialCredits[good], credit > 0 {
            let take = min(remaining, credit)
            testMaterialCredits[good] = credit - take
            remaining -= take
        }
        return amount - remaining
    }

    private func sortedGoodsBuffers(
        islandID: IslandID,
        anchor: TileCoordinate,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> [EntityID] {
        buildings
            .filter { Self.givesMaterials($0.value) }
            .filter { _, building in
                buildingIsOnIsland(building, islandID: islandID, tileToIsland: tileToIsland)
            }
            // Granaries last, though they hold no building material today.
            .sorted { lhs, rhs in
                let left = (Self.drawRank(lhs.value), manhattan(anchor, lhs.value.anchor), lhs.key.raw)
                let right = (Self.drawRank(rhs.value), manhattan(anchor, rhs.value.anchor), rhs.key.raw)
                return left < right
            }
            .map(\.key)
    }

    /// True when any tile in `building`'s footprint resolves to the
    /// island. Used by canPlace + applyPlace's deduction loop.
    func buildingIsOnIsland(
        _ building: Building,
        islandID: IslandID,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> Bool {
        let footprint = building.footprint
        for tile in footprint.tiles(anchor: building.anchor) where tileToIsland[tile] == islandID {
            return true
        }
        return false
    }

    private func manhattan(_ lhs: TileCoordinate, _ rhs: TileCoordinate) -> Int {
        abs(lhs.x - rhs.x) + abs(lhs.y - rhs.y)
    }
}

/// What a placement drew for its materials.
struct MaterialDraw {
    var delivered: [Good: Int] = [:]
    var fromStores: [EntityID: [Good: Int]] = [:]
}
