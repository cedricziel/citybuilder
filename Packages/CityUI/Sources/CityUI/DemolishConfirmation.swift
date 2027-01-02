import CityCore
import SwiftUI

/// A demolish waiting for the player's yes. Spec: `platform-shells` /
/// Demolish asks first.
public struct DemolishRequest: Equatable, Sendable {
    /// The building's tile, or every road tile of a dragged stretch.
    public let tiles: [TileCoordinate]
    public let kind: BuildingKind
    public let refund: Int64
    /// The tiles of the decorations a drag crossed, and how many pieces of each kind they hold.
    var pieces: [TileCoordinate] = []
    var pieceCounts: [DecorationKind: Int] = [:]

    /// "Demolish Sawmill?", "Demolish 3 road tiles?", or with decorations everything that goes:
    /// "Remove 3 road tiles and 2 trees?".
    public var title: String {
        if !pieceCounts.isEmpty { return GameText.string("demolish.confirm.remove", everything) }
        return tiles.count > 1
            ? GameText.string("demolish.confirm.roads", tiles.count)
            : GameText.string("demolish.confirm.title", kind.displayName)
    }

    /// "You get $60 back.", or "You get nothing back."
    public var message: String {
        if !pieceCounts.isEmpty, tiles.isEmpty {
            return GameText.string("demolish.confirm.refundAll", HUDViewModel.formatMoney(refund))
        }
        return refund > 0
            ? GameText.string("demolish.confirm.refund", HUDViewModel.formatMoney(refund))
            : GameText.string("demolish.confirm.noRefund")
    }

    /// The title says "Remove" as soon as pieces are in the question, and so does the button.
    var confirmTitle: String {
        GameText.string(pieceCounts.isEmpty ? "tool.demolish" : "demolish.remove")
    }

    /// Pieces come back in full, so a question for them alone offers to keep them.
    var cancelTitle: String {
        GameText.string(tiles.isEmpty && !pieceCounts.isEmpty ? "demolish.keep" : "common.cancel")
    }

    private var everything: String {
        var named = tiles.isEmpty ? [] : [GameText.string("demolish.confirm.roadTiles", tiles.count)]
        named += DecorationKind.allCases.compactMap { kind in
            pieceCounts[kind].map { GameText.string("row.decor.\(kind.rawValue)", $0) }
        }
        return named.count < 2
            ? named.joined()
            : named.dropLast().joined(separator: ", ") + GameText.string("list.and") + named[named.count - 1]
    }
}

extension GameSession {
    /// The confirmation a demolish at `tile` needs: one for the player's
    /// standing buildings, and on iPhone for their roads. Other roads, ruins
    /// and a burning building go at once.
    func demolishConfirmation(at tile: TileCoordinate) -> DemolishRequest? {
        guard let id = world.occupiedTiles[tile], let building = world.buildings[id], building.owner == .player,
              building.kind != .road || confirmsRoadDemolish, building.kind != .ruins, building.state != .burning
        else { return nil }
        return DemolishRequest(tiles: [tile], kind: building.kind, refund: World.demolitionRefund(for: building))
    }

    func isOwnRoad(at tile: TileCoordinate) -> Bool {
        guard let id = world.occupiedTiles[tile], let building = world.buildings[id] else { return false }
        return building.kind == .road && building.owner == .player
    }

    /// Asks once about everything a drag marked. A single piece goes without a question.
    func requestDemolish(roads: [TileCoordinate], pieces tiles: [TileCoordinate] = []) {
        guard !isGameOver else { return }
        let pieces = piecesStanding(on: tiles)
        if roads.isEmpty, pieces.count == 1 { return removeDecorations(at: tiles[0], all: false) }
        guard !roads.isEmpty || !pieces.isEmpty else { return }
        let refund = roads.compactMap { world.occupiedTiles[$0].flatMap { world.buildings[$0] } }
            .reduce(0) { $0 + World.demolitionRefund(for: $1) }
        demolishRequest = DemolishRequest(
            tiles: roads, kind: .road, refund: refund + pieces.reduce(0) { $0 + $1.kind.price },
            pieces: tiles, pieceCounts: pieces.reduce(into: [:]) { $0[$1.kind, default: 0] += 1 }
        )
    }

    /// Each piece on `tiles` once, a fountain's four tiles and the paving under a lamp among them.
    private func piecesStanding(on tiles: [TileCoordinate]) -> Set<DecorationLayer.Piece> {
        guard let layer = world.decorations else { return [] }
        return Set(tiles.flatMap { [layer.piece(at: $0), layer.paving(at: $0)].compactMap(\.self) })
    }

    /// Demolishes at `tile`, asking first where a standing building would go.
    func requestDemolish(at tile: TileCoordinate) {
        guard !isGameOver else { return }
        if let request = demolishConfirmation(at: tile) {
            demolishRequest = request
        } else if world.decorations?.covers(tile) == true {
            removeDecorations(at: tile, all: false)
        } else {
            enqueue(.demolish(at: tile))
        }
    }

    /// Goes at once, without a question: all its money comes back. A tap takes the top piece, a
    /// drag the paving below it too.
    func removeDecorations(at tile: TileCoordinate, all: Bool) {
        let gone = all ? piecesStanding(on: [tile]) : Set([world.decorations?.topPiece(at: tile)].compactMap(\.self))
        // Asked again while the game stands still, it would take the paving below too.
        let isWaiting = world.pendingCommands.contains { command in
            if case let .clearDecorations(tiles, _) = command { return gone.contains { !Set($0.tiles).isDisjoint(with: tiles) } }
            return false
        }
        guard !isWaiting, let top = world.decorations?.topPiece(at: tile) else { return }
        enqueue(.clearDecorations(at: [tile], all: all))
        UISounds.play(.tap)
        let back = gone.reduce(0) { $0 + $1.kind.price }
        hud.showNote(GameText.string("decor.removed", top.kind.displayName, HUDViewModel.formatMoney(back)), now: Date())
    }

    /// The player said yes: demolishes, and drops the selection when it
    /// was the demolished building.
    public func confirmDemolish() {
        guard let request = demolishRequest else { return }
        demolishRequest = nil
        if !request.pieces.isEmpty { enqueue(.clearDecorations(at: request.pieces, all: true)) }
        for tile in request.tiles {
            enqueue(.demolish(at: tile))
            if let selectedTile, world.occupiedTiles[selectedTile] == world.occupiedTiles[tile] {
                self.selectedTile = nil
            }
        }
    }

    public func cancelDemolish() {
        demolishRequest = nil
    }
}

extension View {
    /// The demolish confirmation as a dialog, everywhere but on iPhone (`DemolishQuestionView`).
    func demolishConfirmation(session: GameSession) -> some View {
        alert(
            session.demolishRequest?.title ?? "",
            isPresented: session.demolishAlertBinding,
            presenting: session.demolishRequest
        ) { _ in
            Button(session.demolishRequest?.confirmTitle ?? "", role: .destructive, action: session.confirmDemolish)
            Button(session.demolishRequest?.cancelTitle ?? "", role: .cancel, action: session.cancelDemolish)
        } message: { request in
            Text(request.message)
        }
    }
}
