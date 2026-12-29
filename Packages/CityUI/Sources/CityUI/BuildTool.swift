import CityCore
import Foundation

/// The tool currently armed for tile interactions. Cycles via taps on
/// the palette buttons (tap once to arm, tap the same button to disarm
/// back to .inspect).
public enum BuildTool: Hashable, Sendable {
    case inspect
    case place(BuildingKind)
    case demolish
    case decorate(DecorationKind)

    public var displayName: String {
        switch self {
        case .inspect: return GameText.string("tool.inspect")
        case .demolish: return GameText.string("tool.demolish")
        case let .place(kind): return kind.displayName
        case let .decorate(kind): return kind.displayName
        }
    }
}

extension BuildItem {
    /// The tool that puts it on the map.
    var tool: BuildTool {
        switch self {
        case let .building(kind): .place(kind)
        case let .decoration(kind): .decorate(kind)
        }
    }

    var displayName: String {
        tool.displayName
    }

    /// The building, for what only buildings have: locks, materials, recipes.
    var building: BuildingKind? {
        if case let .building(kind) = self { kind } else { nil }
    }
}

extension DecorationKind {
    /// The two dear ones wait for a confirmation, as a building does.
    var isDear: Bool {
        self == .statue || self == .fountain
    }
}

extension DecorationLayer {
    /// What a removal takes first: the piece standing on the tile, else its paving.
    func topPiece(at tile: TileCoordinate) -> Piece? {
        piece(at: tile) ?? paving(at: tile)
    }
}
