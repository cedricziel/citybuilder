import Foundation

// Spec: `sea-transport` / Sea path between two water tiles.

extension Fixed2D {
    /// Where a ship on `tile` lies.
    init(_ tile: TileCoordinate) {
        self.init(x: Fixed(Int32(tile.x)), y: Fixed(Int32(tile.y)))
    }

    /// The tile this point lies on.
    var tile: TileCoordinate {
        TileCoordinate(x: Int(x.raw / Fixed.scale), y: Int(y.raw / Fixed.scale))
    }
}

public extension World {
    /// The water stops between two stops of a route: none when the straight
    /// line is clear, `nil` when no water joins them.
    func waterStops(from stop: Waypoint, to next: Waypoint) -> [TileCoordinate]? {
        course(from: waypointPosition(stop), to: waypointPosition(next)).map { Array($0.dropFirst().dropLast()) }
    }
}

extension World {
    /// The way for a ship from `start` to `goal`: both tiles and the stops
    /// between them. A ship can sail every leg in both directions. `nil`
    /// when a tile is not water or no water joins them.
    func seaPath(from start: TileCoordinate, to goal: TileCoordinate) -> [TileCoordinate]? {
        guard let tiles = waterTiles(from: start, to: goal) else { return nil }
        var stops = [start]
        for (tile, next) in zip(tiles, tiles.dropFirst()) where !isOpenWater(stops[stops.count - 1], next) {
            stops.append(tile)
        }
        if goal != start { stops.append(goal) }
        return stops
    }

    /// The stops for a ship on the way to `target`: none when the straight
    /// line is clear, `nil` when no water leads there. A ship over land, as
    /// in saves from before ships kept to the water, starts from the water
    /// tile nearest to it.
    func course(from position: Fixed2D, to target: Fixed2D) -> [TileCoordinate]? {
        guard segmentCrossesLand(from: position, to: target) else { return [] }
        return waterTile(nearest: position.tile).flatMap { seaPath(from: $0, to: target.tile) }
    }

    func waterTile(nearest tile: TileCoordinate) -> TileCoordinate? {
        guard terrain(at: tile) != .water else { return tile }
        func distance(_ index: Int) -> Int {
            let dx = index % mapWidth - tile.x, dy = index / mapWidth - tile.y
            return dx * dx + dy * dy
        }
        return terrainGrid.indices.lazy.filter { terrainGrid[$0] == .water }.min { distance($0) < distance($1) }
            .map { TileCoordinate(x: $0 % mapWidth, y: $0 / mapWidth) }
    }

    /// Validation rounds a leg's samples differently each way, so both count.
    private func isOpenWater(_ from: TileCoordinate, _ to: TileCoordinate) -> Bool {
        let from = Fixed2D(from), to = Fixed2D(to)
        return !segmentCrossesLand(from: from, to: to) && !segmentCrossesLand(from: to, to: from)
    }

    /// A* over water in eight directions. A straight step costs 5 and a
    /// diagonal one 7, and a diagonal step needs water on both sides of it.
    /// The estimate never falls along a path, so open tiles wait in one list
    /// per total cost. The last tile added goes first, which fixes the order.
    private func waterTiles(from start: TileCoordinate, to goal: TileCoordinate) -> [TileCoordinate]? {
        func isWater(_ x: Int, _ y: Int) -> Bool {
            x >= 0 && y >= 0 && x < mapWidth && y < mapHeight && terrainGrid[y * mapWidth + x] == .water
        }
        func estimate(_ x: Int, _ y: Int) -> Int {
            let dx = abs(x - goal.x), dy = abs(y - goal.y)
            return 5 * max(dx, dy) + 2 * min(dx, dy)
        }
        guard isWater(start.x, start.y), isWater(goal.x, goal.y) else { return nil }

        let first = start.y * mapWidth + start.x, last = goal.y * mapWidth + goal.x
        let least = estimate(start.x, start.y)
        var cost = [Int](repeating: .max, count: terrainGrid.count)
        var previous = [Int](repeating: -1, count: terrainGrid.count)
        var isDone = [Bool](repeating: false, count: terrainGrid.count)
        var open: [[Int]] = [[first]]
        var total = 0
        cost[first] = 0

        while total < open.count, !isDone[last] {
            guard let current = open[total].popLast() else { total += 1; continue }
            guard !isDone[current] else { continue }
            isDone[current] = true
            let x = current % mapWidth, y = current / mapWidth
            for (dx, dy) in Self.seaSteps where isWater(x + dx, y + dy) && isWater(x + dx, y) && isWater(x, y + dy) {
                let next = current + dy * mapWidth + dx
                let reached = cost[current] + (dx == 0 || dy == 0 ? 5 : 7)
                guard reached < cost[next] else { continue }
                cost[next] = reached
                previous[next] = current
                let slot = reached + estimate(x + dx, y + dy) - least
                while open.count <= slot {
                    open.append([])
                }
                open[slot].append(next)
            }
        }
        guard isDone[last] else { return nil }

        var path = [goal]
        var current = last
        while current != first {
            current = previous[current]
            path.append(TileCoordinate(x: current % mapWidth, y: current / mapWidth))
        }
        return path.reversed()
    }

    private static let seaSteps = [(-1, 0), (0, -1), (0, 1), (1, 0), (-1, -1), (-1, 1), (1, -1), (1, 1)]
}
