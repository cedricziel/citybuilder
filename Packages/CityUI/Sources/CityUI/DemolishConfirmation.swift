import CityCore
import SwiftUI

/// A demolish waiting for the player's yes. Spec: `platform-shells` /
/// Demolish asks first.
public struct DemolishRequest: Equatable, Sendable {
    /// The building's tile, or every road tile of a dragged stretch.
    public let tiles: [TileCoordinate]
    public let kind: BuildingKind
    public let refund: Int64

    /// "Demolish Sawmill?", or "Demolish 3 road tiles?".
    public var title: String {
        tiles.count > 1
            ? GameText.string("demolish.confirm.roads", tiles.count)
            : GameText.string("demolish.confirm.title", kind.displayName)
    }

    /// "You get $60 back.", or "You get nothing back."
    public var message: String {
        refund > 0
            ? GameText.string("demolish.confirm.refund", HUDViewModel.formatMoney(refund))
            : GameText.string("demolish.confirm.noRefund")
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

    /// Asks before demolishing the roads a drag crossed.
    func requestDemolish(roads: [TileCoordinate]) {
        guard !isGameOver, !roads.isEmpty else { return }
        let refund = roads.compactMap { world.occupiedTiles[$0].flatMap { world.buildings[$0] } }
            .reduce(0) { $0 + World.demolitionRefund(for: $1) }
        demolishRequest = DemolishRequest(tiles: roads, kind: .road, refund: refund)
    }

    /// Demolishes at `tile`, asking first where a standing building would go.
    func requestDemolish(at tile: TileCoordinate) {
        guard !isGameOver else { return }
        if let request = demolishConfirmation(at: tile) {
            demolishRequest = request
        } else if world.decorations?.covers(tile) == true {
            removeDecoration(at: tile)
        } else {
            enqueue(.demolish(at: tile))
        }
    }

    /// The top piece goes at once, without a question: all its money comes back.
    private func removeDecoration(at tile: TileCoordinate) {
        let command = Command.clearDecorations(at: [tile], all: false)
        // Asked again while the game stands still, it would take the paving below too.
        guard !world.pendingCommands.contains(command),
              let piece = world.decorations?.piece(at: tile) ?? world.decorations?.paving(at: tile)
        else { return }
        enqueue(command)
        UISounds.play(.tap)
        hud.showNote(
            GameText.string("decor.removed", piece.kind.displayName, HUDViewModel.formatMoney(piece.kind.price)),
            now: Date()
        )
    }

    /// The player said yes: demolishes, and drops the selection when it
    /// was the demolished building.
    public func confirmDemolish() {
        guard let request = demolishRequest else { return }
        demolishRequest = nil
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
            Button(GameText.string("tool.demolish"), role: .destructive, action: session.confirmDemolish)
            Button(GameText.string("common.cancel"), role: .cancel, action: session.cancelDemolish)
        } message: { request in
            Text(request.message)
        }
    }
}
