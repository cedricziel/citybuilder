import CityCore

/// A row under the finger: what stands if it lifts now. Spec: `platform-shells` / A row with one
/// finger, The row says what it costs.
struct RowDrag: Equatable {
    let kind: DecorationKind
    let start: TileCoordinate
    var end: TileCoordinate
    var anchors: [TileCoordinate] = []
    /// The till pays for fewer pieces than the row has.
    var isShort = false
}

extension GameSession {
    /// Starts a row of `kind` on `tile`, or takes the one under way to it.
    func extendRow(_ kind: DecorationKind, to tile: TileCoordinate) {
        let start = rowDrag?.start ?? tile
        let open = DecorRow.tiles(kind, from: start, to: tile, isRoad: isOwnRoad)
            .filter { world.decorationRejection(kind, at: $0) == nil }
        // What still waits for its tick is paid already.
        let waiting = world.pendingCommands.reduce(into: Int64(0)) { total, command in
            if case let .decorate(kind, tiles) = command { total += kind.price * Int64(tiles.count) }
        }
        let paid = max(0, Int((world.economy.balance - waiting) / kind.price))
        rowDrag = RowDrag(
            kind: kind, start: start, end: tile, anchors: Array(open.prefix(paid)), isShort: paid < open.count
        )
    }

    /// The finger lifted, or the drag was taken away: only a lifted finger places the row.
    func endRow(completed: Bool) {
        guard let row = rowDrag else { return }
        rowDrag = nil
        guard completed, !row.anchors.isEmpty, selectedTool == .decorate(row.kind) else { return }
        placePieces(.decorate(row.kind, at: row.anchors))
    }

    /// The label at the finger: how many and what they cost, or that the till is empty.
    var rowLabel: AreaCountCapsuleModel? {
        guard let row = rowDrag else { return nil }
        let item = BuildItem.decoration(row.kind)
        guard !row.anchors.isEmpty else {
            guard row.isShort else { return nil }
            return AreaCountCapsuleModel(text: PlacementRefusal.noMoney.message(in: world), tone: .none, item: item, anchor: row.end)
        }
        let count = GameText.string("row.decor.\(row.kind.rawValue)", row.anchors.count)
        let price = HUDViewModel.formatMoney(row.kind.price * Int64(row.anchors.count))
        let text = row.isShort ? GameText.string("row.allMoney", count) : "\(count) · \(price)"
        return AreaCountCapsuleModel(text: text, tone: .placing, item: item, anchor: row.end)
    }
}
