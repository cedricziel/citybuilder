import CityCore
import Foundation

/// Residents strolling the roads near their house. Drawn from the
/// snapshot, never simulated. Spec: `rendering-2_5d` / Residents stroll
/// the streets (design D4 of `add-city-life`).
public enum StrollerPlanner {
    public struct Stroller: Hashable, Sendable {
        public let house: EntityID
        public let slot: Int
        /// The stroller walks from `from` toward `to`; `progress` is 0…1.
        public let from: TileCoordinate
        public let to: TileCoordinate
        public let progress: Double

        /// The diagonal it walks along; sprites carry their light, so they are never mirrored.
        public var facing: SpriteAtlas.WalkerFacing {
            SpriteAtlas.WalkerFacing(stepX: Double(to.x - from.x), stepY: Double(to.y - from.y))
        }
    }

    static let maxPerHouse = 3
    static let residentsPerStroller: UInt32 = 3
    static let reach = 3
    static let ticksPerTile: UInt64 = 12

    public static func strollers(in snapshot: WorldSnapshot) -> [Stroller] {
        plan(in: snapshot).strollers
    }

    /// Where residents walk: the roads, and paving that no piece stands on.
    static func ways(in snapshot: WorldSnapshot) -> Set<TileCoordinate> {
        let roads = Set(snapshot.buildings.values.filter { $0.kind == .road && $0.state == .operational }.map(\.anchor))
        guard let layer = snapshot.decorations else { return roads }
        return roads.union(layer.pavedTiles.filter { layer.piece(at: $0) == nil })
    }

    /// The strollers out walking, and the seats of those who stopped at a decoration instead.
    static func plan(in snapshot: WorldSnapshot) -> (strollers: [Stroller], seats: [DecorCrowdPlanner.Seat]) {
        guard residentsOut(atTick: snapshot.tickCount) else { return ([], []) }
        let roads = ways(in: snapshot)
        var result: [Stroller] = []
        var counts: [EntityID: Int] = [:]
        for (id, pop) in snapshot.housePopulations.sorted(by: { $0.key.raw < $1.key.raw }) {
            let count = min(maxPerHouse, Int(pop.population / residentsPerStroller))
            guard count > 0, let house = snapshot.buildings[id] else { continue }
            let route = nearbyRoads(of: house, in: roads)
            guard route.count > 1 else { continue }
            counts[id] = count
            for slot in 0 ..< count {
                result.append(walk(house: id, slot: slot, route: route, tick: snapshot.tickCount))
            }
        }
        let seats = DecorCrowdPlanner.seats(in: snapshot, walkers: counts)
        let stopped = Set(seats.map(\.house))
        result.removeAll { stopped.contains($0.house) && $0.slot + 1 == counts[$0.house] }
        return (result, seats)
    }

    /// A walk along the roads near the house: from the road tile nearest the footprint, the shortest
    /// road path to the farthest road tile it can reach without leaving `reach` of the house. Every
    /// step joins two orthogonally adjacent road tiles, so a stroller never cuts across a plot.
    /// Deterministic: ties break by distance, then reading order, and the search visits neighbours in
    /// a fixed order.
    static func nearbyRoads(of house: Building, in roads: Set<TileCoordinate>) -> [TileCoordinate] {
        let footprint = house.footprint
        let xs = (house.anchor.x - reach) ... (house.anchor.x + footprint.width - 1 + reach)
        let ys = (house.anchor.y - reach) ... (house.anchor.y + footprint.height - 1 + reach)
        // Only the tiles in reach are looked up, however long the town's roads are.
        let near = Set(ys.flatMap { y in xs.map { TileCoordinate(x: $0, y: y) } }.filter(roads.contains))
        // Distance from the footprint, in tiles along each axis outside it.
        func gap(_ tile: TileCoordinate) -> Int {
            let dx = max(house.anchor.x - tile.x, 0, tile.x - (house.anchor.x + footprint.width - 1))
            let dy = max(house.anchor.y - tile.y, 0, tile.y - (house.anchor.y + footprint.height - 1))
            return dx + dy
        }
        guard let start = near.min(by: { (gap($0), $0.y, $0.x) < (gap($1), $1.y, $1.x) }) else { return [] }
        var parent: [TileCoordinate: TileCoordinate] = [start: start]
        var frontier = [start], farthest = start
        while !frontier.isEmpty {
            var next: [TileCoordinate] = []
            for tile in frontier {
                for (dx, dy) in [(1, 0), (0, 1), (-1, 0), (0, -1)] {
                    let step = TileCoordinate(x: tile.x + dx, y: tile.y + dy)
                    guard near.contains(step), parent[step] == nil else { continue }
                    parent[step] = tile
                    next.append(step)
                }
            }
            if let last = next.min(by: { ($0.y, $0.x) < ($1.y, $1.x) }) { farthest = last }
            frontier = next
        }
        var route = [farthest]
        while let tile = route.last, tile != start, let back = parent[tile] {
            route.append(back)
        }
        return route.reversed()
    }

    /// Back and forth along the route; each slot starts at a different
    /// point so strollers of one house spread out.
    static func walk(house: EntityID, slot: Int, route: [TileCoordinate], tick: UInt64) -> Stroller {
        let legs = UInt64(2 * (route.count - 1))
        let offset = UInt64(house.raw) &* 7 &+ UInt64(slot) * legs / UInt64(maxPerHouse)
        let step = (tick / ticksPerTile &+ offset) % legs
        let progress = Double(tick % ticksPerTile) / Double(ticksPerTile)
        let index = Int(step)
        let forward = index < route.count - 1
        let fromIndex = forward ? index : Int(legs) - index
        let toIndex = forward ? fromIndex + 1 : fromIndex - 1
        return Stroller(house: house, slot: slot, from: route[fromIndex], to: route[toIndex], progress: progress)
    }
}

/// The strollers of the latest snapshot. They follow its tick, buildings and households alone, so the
/// frames between ticks reuse them: a snapshot field the planner reads belongs in `Inputs`.
struct StrollerPlanCache {
    private struct Inputs: Equatable {
        let tick: UInt64
        let buildings: [EntityID: Building]
        let households: [EntityID: HousePopulation]
        let decorations: DecorationLayer?
        /// Nobody stops at a decoration from far out.
        let near: Bool
    }

    private var inputs: Inputs?
    private var strollers: [StrollerPlanner.Stroller] = []
    /// Those who stopped at a decoration instead of walking, as of the last plan.
    private(set) var seats: [DecorCrowdPlanner.Seat] = []
    /// How many times the planner ran; for tests.
    private(set) var computations = 0

    mutating func strollers(in snapshot: WorldSnapshot) -> [StrollerPlanner.Stroller] {
        let latest = Inputs(
            tick: snapshot.tickCount, buildings: snapshot.buildings, households: snapshot.housePopulations,
            decorations: snapshot.decorations, near: snapshot.camera.zoom >= PlazaCrowdPlanner.minZoom
        )
        if latest != inputs {
            (strollers, seats) = StrollerPlanner.plan(in: snapshot)
            computations += 1
        }
        // Kept even when equal: collections that share storage compare without being walked.
        inputs = latest
        return strollers
    }
}
