import CityCore

/// Where one road drag stands. Spec: `platform-shells` / A road drag stays joined,
/// A stopped road drag says why.
struct RoadStroke {
    /// The tile the road goes on from: the last one laid, or an own road under the finger.
    var foot: TileCoordinate?
    /// The tile that stopped the road, for the reason to give once it is clear it can't go on.
    var blocked: TileCoordinate?
    var hasSaidWhy = false
}

extension GameSession {
    /// Takes the road drag to `tile`, laying only what keeps the road joined.
    func extendRoadStroke(to tile: TileCoordinate) {
        if carriesRoad(tile) { return standRoadStroke(on: tile) }
        guard let foot = roadStroke.foot else {
            if !layRoad(tile) { stopRoadStroke(at: tile) }
            return
        }
        switch (abs(tile.x - foot.x), abs(tile.y - foot.y)) {
        case (1, 0), (0, 1):
            guard !layRoad(tile) else { return }
            if canPass(tile, from: foot) {
                roadStroke.blocked = tile
            } else {
                stopRoadStroke(at: tile)
            }
        case (1, 1):
            if !turnCorner(from: foot, to: tile) { stopRoadStroke(at: tile) }
        default:
            stopRoadStroke(at: tile)
        }
    }

    /// A finger lifted while the road could still go round was never told why it stopped. A drag
    /// taken away says nothing.
    func endRoadStroke(completed: Bool) {
        if completed, let blocked = roadStroke.blocked { stopRoadStroke(at: blocked) }
        roadStroke = RoadStroke()
    }

    /// Lays the other tile of the corner between `foot` and `tile`, then `tile`.
    private func turnCorner(from foot: TileCoordinate, to tile: TileCoordinate) -> Bool {
        let corners = [TileCoordinate(x: tile.x, y: foot.y), TileCoordinate(x: foot.x, y: tile.y)]
        guard canTake(tile), let corner = corners.first(where: canTake) else { return false }
        if !carriesRoad(corner) { _ = layRoad(corner) }
        return layRoad(tile)
    }

    /// Whether the road can still get round `blocked`, so there is nothing to report yet.
    private func canPass(_ blocked: TileCoordinate, from foot: TileCoordinate) -> Bool {
        let step = (x: blocked.x - foot.x, y: blocked.y - foot.y)
        return [1, -1].contains { side in
            let aside = (x: step.y * side, y: step.x * side)
            return canTake(TileCoordinate(x: foot.x + aside.x, y: foot.y + aside.y))
                && canTake(TileCoordinate(x: blocked.x + aside.x, y: blocked.y + aside.y))
        }
    }

    /// An own road, standing or waiting for the next tick.
    private func carriesRoad(_ tile: TileCoordinate) -> Bool {
        isOwnRoad(at: tile) || world.pendingCommands.contains(.place(.road, at: tile))
    }

    private func canTake(_ tile: TileCoordinate) -> Bool {
        carriesRoad(tile) || roadRefusal(at: tile) == nil
    }

    /// A tap's check, with what is still waiting for the tick already paid.
    private func roadRefusal(at tile: TileCoordinate) -> PlacementRefusal? {
        if let refusal = placementRefusal(.road, at: tile) { return refusal }
        let waiting = world.pendingCommands.reduce(into: Int64(0)) { total, command in
            if case let .place(kind, _) = command { total += BuildingCatalog.spec(for: kind).cost }
        }
        return world.economy.balance - waiting >= BuildingCatalog.spec(for: .road).cost ? nil : .noMoney
    }

    private func layRoad(_ tile: TileCoordinate) -> Bool {
        guard roadRefusal(at: tile) == nil else { return false }
        beginDragUndoStep()
        enqueue(.place(.road, at: tile))
        standRoadStroke(on: tile)
        return true
    }

    private func standRoadStroke(on tile: TileCoordinate) {
        roadStroke = RoadStroke(foot: tile)
    }

    /// Says why the road stopped, once until it goes on.
    private func stopRoadStroke(at tile: TileCoordinate) {
        guard !roadStroke.hasSaidWhy, let refusal = roadRefusal(at: roadStroke.blocked ?? tile) else { return }
        roadStroke.hasSaidWhy = true
        refuse(refusal)
    }
}
