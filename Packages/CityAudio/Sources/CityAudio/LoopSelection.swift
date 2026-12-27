import CityCore

/// Which wanted loops hold a player: the `limit` loudest where the camera is, at most `perSound`
/// of them with the same sound. A silent loop holds none. It takes more to get a player than to
/// keep one, so a workshop at the edge of silence doesn't start and stop it, and a playing loop
/// counts louder than it is, so panning doesn't swap equals back and forth. Loops without a place
/// play at full and rank after placed ones, in entity order so the choice is stable.
/// Spec: `audio-playback` / Loop players follow their buildings.
enum LoopSelection {
    static let defaultLimit = 8
    /// -28 dB to join, -48 dB to be dropped.
    static let joinGain = 0.04
    static let leaveGain = 0.004
    /// 3 dB.
    static let holdBoost = 1.4

    /// `wanted` maps each loop to how loud its place is, or nil when it has none.
    static func audible(
        _ wanted: [EntityID: Double?],
        playing: Set<EntityID> = [],
        sounds: [EntityID: String] = [:],
        perSound: Int? = nil,
        limit: Int = defaultLimit
    ) -> Set<EntityID> {
        let ranked = wanted.compactMap { entity, gain -> (entity: EntityID, rank: Double)? in
            guard let gain else { return (entity, 0) }
            let held = playing.contains(entity)
            guard gain >= (held ? leaveGain : joinGain) else { return nil }
            return (entity, held ? gain * holdBoost : gain)
        }
        .sorted { $0.rank == $1.rank ? $0.entity.raw < $1.entity.raw : $0.rank > $1.rank }
        var counts: [String: Int] = [:]
        let allowed = ranked.filter { candidate in
            guard let perSound, let sound = sounds[candidate.entity] else { return true }
            counts[sound, default: 0] += 1
            return counts[sound, default: 0] <= perSound
        }
        return Set(allowed.prefix(limit).map(\.entity))
    }

    /// Tiles between `first` and `second`.
    static func distance(_ first: TileCoordinate, _ second: TileCoordinate) -> Double {
        let dx = Double(second.x - first.x)
        let dy = Double(second.y - first.y)
        return (dx * dx + dy * dy).squareRoot()
    }
}
