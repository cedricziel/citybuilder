import Foundation

/// Whether the game is advancing, told by its snapshots: nothing tells CityAudio it is paused,
/// or holds for a card.
struct SimulationPulse {
    /// A running game sends a snapshot every 0.1 s.
    private static let stillAfter = 0.35
    /// A stalled main thread is not a pause: one late clock firing counts as one.
    static let longestStep = 0.1

    private var quiet = Double.infinity

    var isStill: Bool {
        quiet > Self.stillAfter
    }

    /// A snapshot arrived.
    mutating func beat() {
        quiet = 0
    }

    /// The audio clock moved on by `dt` seconds.
    mutating func pass(_ dt: Double) {
        quiet += min(dt, Self.longestStep)
    }
}
