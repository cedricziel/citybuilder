import CityCore
import Foundation

/// A town at one moment, as far as a list of its saves needs it.
public struct TownSave: Equatable, Sendable {
    /// In the order of the name a save goes by when it is kept under two.
    public enum Kind: Int, Sendable {
        case now, previous, checkpoint, sessionStart
    }

    public var kind: Kind
    public var writtenAt: Date
    public var date: GameDate
    public var residents: Int
    /// Where the store keeps it.
    public var file: URL

    public init(kind: Kind, writtenAt: Date, date: GameDate, residents: Int, file: URL) {
        self.kind = kind
        self.writtenAt = writtenAt
        self.date = date
        self.residents = residents
        self.file = file
    }
}

/// The saves of a town that open.
public struct TownHistory: Equatable, Sendable {
    /// Nil when the town's own save doesn't open.
    public var now: TownSave?
    public var earlier: [TownSave]

    public init(now: TownSave? = nil, earlier: [TownSave] = []) {
        self.now = now
        self.earlier = earlier
    }
}
