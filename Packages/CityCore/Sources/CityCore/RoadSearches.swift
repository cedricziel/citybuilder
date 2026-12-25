import Foundation

/// What searches over one road network found: a function of the roads
/// alone, so it holds until a road is laid or removed, whatever else is
/// built, burnt or demolished. Producers ask for the same paths tick after
/// tick while their goods wait for a full cart.
/// Spec: `road-network` / Pathfinding cache invalidation.
///
/// Copies of a world share it, also across threads, hence the lock.
final class RoadSearches: @unchecked Sendable {
    private struct Trip: Hashable {
        let start: TileCoordinate
        let goal: TileCoordinate
    }

    private struct Reach: Hashable {
        let sources: [TileCoordinate]
        let limit: Int
    }

    /// Paths kept at most, then it starts over. Carriers that turn round
    /// anywhere on the road would otherwise add up without a bound. A town
    /// with 1,200 roads keeps about 900 paths, under 1 MB.
    static let pathLimit = 2048

    /// Footprints whose roads are kept at most, then it starts over. A fire
    /// watch's placement preview asks about spots that are never built.
    static let besideLimit = 4096

    private struct Plot: Hashable {
        let anchor: TileCoordinate
        let footprint: Footprint
    }

    private let lock = NSLock()
    private var paths: [Trip: [TileCoordinate]?] = [:]
    private var reaches: [Reach: [TileCoordinate: Int]] = [:]
    private var labels: [TileCoordinate: Int]?
    private var besides: [Plot: AccessRoads] = [:]
    private var searched = 0

    /// Footprints whose roads are kept, for tests.
    var keptFootprints: Int {
        lock.withLock { besides.count }
    }

    /// Searches that ran because nothing was kept yet, for tests.
    var runs: Int {
        lock.withLock { searched }
    }

    /// The kept path from `start` to `goal`, or what `search` finds. "No
    /// path" is kept too.
    func path(
        from start: TileCoordinate, to goal: TileCoordinate, search: () -> [TileCoordinate]?
    ) -> [TileCoordinate]? {
        let trip = Trip(start: start, goal: goal)
        if let kept = lock.withLock({ paths[trip] }) { return kept }
        let found = search()
        lock.withLock {
            if paths.count >= Self.pathLimit { paths.removeAll(keepingCapacity: true) }
            paths[trip] = .some(found)
            searched += 1
        }
        return found
    }

    func reach(
        from sources: [TileCoordinate], upTo limit: Int, search: () -> [TileCoordinate: Int]
    ) -> [TileCoordinate: Int] {
        let key = Reach(sources: sources, limit: limit)
        if let kept = lock.withLock({ reaches[key] }) { return kept }
        let found = search()
        lock.withLock {
            reaches[key] = found
            searched += 1
        }
        return found
    }

    /// The roads beside a footprint, scanned once. Carriers ask for every
    /// candidate store every tick, and a scan reads the whole perimeter.
    func access(anchor: TileCoordinate, footprint: Footprint, scan: () -> AccessRoads) -> AccessRoads {
        let plot = Plot(anchor: anchor, footprint: footprint)
        if let kept = lock.withLock({ besides[plot] }) { return kept }
        let found = scan()
        lock.withLock {
            if besides.count >= Self.besideLimit { besides.removeAll(keepingCapacity: true) }
            besides[plot] = found
        }
        return found
    }

    func labels(search: () -> [TileCoordinate: Int]) -> [TileCoordinate: Int] {
        if let kept = lock.withLock({ labels }) { return kept }
        let found = search()
        lock.withLock {
            labels = found
            searched += 1
        }
        return found
    }
}
