import CityCore
import Foundation

/// An earlier state of a town that can be opened.
public struct EarlierSave: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// The save before the current one.
        case previous
        case checkpoint
        /// What the last session started from.
        case sessionStart
    }

    public let kind: Kind
    public let writtenAt: Date?
    public let season: Season
    public let summary: TownInfo.Summary
    let file: URL
}

public extension SaveStore {
    /// The town is being opened from `loaded`: that state is kept.
    func keepSessionStart(gameID _: UUID, loaded _: LoadedSave) {}

    /// The earlier states of a town that can be opened, newest first.
    func earlierSaves(gameID _: UUID) -> [EarlierSave] {
        []
    }

    /// Makes a new town from `earlier`, leaving the town it came from alone.
    func openAsNewTown(_: EarlierSave, of _: UUID, named _: String) throws -> UUID {
        throw SaveError.ioFailed(reason: "not yet")
    }

    /// Waits for checkpoints still being written. For tests.
    internal func finishUpkeep() {}
}
