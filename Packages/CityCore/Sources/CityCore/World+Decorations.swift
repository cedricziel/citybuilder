/// Why a piece can't stand on a tile.
public enum DecorationRejection: Equatable, Sendable {
    /// What a building there would be refused for too.
    case site(PlacementRejection)
    /// Trees, hedges and flower beds don't grow on paving.
    case needsSoil
}

public extension World {
    /// Whether something stands on `tile`. Every rule that asks for a free tile asks here.
    /// Spec: `add-decorations` D2.
    func isTaken(_ tile: TileCoordinate) -> Bool {
        occupiedTiles[tile] != nil || decorations?.covers(tile) == true
    }

    /// Why the player can't put a `kind` on `anchor`, money apart; nil when they can.
    /// Spec: `decorations` / Where a decoration may stand.
    func decorationRejection(_ kind: DecorationKind, at anchor: TileCoordinate) -> DecorationRejection? {
        decorationRejection(kind, at: anchor, tileToIsland: tileToIslandMap())
    }

    /// Whether at least three kinds of decoration stand within 3 tiles of the house. It changes
    /// no rule. Spec: `decorations` / A street the family loves.
    func lovesItsStreet(_ house: EntityID) -> Bool {
        guard let layer = decorations, let building = buildings[house], building.kind == .house else { return false }
        let tiles = building.footprint.tiles(anchor: building.anchor)
        var kinds: Set<DecorationKind> = []
        for tile in tiles {
            for y in (tile.y - 3) ... (tile.y + 3) {
                for x in (tile.x - 3) ... (tile.x + 3) {
                    let near = TileCoordinate(x: x, y: y)
                    kinds.formUnion([layer.piece(at: near)?.kind, layer.paving(at: near)?.kind].compactMap(\.self))
                }
            }
        }
        return kinds.count >= 3
    }
}

extension World {
    private func decorationRejection(
        _ kind: DecorationKind, at anchor: TileCoordinate, tileToIsland: [TileCoordinate: IslandID]
    ) -> DecorationRejection? {
        let tiles = kind.footprint.tiles(anchor: anchor)
        if let foreign = foreignIslandRejection(tiles: tiles, for: .player, tileToIsland: tileToIsland) {
            return .site(foreign)
        }
        return tiles.lazy.compactMap { decorationRejection(kind, on: $0) }.first
    }

    private func decorationRejection(_ kind: DecorationKind, on tile: TileCoordinate) -> DecorationRejection? {
        guard let ground = terrain(at: tile) else { return .site(.outOfBounds) }
        if occupiedTiles[tile] != nil { return .site(.tileOccupied) }
        if ground == .mountain { return .site(.rockKeptForMines) }
        if ground == .water { return .site(.terrainNotBuildable) }
        if let piece = decorations?.piece(at: tile), !(kind == .paving && piece.kind.mayStandOnPaving) {
            return .site(.tileOccupied)
        }
        guard decorations?.paving(at: tile) != nil else { return nil }
        if kind == .paving { return .site(.tileOccupied) }
        return kind.mayStandOnPaving ? nil : .needsSoil
    }

    /// Places the row in the order given, leaving out tiles where it may not stand, until the
    /// till can't pay. Spec: `decorations` / A row is one command.
    mutating func applyDecorate(_ kind: DecorationKind, at anchors: [TileCoordinate]) {
        let map = tileToIslandMap()
        var placed: [TileCoordinate] = []
        for anchor in anchors where decorationRejection(kind, at: anchor, tileToIsland: map) == nil {
            guard charge(kind.price, to: .player) else { break }
            var layer = decorations ?? DecorationLayer()
            layer.add(DecorationLayer.Piece(kind: kind, anchor: anchor))
            decorations = layer
            endRegrowth(on: kind.footprint.tiles(anchor: anchor))
            placed.append(anchor)
        }
        if !placed.isEmpty {
            recordForUndo(UndoOffer.Row(kind: kind, anchors: placed, paid: kind.price * Int64(placed.count)))
        }
    }

    /// Removes the top piece of each tile, or with `all` the paving below it too, and pays
    /// back in full. Spec: `decorations` / Removing gives everything back.
    mutating func applyClearDecorations(at tiles: [TileCoordinate], all: Bool) {
        guard var layer = decorations else { return }
        // A fountain covers four tiles of a list; it must not take the paving under three.
        var cleared: Set<TileCoordinate> = []
        for tile in tiles where all || !cleared.contains(tile) {
            let top = layer.piece(at: tile)
            let below = all || top == nil ? layer.paving(at: tile) : nil
            for piece in [top, below].compactMap(\.self) {
                layer.remove(piece)
                credit(piece.kind.price, to: .player)
                cleared.formUnion(piece.tiles)
            }
        }
        guard !cleared.isEmpty else { return }
        undoJournal.close()
        decorations = layer.isEmpty ? nil : layer
    }

    /// Takes an undone row off the map and pays back what it cost.
    mutating func takeBack(_ row: UndoOffer.Row) {
        for piece in row.pieces {
            decorations?.remove(piece)
        }
        if decorations?.isEmpty == true { decorations = nil }
        credit(row.paid, to: .player)
    }
}
