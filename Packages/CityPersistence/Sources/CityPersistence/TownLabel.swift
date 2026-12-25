import Foundation

/// What of a town's details its record carries, so that every Apple TV on the
/// account shows them (design D11 of `safe-town-saves`).
public struct TownLabel: Codable, Equatable, Sendable {
    /// The player's own name, nil while the town has its original one.
    public var name: String?
    /// When the player last renamed the town.
    public var renamedAt: Date?
    public var defaultName: String
    public var origin: TownInfo.Origin

    public init(name: String? = nil, renamedAt: Date? = nil, defaultName: String, origin: TownInfo.Origin = .freePlay) {
        self.name = name
        self.renamedAt = renamedAt
        self.defaultName = defaultName
        self.origin = origin
    }

    /// This device's label with the record's taken in. The later rename wins,
    /// and on a tie the record's name does, so that both sides settle it the
    /// same way. The record says what a town is called without a name, and
    /// fills in where it comes from.
    func merged(with record: TownLabel) -> TownLabel {
        let theirs = record.renamedAt ?? .distantPast, ours = renamedAt ?? .distantPast
        let takesTheirs = theirs > ours || theirs == ours && record.name != nil
        return TownLabel(
            name: takesTheirs ? record.name : name,
            renamedAt: takesTheirs ? record.renamedAt : renamedAt,
            defaultName: record.defaultName,
            origin: origin == .freePlay ? record.origin : origin
        )
    }
}
