/// A felled tile of an island to settle, and the tick its tree stands again.
struct Regrowth: Codable, Hashable, Sendable {
    let tile: TileCoordinate
    let tick: UInt64
}

/// Spec: `forestry` / Old forest grows back.
extension World {
    /// Starts the wait for `tile`, just felled, when it lies on an island that
    /// is or was to settle.
    mutating func startRegrowth(at tile: TileCoordinate) {
        let toSettle = islandsToSettle
        guard !toSettle.isEmpty, let island = tileToIslandMap()[tile],
              toSettle.contains(where: { $0.islandID == island })
        else { return }
        endRegrowth(on: [tile])
        let regrowth = Regrowth(tile: tile, tick: tickCount &+ IslandStartCatalog.oldForestRegrowTicks)
        var regrowing = islandGame?.regrowing ?? []
        regrowing.append(regrowth)
        islandGame?.regrowing = regrowing
    }

    /// Something else stands on `tiles` now.
    mutating func endRegrowth(on tiles: [TileCoordinate]) {
        islandGame?.regrowing?.removeAll { tiles.contains($0.tile) }
    }

    /// Stands up the trees whose wait is over. One whose tile is no longer
    /// free grass is not tried again.
    mutating func regrowOldForest() {
        guard let regrowing = islandGame?.regrowing else { return }
        let now = tickCount
        for regrowth in regrowing where regrowth.tick <= now {
            let tile = regrowth.tile
            if terrain(at: tile) == .grass, occupiedTiles[tile] == nil {
                terrainGrid[tile.y * mapWidth + tile.x] = .forest
            }
        }
        islandGame?.regrowing?.removeAll { $0.tick <= now }
    }
}
