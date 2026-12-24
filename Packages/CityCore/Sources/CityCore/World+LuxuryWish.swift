import Foundation

/// What a house of an island game asked for: its culture's luxury, whose crop
/// does not grow there. Spec: `platform-shells` / A house asks for the luxury.
public struct LuxuryWish: Equatable, Sendable {
    public let chain: LuxuryChain
    /// The island to send the player to.
    public let islandID: IslandID
}

public extension World {
    /// The wish from the tick a house asks until a ship lands the luxury or
    /// its crop at home; nil in every other game.
    var luxuryWish: LuxuryWish? {
        guard let islandGame, islandGame.luxuryFrom == nil, let start = islandGame.askedFrom,
              let island = island(toGrow: culture.luxuryChain.garden, from: start)
        else { return nil }
        return LuxuryWish(chain: culture.luxuryChain, islandID: island.id)
    }

    /// Whether a ship sails a route that lands the luxury or its crop at home.
    var shipsLuxuryHome: Bool {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        return ships.values.contains { ship in
            guard ship.owner == .player, let route = ship.routeID.flatMap({ routes[$0] }), !route.state.isBroken else { return false }
            return route.manifest.contains { port, actions in
                guard let port = buildings[port], port.owner == .player else { return false }
                return islandFor(building: port, tileToIsland: map) == home && actions.contains { action in
                    if case let .unloadUpTo(good, _) = action { isLuxury(good) } else { false }
                }
            }
        }
    }
}

extension World {
    private func isLuxury(_ good: Good) -> Bool {
        good == culture.luxuryChain.raw || good == culture.luxuryChain.good
    }

    /// Asks once per game, when a full citizen house lacks only the luxury.
    mutating func askForLuxury(_ house: Building, missing: [Good]?, events: inout [WorldEvent]) {
        guard let islandGame, islandGame.askedFrom == nil, islandGame.luxuryFrom == nil,
              missing == [culture.luxury], house.owner == .player
        else { return }
        let garden = culture.luxuryChain.garden
        guard let here = islandFor(building: house, tileToIsland: tileToIslandMap()),
              islands.contains(where: { $0.id == here && !$0.grows(garden) }),
              island(toGrow: garden, from: here) != nil, !shipsLuxuryHome
        else { return }
        self.islandGame?.askedFrom = here
        events.append(.houseAskedForLuxury(house: house.id))
    }

    /// Credits the ship once per game, when a house at home becomes merchants
    /// after a ship landed the luxury or its crop. Spec: `platform-shells` /
    /// The first merchants after sailing.
    mutating func thankTheShip(_ house: Building, events: inout [WorldEvent]) {
        guard let islandGame, !islandGame.hasThanked, let from = islandGame.luxuryFrom, house.owner == .player else { return }
        let map = tileToIslandMap()
        guard islandFor(building: house, tileToIsland: map) == homeIslandID(in: map) else { return }
        self.islandGame?.hasThanked = true
        events.append(.shipThankedForLuxury(house: house.id, from: from))
    }

    /// Notes the island the first luxury or crop came home from: where the
    /// ship's route loads it, else the colony.
    mutating func noteLuxuryLanding(_ good: Good, ship: Ship, map: [TileCoordinate: IslandID]) {
        guard isIslandGame, islandGame?.luxuryFrom == nil, isLuxury(good) else { return }
        let loadedAt = (ship.routeID.flatMap { routes[$0] }?.manifest ?? [:]).filter { _, actions in
            actions.contains { if case .loadUpTo(good, _) = $0 { true } else { false } }
        }
        let origins = loadedAt.keys.compactMap { buildings[$0] }.compactMap { islandFor(building: $0, tileToIsland: map) }
        let from = origins.min() ?? colonyIslandID
        islandGame?.luxuryFrom = from
    }

    /// Speaks up once, at the end of the third year, for a ship no route has
    /// ever used. Spec: `platform-shells` / A ship that waits too long.
    mutating func runIdleShipReminder(events: inout [WorldEvent]) {
        guard let islandGame else { return }
        if !islandGame.hasHadRoute, !routes.isEmpty { self.islandGame?.hasHadRoute = true }
        guard tickCount == 3 * CalendarState.ticksPerYear, self.islandGame?.hasHadRoute == false, islandGame.colonyIslandID != nil,
              let ship = ships.values.filter({ $0.owner == .player }).map(\.id).min(by: { $0.raw < $1.raw })
        else { return }
        events.append(.shipStillIdle(ship: ship))
    }
}
