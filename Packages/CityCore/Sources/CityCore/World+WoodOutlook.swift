/// What keeps a lumberjack in trees. Spec: `forestry` / What keeps a
/// lumberjack in trees.
public enum WoodOutlook: Hashable, Sendable {
    /// A forester of its owner can grow a tree in its reach.
    case forester
    /// A forester's ground overlaps its reach, but no tree can grow there.
    case foresterWithoutRoom
    /// Felled trees come back by themselves.
    case regrows
    /// Its trees run out.
    case runsOut
}

extension World {
    /// The outlook of a lumberjack of `owner` at `anchor`, built or not.
    /// Read-only.
    public func woodOutlook(anchor: TileCoordinate, owner: Owner) -> WoodOutlook {
        woodOutlook(anchor: anchor, owner: owner, foresters: planters(), tileToIsland: tileToIslandMap())
    }

    /// The outlook of every player lumberjack.
    func woodOutlooks(tileToIsland: [TileCoordinate: IslandID]) -> [EntityID: WoodOutlook] {
        let foresters = planters()
        let huts = buildings.values.filter { $0.kind == .lumberjackHut && $0.owner == .player }
        return Dictionary(uniqueKeysWithValues: huts.map { hut in
            (hut.id, woodOutlook(anchor: hut.anchor, owner: hut.owner, foresters: foresters, tileToIsland: tileToIsland))
        })
    }

    /// Every forester, standing or being built.
    func planters() -> [Building] {
        buildings.values.filter { Self.isPlanter($0.kind) }
    }

    func woodOutlook(
        anchor: TileCoordinate, owner: Owner, foresters: [Building], tileToIsland: [TileCoordinate: IslandID]
    ) -> WoodOutlook {
        let own = foresters.filter { $0.owner == owner }
        let footprint = BuildingCatalog.spec(for: .lumberjackHut).footprint.tiles(anchor: anchor)
        let isShared: (TileCoordinate) -> Bool = { tile in
            !footprint.contains(tile) && own.contains { isInCatchment(tile, of: $0.kind, anchor: $0.anchor) }
        }
        var shares = false
        var canGrow = false
        visitCatchment(of: .lumberjackHut, anchor: anchor, where: isShared) { tile in
            shares = true
            canGrow = isUnoccupiedForest(tile)
                || (terrain(at: tile) == .grass && !isTaken(tile)
                    && tileToIsland[tile].map { self.owner(ofIsland: $0) } == owner)
            return !canGrow
        }
        if canGrow { return .forester }
        if let island = tileToIsland[anchor], islandsToSettle.contains(where: { $0.islandID == island }) {
            return .regrows
        }
        return shares ? .foresterWithoutRoom : .runsOut
    }
}
