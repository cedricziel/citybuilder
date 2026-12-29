import CityCore

/// The tiles a drag with a decoration armed would fill, before anything is left out for being
/// taken. Spec: `platform-shells` / A row with one finger.
enum DecorRow {
    /// How far the finger may be from a road tile for the row to follow the road to it.
    static let reach = 2

    static func tiles(
        _ kind: DecorationKind, from start: TileCoordinate, to end: TileCoordinate, isRoad: (TileCoordinate) -> Bool
    ) -> [TileCoordinate] {
        if kind == .paving { return square(from: start, to: end) }
        let spacing = kind == .tree || kind == .lamp ? 2 : 1
        guard isRoad(start) else {
            let straight = line(from: start, to: end)
            return stride(from: 0, to: straight.count, by: spacing).map { straight[$0] }
        }
        return beside(path(from: start, to: end, isRoad: isRoad), spacing: spacing, toward: end, isRoad: isRoad)
    }

    private static func square(from start: TileCoordinate, to end: TileCoordinate) -> [TileCoordinate] {
        stride(from: start.y, through: end.y, by: end.y < start.y ? -1 : 1).flatMap { y in
            stride(from: start.x, through: end.x, by: end.x < start.x ? -1 : 1).map { TileCoordinate(x: $0, y: y) }
        }
    }

    /// Straight from `start` along the axis the finger went further on.
    private static func line(from start: TileCoordinate, to end: TileCoordinate) -> [TileCoordinate] {
        let (dx, dy) = (end.x - start.x, end.y - start.y)
        let alongX = abs(dx) >= abs(dy)
        let step = alongX ? (x: dx.signum(), y: 0) : (x: 0, y: dy.signum())
        return (0 ... max(abs(dx), abs(dy))).map { TileCoordinate(x: start.x + step.x * $0, y: start.y + step.y * $0) }
    }

    /// The road from `start` to the connected road tile nearest the finger. A finger away from the
    /// road keeps to the straight stretch the drag began on, rather than jump to a street elsewhere.
    private static func path(
        from start: TileCoordinate, to end: TileCoordinate, isRoad: (TileCoordinate) -> Bool
    ) -> [TileCoordinate] {
        var cameFrom: [TileCoordinate: TileCoordinate] = [:]
        var queue = [start], next = 0
        var best: (tile: TileCoordinate, distance: Int)?
        while next < queue.count {
            let tile = queue[next]
            next += 1
            let distance = abs(tile.x - end.x) + abs(tile.y - end.y)
            // Breadth first, so of two as near the shorter way wins.
            if distance <= reach, distance < best?.distance ?? .max { best = (tile, distance) }
            if best?.distance == 0 { break }
            for near in neighbours(of: tile) where near != start && cameFrom[near] == nil && isRoad(near) {
                cameFrom[near] = tile
                queue.append(near)
            }
        }
        guard var tile = best?.tile else { return straight(from: start, toward: end, isRoad: isRoad) }
        var path = [tile]
        while let before = cameFrom[tile] {
            path.append(before)
            tile = before
        }
        return path.reversed()
    }

    /// As far along the road's straight stretch from `start` as the finger went, on whichever axis
    /// the road runs further that way.
    private static func straight(
        from start: TileCoordinate, toward end: TileCoordinate, isRoad: (TileCoordinate) -> Bool
    ) -> [TileCoordinate] {
        let alongX = line(from: start, to: TileCoordinate(x: end.x, y: start.y)).prefix(while: isRoad)
        let alongY = line(from: start, to: TileCoordinate(x: start.x, y: end.y)).prefix(while: isRoad)
        return Array(alongX.count >= alongY.count ? alongX : alongY)
    }

    /// Both sides of every `spacing`th tile of the road, none on a road and none twice.
    private static func beside(
        _ path: [TileCoordinate], spacing: Int, toward end: TileCoordinate, isRoad: (TileCoordinate) -> Bool
    ) -> [TileCoordinate] {
        var seen: Set<TileCoordinate> = []
        var tiles: [TileCoordinate] = []
        for index in stride(from: 0, to: path.count, by: spacing) {
            let tile = path[index]
            let along: (x: Int, y: Int) = if path.count == 1 {
                abs(end.x - tile.x) >= abs(end.y - tile.y) ? (1, 0) : (0, 1)
            } else if index + 1 < path.count {
                (path[index + 1].x - tile.x, path[index + 1].y - tile.y)
            } else {
                (tile.x - path[index - 1].x, tile.y - path[index - 1].y)
            }
            let side = (x: abs(along.y), y: abs(along.x))
            for sign in [-1, 1] {
                let near = TileCoordinate(x: tile.x + side.x * sign, y: tile.y + side.y * sign)
                if !isRoad(near), seen.insert(near).inserted { tiles.append(near) }
            }
        }
        return tiles
    }

    private static func neighbours(of tile: TileCoordinate) -> [TileCoordinate] {
        [(1, 0), (-1, 0), (0, 1), (0, -1)].map { TileCoordinate(x: tile.x + $0.0, y: tile.y + $0.1) }
    }
}
