import CityCore
import Foundation

/// What Your Towns shows of a town, kept beside its save and rebuilt from it
/// when lost (design D6 of `safe-town-saves`). Later fields must be optional:
/// a file that doesn't decode loses the player's name.
public struct TownInfo: Codable, Equatable, Sendable {
    public enum Origin: Codable, Equatable, Sendable {
        case freePlay
        case scenario(String)
        case chapter(String)
    }

    public enum Outcome: String, Codable, Sendable {
        case running, won, lost
    }

    public struct Summary: Codable, Equatable, Sendable {
        public let age: Age
        public let year: Int
        public let residents: Int
        public let outcome: Outcome
        /// Of the goals the win needs; bonus goals don't count.
        public let goalsMet: Int
        public let goalsTotal: Int

        public init(world: World) {
            let required = world.goals.filter { !$0.isBonus }
            age = world.age
            year = world.date.year
            residents = world.playerPopulation
            outcome = if world.scenarioWon {
                .won
            } else if world.isLost {
                .lost
            } else {
                .running
            }
            goalsMet = required.count(where: \.isMet)
            goalsTotal = required.count
        }
    }

    /// Size and date of a save file: enough to tell that it changed.
    struct Stamp: Codable, Equatable, Sendable {
        let size: Int
        let modified: Date
    }

    /// The player's own name, nil until the town is renamed.
    public var name: String?
    /// When the player last did that. Lost details have none, so they never
    /// win over a rename.
    public var renamedAt: Date?
    /// Shown for a free-play town without a name of its own.
    public var defaultName: String
    public var origin: Origin
    public var created: Date
    public var summary: Summary
    /// The save `summary` describes.
    var save: Stamp
    /// The format that save was written in, so that a build too old to open it
    /// doesn't take these details for current.
    var saveVersion: Int?
}
