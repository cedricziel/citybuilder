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
    /// standing buildings other than a road. Roads, ruins and a burning
    /// building go at once.
    func demolishConfirmation(at tile: TileCoordinate) -> DemolishRequest? {
        guard let id = world.occupiedTiles[tile], let building = world.buildings[id], building.owner == .player,
              building.kind != .road, building.kind != .ruins, building.state != .burning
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
        } else {
            enqueue(.demolish(at: tile))
        }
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
            isPresented: Binding(
                get: { session.demolishRequest != nil && !session.showsPhonePanels },
                set: { if !$0 { session.cancelDemolish() } }
            ),
            presenting: session.demolishRequest
        ) { _ in
            Button(GameText.string("tool.demolish"), role: .destructive, action: session.confirmDemolish)
            Button(GameText.string("common.cancel"), role: .cancel, action: session.cancelDemolish)
        } message: { request in
            Text(request.message)
        }
    }
}
