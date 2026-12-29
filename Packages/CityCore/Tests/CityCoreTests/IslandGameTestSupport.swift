import Foundation
@testable import CityCore

/// A new sandbox island game on the archipelago. The seed sweeps ask for the
/// same worlds again and again, and generating one is slow in a debug build,
/// so each is made once a run.
func islandGame(
    seed: UInt64 = 0, culture: Culture = .northernEuropean, difficulty: Difficulty = .normal, rivals: Bool = true,
    islandsToSettle: Bool = false
) -> World {
    islandGames.world(IslandGames.Key(
        seed: seed, culture: culture, difficulty: difficulty, rivals: rivals, islandsToSettle: islandsToSettle
    ))
}

private let islandGames = IslandGames()

private final class IslandGames: @unchecked Sendable {
    struct Key: Hashable {
        let seed: UInt64
        let culture: Culture
        let difficulty: Difficulty
        let rivals: Bool
        let islandsToSettle: Bool
    }

    /// One lock a world, so only tests that want the same one wait.
    private final class Slot {
        let lock = NSLock()
        var world: World?
    }

    private let lock = NSLock()
    private var slots: [Key: Slot] = [:]

    func world(_ key: Key) -> World {
        let slot = slot(key)
        slot.lock.lock()
        defer { slot.lock.unlock() }
        if let world = slot.world { return world }
        let world = World.newGame(
            layout: .archipelago, seed: key.seed, culture: key.culture, difficulty: key.difficulty,
            rivals: key.rivals, islandGame: true, islandsToSettle: key.islandsToSettle
        )
        slot.world = world
        return world
    }

    private func slot(_ key: Key) -> Slot {
        lock.lock()
        defer { lock.unlock() }
        let slot = slots[key] ?? Slot()
        slots[key] = slot
        return slot
    }
}
