import CityCore
import Foundation
import SwiftUI

/// A request to show the tile menu for `tile`. Spec: `rendering-2_5d` /
/// Tile context menu on long-press.
public struct TileMenuRequest: Equatable, Sendable {
    public let tile: TileCoordinate

    public init(tile: TileCoordinate) {
        self.tile = tile
    }
}

/// What the player picked from the tile menu.
public enum TileMenuChoice: Equatable, Sendable {
    case build(BuildingKind)
    case demolish
    case dismiss
}

/// One row of the tile menu.
public enum TileMenuItem: Hashable, Sendable {
    /// `reason` says why a disabled entry is disabled.
    case build(BuildingKind, enabled: Bool, reason: String?)
    case demolish
    /// Demolish that costs money, titled with the fee: clearing ruins, or
    /// pulling down a burning building.
    case demolishPaid(String)
    case dismiss
}

extension TileMenuItem {
    /// Dialog button text: name plus cost, or why the entry is disabled.
    var title: String {
        switch self {
        case let .build(kind, enabled, reason):
            let name = BuildTool.place(kind).displayName
            if enabled {
                return "\(name) — $\(BuildingCatalog.spec(for: kind).cost)"
            }
            return reason.map { "\(name) — \($0)" } ?? name
        case .demolish: return GameText.string("tool.demolish")
        case let .demolishPaid(title): return title
        case .dismiss: return GameText.string("common.cancel")
        }
    }
}

/// Rows of the tile menu for one tile. Follows the palette's rules: the
/// same kinds, obsolete ones hidden, locked ones shown but disabled.
/// Spec: `rendering-2_5d` / Tile context menu on long-press.
public struct TileMenuViewModel: Equatable, Sendable {
    public let tile: TileCoordinate
    public let items: [TileMenuItem]

    @MainActor
    public init(
        tile: TileCoordinate,
        world: World,
        money: Int64,
        isHidden: (BuildingKind) -> Bool = { _ in false }
    ) {
        self.tile = tile
        var items = BuildPalette.visibleKinds(isHidden: isHidden).map { kind in
            Self.buildItem(kind, at: tile, world: world, money: money)
        }
        // The player can't demolish a rival's building (design D3).
        if let id = world.occupiedTiles[tile], world.owner(of: id) == .player, let building = world.buildings[id] {
            let paid = InspectorViewModel.demolishButton(for: building, balance: money)
            items.append(paid.map { .demolishPaid($0.title) } ?? .demolish)
        }
        // A piece on paving goes first.
        if let piece = world.decorations?.piece(at: tile) ?? world.decorations?.paving(at: tile) {
            items.append(.demolishPaid(GameText.string(
                "tileMenu.removeDecoration", piece.kind.displayName, HUDViewModel.formatMoney(piece.kind.price)
            )))
        }
        items.append(.dismiss)
        self.items = items
    }

    /// Whether any entry does something. iOS hides disabled entries, so a menu
    /// without one is an empty bubble.
    var offersAnAction: Bool {
        items.contains { item in
            switch item {
            case let .build(_, enabled, _): enabled
            case .demolish, .demolishPaid: true
            case .dismiss: false
            }
        }
    }

    private static func buildItem(_ kind: BuildingKind, at tile: TileCoordinate, world: World, money: Int64) -> TileMenuItem {
        if case let .rejected(reason) = world.canPlace(kind, at: tile) {
            let refusal = GameSession.PlacementRefusal.turnedDown(reason, placing: .building(kind), at: tile, in: world)
            return .build(kind, enabled: false, reason: refusal.message(in: world))
        }
        let cost = BuildingCatalog.spec(for: kind).cost
        if money < cost {
            return .build(kind, enabled: false, reason: GameText.string("tileMenu.costs", cost))
        }
        return .build(kind, enabled: true, reason: nil)
    }
}

public extension GameSession {
    func tileMenuViewModel(for tile: TileCoordinate) -> TileMenuViewModel {
        TileMenuViewModel(tile: tile, world: world, money: world.economy.balance, isHidden: isObsolete)
    }

    /// Long-press on a tile: select it for the inspector and ask for the menu,
    /// or say why nothing can be done there. Ignored while a placement is pending.
    func handleLongPress(at tile: TileCoordinate) {
        shipFollow = nil
        guard !isPlacementPending, routeAuthoring == nil, !isGameOver else { return }
        selectedTile = tile
        if tileMenuViewModel(for: tile).offersAnAction {
            tileMenuRequest = TileMenuRequest(tile: tile)
        } else {
            tileMenuRequest = nil
            explainEmptyMenu(at: tile)
        }
    }

    /// Money, where something would fit if it were paid for, else what is wrong
    /// with the tile.
    private func explainEmptyMenu(at tile: TileCoordinate) {
        let isShortOfMoney = BuildPalette.visibleKinds(isHidden: isObsolete)
            .contains { placementRefusal($0, at: tile) == .noMoney }
        // A road goes almost anywhere, so its refusal names what is wrong with the tile.
        guard let refusal = isShortOfMoney ? .noMoney : placementRefusal(.road, at: tile),
              hud.rejectionMessage(at: Date()) != refusal.message(in: world)
        else { return }
        refuse(refusal)
    }

    /// Applies the player's pick. Buildings start a pending placement,
    /// road arms the road tool, demolish acts as the demolish tool does.
    func applyMenuChoice(_ choice: TileMenuChoice, at tile: TileCoordinate) {
        tileMenuRequest = nil
        guard !isGameOver else { return }
        switch choice {
        case .build(.road):
            selectedTool = .place(.road)
        case let .build(kind):
            beginPendingPlacement(kind: kind, at: tile)
        case .demolish:
            requestDemolish(at: tile)
        case .dismiss:
            break
        }
    }
}

/// The view the tile menu hangs on: a popover opens at it.
struct TileMenuAnchor<Source: View>: View {
    let session: GameSession
    @ViewBuilder let source: () -> Source

    var body: some View {
        // Full-screen coordinates, the same space the world view projects into.
        GeometryReader { proxy in
            source()
                .frame(width: 1, height: 1)
                .position(point(in: proxy.size))
        }
        .ignoresSafeArea()
    }

    private func point(in size: CGSize) -> CGPoint {
        // The camera is read only while the menu is open: a drag moves it many times a second.
        guard let tile = session.tileMenuRequest?.tile else { return CGPoint(x: size.width / 2, y: size.height / 2) }
        return PlacementHUDLayout.viewPoint(forTile: tile, camera: session.camera, viewSize: size)
    }
}
