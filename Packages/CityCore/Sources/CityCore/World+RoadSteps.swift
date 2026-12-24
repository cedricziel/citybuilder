import Foundation

extension World {
    /// Road tiles from the town center's road ring, by land on its island: 0 for a ring tile, n for a
    /// tile n steps beyond it, up to `reach`, and `.max` covers the whole island. Roads may cross
    /// forest and mountain, and follow the ones that exist.
    func roadSteps(
        fromRingOf anchor: TileCoordinate, island: IslandID, tileToIsland: [TileCoordinate: IslandID],
        reach: Int = World.starterMineRoadReach
    ) -> [TileCoordinate: Int] {
        var steps: [TileCoordinate: Int] = [:]
        // The ring is free at world generation and road once the starter roads are laid.
        var queue = Self.ringSquare(of: anchor).filter { tile in
            tileToIsland[tile] == island && occupiedTiles[tile].map { buildings[$0]?.kind == .road } ?? true
        }
        for tile in queue {
            steps[tile] = 0
        }
        var head = 0
        while head < queue.count {
            let tile = queue[head]
            head += 1
            guard let step = steps[tile], step < reach else { continue }
            let free = Self.sideNeighbours(of: Footprint(width: 1, height: 1), at: tile).filter { next in
                steps[next] == nil && tileToIsland[next] == island
                    && (occupiedTiles[next] == nil || roadGraph.roadTiles.contains(next))
            }
            for next in free {
                steps[next] = step + 1
                queue.append(next)
            }
        }
        return steps
    }
}
