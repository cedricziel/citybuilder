import CityCore

/// Taps, drags and hovers on the map: what the armed tool, or a pending
/// placement, does with each.
public extension GameSession {
    /// Tap at a tile coordinate. Behavior depends on the armed tool:
    /// - .inspect (default): select the tile for the inspector.
    /// - .place(kind): enqueue a `.place` command. Tool stays armed so
    ///   the player can place a run of roads or houses without re-arming.
    ///   On iOS a building other than a road starts a pending placement
    ///   instead (see `confirmsBuildingPlacement`).
    /// - .demolish: demolish, asking first for a standing building.
    /// While a placement is pending, a tap only moves its ghost.
    func handleTap(at tile: TileCoordinate) {
        if pendingPlacement != nil {
            keepPendingBuilding()
            return movePendingPlacement(to: tile)
        }
        if routeAuthoring != nil { return handleRouteTap(at: tile) }
        switch activeTool {
        case .inspect:
            UISounds.play(.tap)
            if collapsesMarketOnMapTap, townMarket != nil { inspectorExpanded = false }
            selectedTile = tile
        case let .place(kind) where needsConfirmation(kind):
            beginPendingPlacement(kind: kind, at: tile)
        case let .place(kind):
            if refusesPlacement(kind, at: tile) { return }
            enqueuePlacement(kind, at: tile)
        case .demolish:
            requestDemolish(at: tile)
        }
    }

    /// Apply a hover update from the renderer. `nil` clears the hover.
    func handleHover(at tile: TileCoordinate?) {
        hoveredTile = tile
    }

    /// Apply a drag update. While a build tool is armed, this is the
    /// "paint" pathway — every new tile under the finger gets a place /
    /// demolish command enqueued. In inspect mode, drag is a no-op (pan
    /// camera handles the gesture instead).
    func handleDrag(at tile: TileCoordinate) {
        guard pendingPlacement == nil else { return }
        switch activeTool {
        case .inspect:
            return
        case let .place(kind) where needsConfirmation(kind):
            return
        case let .place(kind):
            enqueue(.place(kind, at: tile))
        case .demolish:
            if demolishConfirmation(at: tile) == nil { enqueue(.demolish(at: tile)) }
        }
    }
}
