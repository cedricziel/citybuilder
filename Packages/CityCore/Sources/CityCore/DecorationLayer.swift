import Foundation

/// The pieces that only make a town pretty, in a layer beside the buildings.
/// Only the anchors of each kind are saved, in row order; which piece covers a
/// tile is worked out from them. Spec: `decorations`, `add-decorations` D1.
public struct DecorationLayer: Equatable, Hashable, Sendable {
    public struct Piece: Hashable, Sendable {
        public let kind: DecorationKind
        public let anchor: TileCoordinate

        public var tiles: [TileCoordinate] {
            kind.footprint.tiles(anchor: anchor)
        }
    }

    private var rows: [DecorationKind: [TileCoordinate]] = [:]
    /// Paving lies under the other pieces, so the two are looked up apart.
    private var standing: [TileCoordinate: Piece] = [:]
    private var paved: Set<TileCoordinate> = []

    init() {}

    public var isEmpty: Bool {
        rows.isEmpty
    }

    /// Every covered tile, a paved one with a piece on it once.
    public var coveredTiles: Set<TileCoordinate> {
        paved.union(standing.keys)
    }

    /// The tiles that hold paving, with or without a piece on it.
    public var pavedTiles: Set<TileCoordinate> {
        paved
    }

    /// The anchors of `kind`, by row, then column.
    public func anchors(of kind: DecorationKind) -> [TileCoordinate] {
        rows[kind] ?? []
    }

    /// The piece standing on `tile`, paving apart.
    public func piece(at tile: TileCoordinate) -> Piece? {
        standing[tile]
    }

    /// The paving on `tile`.
    public func paving(at tile: TileCoordinate) -> Piece? {
        paved.contains(tile) ? Piece(kind: .paving, anchor: tile) : nil
    }

    public func covers(_ tile: TileCoordinate) -> Bool {
        paved.contains(tile) || standing[tile] != nil
    }

    func holds(_ piece: Piece) -> Bool {
        piece.kind == .paving ? paved.contains(piece.anchor) : standing[piece.anchor] == piece
    }

    mutating func add(_ piece: Piece) {
        var row = rows[piece.kind] ?? []
        let index = row.firstIndex { ($0.y, $0.x) > (piece.anchor.y, piece.anchor.x) } ?? row.endIndex
        row.insert(piece.anchor, at: index)
        rows[piece.kind] = row
        if piece.kind == .paving {
            paved.insert(piece.anchor)
        } else {
            for tile in piece.tiles {
                standing[tile] = piece
            }
        }
    }

    mutating func remove(_ piece: Piece) {
        rows[piece.kind]?.removeAll { $0 == piece.anchor }
        if rows[piece.kind]?.isEmpty == true { rows[piece.kind] = nil }
        if piece.kind == .paving {
            paved.remove(piece.anchor)
        } else {
            for tile in piece.tiles {
                standing[tile] = nil
            }
        }
    }
}

/// `{"tree": [x, y, x, y]}`: a few bytes a piece.
extension DecorationLayer: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        for (name, numbers) in try container.decode([String: [Int]].self) {
            guard let kind = DecorationKind(rawValue: name), numbers.count.isMultiple(of: 2) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "bad decorations: \(name)")
            }
            for index in stride(from: 0, to: numbers.count, by: 2) {
                add(Piece(kind: kind, anchor: TileCoordinate(x: numbers[index], y: numbers[index + 1])))
            }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Dictionary(uniqueKeysWithValues: rows.map { kind, anchors in
            (kind.rawValue, anchors.flatMap { [$0.x, $0.y] })
        }))
    }
}
