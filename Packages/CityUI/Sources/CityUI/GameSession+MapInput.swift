import CityCore

/// One report of a drag on the map, from the renderer.
public enum DragStep: Equatable, Sendable {
    /// A finger landed; nothing is dragged yet.
    case touchDown
    case tile(TileCoordinate)
    /// The drag is over; `completed` when the finger lifted.
    case ended(completed: Bool)
}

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
    /// While a placement is pending, a tap only moves its ghost, and the road gap view ignores it.
    func handleTap(at tile: TileCoordinate) {
        shipFollow = nil
        if pendingRoadGap != nil { return }
        if pendingPlacement != nil {
            keepPendingBuilding()
            return movePendingPlacement(to: tile)
        }
        if routeAuthoring != nil { return handleRouteTap(at: tile) }
        switch activeTool {
        case .inspect:
            UISounds.play(.tap)
            // Also on the town center itself, which leaves the selection as it was.
            closeMarket()
            selectedTile = tile
            showSelectedIsland(animated: true)
        case let .place(kind) where needsConfirmation(kind):
            beginPendingPlacement(kind: kind, at: tile)
        case let .place(kind):
            if refusesPlacement(.building(kind), at: tile) { return }
            enqueuePlacement(.building(kind), at: tile)
        case let .decorate(kind) where needsConfirmation(kind):
            beginPendingPlacement(.decoration(kind), at: tile)
        case let .decorate(kind):
            if refusesPlacement(.decoration(kind), at: tile) { return }
            enqueuePlacement(.decoration(kind), at: tile)
        case .demolish:
            requestDemolish(at: tile)
        }
    }

    /// Apply a hover update from the renderer. `nil` clears the hover.
    func handleHover(at tile: TileCoordinate?) {
        hoveredTile = tile
    }

    /// Any finger on the map takes the camera back from "Follow ship".
    func handleTouchDown() {
        shipFollow = nil
    }

    /// Apply a drag update. While a build tool is armed, this is the
    /// "paint" pathway — every new tile under the finger gets a place /
    /// demolish command enqueued, and a road only where it stays joined. On iPhone Demolish only marks the roads
    /// it crosses, for `handleDragEnd` to ask about. In inspect mode, drag
    /// is a no-op (pan camera handles the gesture instead).
    func handleDrag(at tile: TileCoordinate) {
        shipFollow = nil
        guard !isPlacementPending else { return }
        switch activeTool {
        case .inspect:
            return
        case let .decorate(kind):
            if !kind.isDear { extendRow(kind, to: tile) }
        case let .place(kind) where needsConfirmation(kind):
            return
        case .place(.road):
            extendRoadStroke(to: tile)
        case let .place(kind):
            beginDragUndoStep()
            enqueue(.place(kind, at: tile))
        case .demolish:
            dragDemolish(at: tile)
        }
    }

    /// Takes what the demolish drag crosses, or on iPhone marks it for `handleDragEnd` to ask about.
    private func dragDemolish(at tile: TileCoordinate) {
        if confirmsRoadDemolish, isOwnRoad(at: tile) {
            if !markedRoads.contains(tile) { markedRoads.append(tile) }
        } else if world.decorations?.covers(tile) == true {
            if !confirmsRoadDemolish {
                removeDecorations(at: tile, all: true)
            } else if !markedPieces.contains(tile) {
                markedPieces.append(tile)
            }
        } else if demolishConfirmation(at: tile) == nil {
            enqueue(.demolish(at: tile))
        }
    }

    /// A lifted finger asks once for the marked roads; a drag taken away drops them.
    func handleDragEnd(completed: Bool) {
        endDragUndoStep()
        endRoadStroke(completed: completed)
        endRow(completed: completed)
        let roads = markedRoads
        markedRoads = []
        let pieces = markedPieces
        markedPieces = []
        if completed { requestDemolish(roads: roads, pieces: pieces) }
    }
}
