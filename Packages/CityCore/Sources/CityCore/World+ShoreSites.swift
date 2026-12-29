import Foundation

// Where a "Show me" lands. Spec: `sea-transport` / A place at the shore.

public extension World {
    /// The anchor of the free site for a port or shipyard with the shortest
    /// road to the island's town center, ties by `y`, then by `x`. Materials
    /// and money do not count, research does. Sites no road can reach come
    /// last. Looks at the whole coast, so ask on a tap, not every frame.
    func freeShoreSite(for kind: BuildingKind, on island: IslandID) -> TileCoordinate? {
        guard let bounds = islands.first(where: { $0.id == island })?.bounds else { return nil }
        let map = tileToIslandMap()
        let steps = roadSteps(fromRingOf: townSpot(on: island, in: map), island: island, tileToIsland: map, reach: .max)
        let footprint = BuildingCatalog.spec(for: kind).footprint
        var best: (steps: Int, anchor: TileCoordinate)?
        for y in bounds.minY - footprint.height ... bounds.maxY {
            for x in bounds.minX - footprint.width ... bounds.maxX {
                let anchor = TileCoordinate(x: x, y: y)
                let water = footprint.tiles(anchor: anchor).count { terrain(at: $0) == .water }
                guard water > 0, water < footprint.width * footprint.height else { continue }
                let road = Self.sideNeighbours(of: footprint, at: anchor).compactMap { steps[$0] }.min() ?? .max
                guard best.map({ road < $0.steps }) ?? true,
                      Self.island(under: footprint, at: anchor, tileToIsland: map) == island,
                      siteRejection(kind, at: anchor, for: .player, tileToIsland: map) == nil
                else { continue }
                best = (road, anchor)
            }
        }
        return best?.anchor
    }

    /// The player's oldest port on the island.
    func playerPort(on island: IslandID) -> Building? {
        let map = tileToIslandMap()
        return goodsBuffers(of: .player).first { $0.kind == .port && islandFor(building: $0, tileToIsland: map) == island }
    }

    /// The anchor of the player's port on the island, or of a free site for
    /// one. Of several ports it is the oldest.
    func harbour(on island: IslandID) -> TileCoordinate? {
        playerPort(on: island)?.anchor ?? freeShoreSite(for: .port, on: island)
    }

    private func townSpot(on island: IslandID, in map: [TileCoordinate: IslandID]) -> TileCoordinate {
        townCenter(onIsland: island, tileToIsland: map)?.anchor
            ?? islands.first { $0.id == island }.map(Self.startTarget) ?? TileCoordinate(x: 0, y: 0)
    }
}
