import Foundation

/// An island someone lives or builds on, as "Ships & islands" lists it. Spec:
/// `platform-shells` / Ships and islands.
public struct IslandPlace: Equatable, Sendable {
    public let islandID: IslandID
    public let owner: Owner
    public let isHome: Bool
    /// Residents in the owner's houses there.
    public let residents: Int
    /// Whether the luxury's crop grows there; false when it is not an island game.
    public let growsLuxury: Bool
    public let hasTownCenter: Bool
    /// The middle of its town center, else of the owner's oldest building there.
    public let focus: TileCoordinate
}

/// What a ship of the player's does now.
public enum ShipErrand: Equatable, Sendable {
    /// It has no route. In an island game, the islands of the sailing steps
    /// that have no port yet.
    case atAnchor(portsMissingOn: [IslandID])
    /// It lies in a port of its route.
    case inPort(on: IslandID, route: RouteID)
    /// `from` is the route's stop before `to`, if the ship carries what it
    /// loads there; else nil, as for a ship on its way to the first stop.
    case sailing(from: IslandID?, to: IslandID, route: RouteID)
    /// Its route ended or broke, and it heads for the nearest port.
    case turningBack
}

public extension World {
    /// Home first, then the colony, the player's other islands and the rivals'.
    /// Looks at every building, so ask once a tick at most.
    var islandPlaces: [IslandPlace] {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map), colony = colonyIslandID, garden = culture.luxuryChain.garden
        var built: [IslandID: [Building]] = [:]
        for building in buildings.values {
            guard let island = islandFor(building: building, tileToIsland: map), building.owner == owner(ofIsland: island) else { continue }
            built[island, default: []].append(building)
        }
        func rank(_ place: IslandPlace) -> Int {
            place.owner != .player ? 3 : place.isHome ? 0 : place.islandID == colony ? 1 : 2
        }
        return islands.compactMap { island -> IslandPlace? in
            let standing = (built[island.id] ?? []).sorted { $0.id.raw < $1.id.raw }
            let townCenter = standing.first { $0.kind == .townCenter }
            guard let shown = townCenter ?? standing.first, let owner = owner(ofIsland: island.id) else { return nil }
            return IslandPlace(
                islandID: island.id,
                owner: owner,
                isHome: island.id == home,
                residents: standing.reduce(0) { $0 + Int(populations[$1.id]?.population ?? 0) },
                growsLuxury: isIslandGame && island.grows(garden),
                hasTownCenter: townCenter != nil,
                focus: TileCoordinate(x: shown.anchor.x + shown.footprint.width / 2, y: shown.anchor.y + shown.footprint.height / 2)
            )
        }
        .sorted { (rank($0), $0.islandID) < (rank($1), $1.islandID) }
    }

    /// The player's ships that take orders: all but the settlers' until it has
    /// landed.
    var fleet: [EntityID: Ship] {
        ships.filter { $0.value.owner == .player && !isSettlerShip($0.key) }
    }

    /// What each ship of the fleet does.
    var shipErrands: [EntityID: ShipErrand] {
        let map = tileToIslandMap()
        let missing = islandsWithoutPort(map: map)
        return fleet.mapValues { errand(of: $0, portsMissingOn: missing, map: map) }
    }
}

private extension World {
    func errand(of ship: Ship, portsMissingOn missing: [IslandID], map: [TileCoordinate: IslandID]) -> ShipErrand {
        guard ship.state != .idle else { return .atAnchor(portsMissingOn: missing) }
        guard ship.state != .returning, let id = ship.routeID, let route = routes[id], !route.state.isBroken else { return .turningBack }
        let count = route.waypoints.count
        // From the ship's next waypoint once around the route.
        let stops = (0 ..< count).compactMap { step -> (port: PortID, island: IslandID)? in
            guard case let .port(port) = route.waypoints[(ship.waypointIdx + step) % count] else { return nil }
            return buildings[port].flatMap { islandFor(building: $0, tileToIsland: map) }.map { (port, $0) }
        }
        guard let next = stops.first, let last = stops.last else { return .turningBack }
        guard ship.state != .docked else { return .inPort(on: next.island, route: id) }
        let bringsLoad = (route.manifest[last.port] ?? []).contains { action in
            if case let .loadUpTo(good, _) = action { ship.cargo[good] != nil } else { false }
        }
        return .sailing(from: bringsLoad ? last.island : nil, to: next.island, route: id)
    }

    /// The luxury's island and home, as far as the player has no port there,
    /// not even one under construction.
    func islandsWithoutPort(map: [TileCoordinate: IslandID]) -> [IslandID] {
        guard let target = luxuryIslandID, let home = homeIslandID(in: map) else { return [] }
        let ports = Set(buildings.values.filter { $0.kind == .port && $0.owner == .player }.compactMap {
            islandFor(building: $0, tileToIsland: map)
        })
        return (target == home ? [home] : [home, target]).filter { !ports.contains($0) }
    }
}
