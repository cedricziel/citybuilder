import Foundation

// Which road tiles beside a building serve it. Spec: `road-network` /
// A building uses any road beside it.

/// The road tiles that stand for a building: the first in scan order of
/// each road network beside its footprint. Most buildings touch one, so the
/// first is kept apart and holding it allocates nothing.
struct AccessRoads: Sequence {
    private(set) var first: TileCoordinate?
    private var others: [TileCoordinate] = []

    init(_ road: TileCoordinate? = nil) {
        first = road
    }

    fileprivate mutating func add(_ road: TileCoordinate, labels: () -> [TileCoordinate: Int]) {
        guard let first else {
            self.first = road
            return
        }
        let labels = labels()
        let network = labels[road]
        if labels[first] != network, !others.contains(where: { labels[$0] == network }) {
            others.append(road)
        }
    }

    func makeIterator() -> Iterator {
        Iterator(roads: self)
    }

    struct Iterator: IteratorProtocol {
        fileprivate let roads: AccessRoads
        fileprivate var index = 0

        mutating func next() -> TileCoordinate? {
            defer { index += 1 }
            if index == 0 { return roads.first }
            return index <= roads.others.count ? roads.others[index - 1] : nil
        }
    }
}

extension World {
    /// Returns the first road tile orthogonally adjacent to the footprint in
    /// scan order, or nil if there is none. It says only that a road touches
    /// the building; to send something there, use `accessRoads`.
    func anyAdjacentRoad(anchor: TileCoordinate, footprint: Footprint) -> TileCoordinate? {
        var found: TileCoordinate?
        visitAdjacentRoads(anchor: anchor, footprint: footprint) {
            found = $0
            return false
        }
        return found
    }

    func accessRoads(anchor: TileCoordinate, footprint: Footprint) -> AccessRoads {
        roadGraph.searches.access(anchor: anchor, footprint: footprint) {
            scannedRoads(anchor: anchor, footprint: footprint)
        }
    }

    /// `accessRoads` without keeping the answer, for a footprint where
    /// nothing stands.
    func scannedRoads(anchor: TileCoordinate, footprint: Footprint) -> AccessRoads {
        var roads = AccessRoads()
        visitAdjacentRoads(anchor: anchor, footprint: footprint) {
            roads.add($0, labels: roadGraph.componentLabels)
            return true
        }
        return roads
    }

    func accessRoads(of building: Building) -> AccessRoads {
        accessRoads(anchor: building.anchor, footprint: building.footprint)
    }

    /// The road tiles to travel between two sides: the first of `starts`
    /// whose network one of `goals` is on. Nil when they share none.
    func joinedRoads(_ starts: AccessRoads, _ goals: AccessRoads) -> (start: TileCoordinate, goal: TileCoordinate)? {
        guard starts.first != nil, goals.first != nil else { return nil }
        let labels = roadGraph.componentLabels()
        for start in starts {
            guard let network = labels[start] else { continue }
            if let goal = goals.first(where: { labels[$0] == network }) {
                return (start, goal)
            }
        }
        return nil
    }

    /// Whether any of `roads` is on one of `networks`.
    func isBeside(_ roads: AccessRoads, networks: Set<Int>) -> Bool {
        let labels = roadGraph.componentLabels()
        return roads.contains { labels[$0].map(networks.contains) ?? false }
    }

    /// The labels of the road networks beside any of `buildings`.
    func roadNetworks(beside buildings: [Building]) -> Set<Int> {
        let labels = roadGraph.componentLabels()
        return Set(buildings.flatMap { accessRoads(of: $0).compactMap { labels[$0] } })
    }

    /// Visits the road tiles beside the footprint, row-major around each of
    /// its tiles, while `visit` returns true. A tile beside two footprint
    /// tiles may be visited twice. It runs per house every tick, so it
    /// allocates nothing.
    private func visitAdjacentRoads(anchor: TileCoordinate, footprint: Footprint, _ visit: (TileCoordinate) -> Bool) {
        /// The footprint is a rectangle, tested by its bounds.
        func inside(_ tile: TileCoordinate) -> Bool {
            tile.x >= anchor.x && tile.x < anchor.x + footprint.width
                && tile.y >= anchor.y && tile.y < anchor.y + footprint.height
        }
        for dy in 0 ..< footprint.height {
            for dx in 0 ..< footprint.width {
                let x = anchor.x + dx, y = anchor.y + dy
                for (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)] {
                    let neighbor = TileCoordinate(x: nx, y: ny)
                    if !inside(neighbor), roadGraph.isConnected(neighbor), !visit(neighbor) { return }
                }
            }
        }
    }
}
