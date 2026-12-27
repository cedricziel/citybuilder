import CityCore
import Foundation

/// The sounds of the player's ships. `bindings.json` names each as `ship.<name>`.
enum ShipSound: String, CaseIterable {
    case bell, cargo, sail, water

    var key: String {
        "ship.\(rawValue)"
    }
}

/// A position on the map, in tiles.
struct ShipPoint: Equatable {
    let x: Double
    let y: Double

    init(_ position: Fixed2D) {
        x = Double(position.x.raw) / Double(Fixed.scale)
        y = Double(position.y.raw) / Double(Fixed.scale)
    }

    init(_ tile: TileCoordinate) {
        x = Double(tile.x)
        y = Double(tile.y)
    }

    func distance(to other: ShipPoint) -> Double {
        hypot(x - other.x, y - other.y)
    }
}

/// Something a ship did that has a sound.
struct ShipMoment: Equatable {
    let sound: ShipSound
    let ship: EntityID
    let port: EntityID?
    let point: ShipPoint
}

/// Reads what the player's ships did by comparing each snapshot with the one before; the
/// simulation reports no event for it. A ship seen for the first time has done nothing yet.
/// Spec: `audio-playback` / Ship sounds.
struct ShipWatch {
    /// A ship in port longer than this waited there; a quicker call rings the bell only.
    static let realWaitSeconds = 3.0
    /// The most ticks one timer firing runs, so the farthest a ship gets between two snapshots.
    private static let ticksPerLook = 3.0

    private struct Seen {
        let ship: Ship
        /// The play time it docked at, while it is docked.
        let dockedAt: TimeInterval?
    }

    private var seen: [EntityID: Seen] = [:]

    /// What happened since the last snapshot, `played` seconds of play into the game.
    mutating func moments(in snapshot: WorldSnapshot, played: TimeInterval) -> [ShipMoment] {
        var moments: [ShipMoment] = []
        var now: [EntityID: Seen] = [:]
        for ship in snapshot.ships where ship.owner == .player {
            let before = seen[ship.id]
            var dockedAt: TimeInterval?
            if ship.state == .docked {
                dockedAt = before?.dockedAt ?? played
            }
            now[ship.id] = Seen(ship: ship, dockedAt: dockedAt)
            guard let before else { continue }
            let waited = before.dockedAt.map { played - $0 > Self.realWaitSeconds } ?? false
            moments += Self.sounds(from: before.ship, to: ship, waited: waited, in: snapshot).map { sound, port in
                ShipMoment(sound: sound, ship: ship.id, port: port, point: ShipPoint(ship.position))
            }
        }
        seen = now
        return moments
    }

    private static func sounds(
        from before: Ship, to ship: Ship, waited: Bool, in snapshot: WorldSnapshot
    ) -> [(ShipSound, EntityID?)] {
        switch (before.state, ship.state) {
        case (.docked, _):
            guard waited else { return [] }
            var sounds: [(ShipSound, EntityID?)] = []
            if ship.cargo != before.cargo { sounds.append((.cargo, nil)) }
            if ship.state == .sailing || ship.state == .returning { sounds.append((.sail, nil)) }
            return sounds
        case (_, .docked):
            return [(.bell, port(of: ship, in: snapshot))]
        case (.sailing, .sailing) where ship.waypointIdx != before.waypointIdx:
            // It docked and left between two snapshots, unless the route was edited under it.
            guard let port = port(of: before, in: snapshot), ship.routeID == before.routeID,
                  let route = ship.routeID.flatMap({ snapshot.routes[$0] }),
                  let mooring = mooring(of: port, in: snapshot)
            else { return [] }
            let reach = Double(route.speed.raw) / Double(Fixed.scale) * ticksPerLook + 0.5
            return ShipPoint(ship.position).distance(to: mooring) <= reach ? [(.bell, port)] : []
        case (.returning, .idle):
            // Home at a port; a ship that finds none idles where it is.
            let here = ShipPoint(ship.position)
            let home = snapshot.buildings.values.first {
                $0.kind == .port && ShipPoint($0.shipAnchor ?? $0.anchor).distance(to: here) <= 0.5
            }
            return home.map { [(.bell, $0.id)] } ?? []
        default:
            return []
        }
    }

    /// The port at the ship's waypoint, if that is one.
    private static func port(of ship: Ship, in snapshot: WorldSnapshot) -> EntityID? {
        guard let id = ship.routeID, let waypoints = snapshot.routes[id]?.waypoints, !waypoints.isEmpty,
              case let .port(port) = waypoints[ship.waypointIdx % waypoints.count]
        else { return nil }
        return port
    }

    private static func mooring(of port: EntityID, in snapshot: WorldSnapshot) -> ShipPoint? {
        snapshot.buildings[port].map { ShipPoint($0.shipAnchor ?? $0.anchor) }
    }
}
