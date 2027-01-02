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
        guard let islandGame, islandGame.luxuryFrom == nil, islandGame.askedFrom != nil, let luxuryIslandID else { return nil }
        return LuxuryWish(chain: culture.luxuryChain, islandID: luxuryIslandID)
    }

    /// Whether a ship sails a route that lands the luxury or its crop at home.
    var shipsLuxuryHome: Bool {
        shipsHome(where: isLuxury)
    }

    /// Whether a ship of the player's sails a route that loads a matching good
    /// abroad and lands it at home.
    internal func shipsHome(where matches: (Good) -> Bool) -> Bool {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        return ships.values.contains { ship in
            guard ship.owner == .player, let route = ship.routeID.flatMap({ routes[$0] }), !route.state.isBroken else { return false }
            var loaded: Set<Good> = [], landed: Set<Good> = []
            for (id, actions) in route.manifest {
                let port = buildings[id]
                let isHome = port?.owner == .player && port.flatMap { islandFor(building: $0, tileToIsland: map) } == home
                for action in actions {
                    switch action {
                    case let .loadUpTo(good, _): if !isHome { loaded.insert(good) }
                    case let .unloadUpTo(good, _): if isHome { landed.insert(good) }
                    }
                }
            }
            return loaded.intersection(landed).contains(where: matches)
        }
    }
}

extension World {
    /// The island where the luxury's crop grows for a house of the island
    /// that asked, or of the home island before one asked.
    var luxuryIslandID: IslandID? {
        guard let islandGame, let start = islandGame.askedFrom ?? homeIslandID(in: tileToIslandMap()) else { return nil }
        return island(toGrow: culture.luxuryChain.garden, from: start)?.id
    }

    private func isLuxury(_ good: Good) -> Bool {
        good == culture.luxuryChain.raw || good == culture.luxuryChain.good
    }

    /// The inhabited houses of citizens or higher it takes until one asks. A
    /// smaller town on Hard spends its first money on a luxury nobody can use yet.
    static let housesUntilTheWish = 3

    /// Asks once per game, for a house of citizens in a town of enough of them.
    mutating func askForLuxury(_ house: Building, events: inout [WorldEvent]) {
        guard let islandGame, islandGame.askedFrom == nil, islandGame.luxuryFrom == nil, house.owner == .player,
              citizensHouses >= Self.housesUntilTheWish
        else { return }
        let garden = culture.luxuryChain.garden
        guard let here = islandFor(building: house, tileToIsland: tileToIslandMap()),
              islands.contains(where: { $0.id == here && !$0.grows(garden) }),
              island(toGrow: garden, from: here) != nil, !shipsLuxuryHome
        else { return }
        self.islandGame?.askedFrom = here
        events.append(.houseAskedForLuxury(house: house.id))
    }

    private var citizensHouses: Int {
        populations.count { $1.tier >= .citizens && $1.population > 0 && buildings[$0]?.owner == .player }
    }

    /// Credits the ship once per game, when a house at home gets its first
    /// luxury or becomes merchants after a ship landed the luxury or its crop.
    /// Spec: `platform-shells` / The first luxury after sailing.
    mutating func thankTheShip(_ house: Building, events: inout [WorldEvent]) {
        guard let islandGame, !islandGame.hasThanked, let from = islandGame.luxuryFrom, house.owner == .player else { return }
        let map = tileToIslandMap()
        guard islandFor(building: house, tileToIsland: map) == homeIslandID(in: map) else { return }
        self.islandGame?.hasThanked = true
        events.append(.shipThankedForLuxury(house: house.id, from: from))
    }

    /// Notes the island the first luxury or crop came home from: where the
    /// ship's route loads it, away from home. Other cargo may come from
    /// anywhere, beer that left home among it, so it counts for nothing.
    mutating func noteLuxuryLanding(_ good: Good, ship: Ship, map: [TileCoordinate: IslandID]) {
        guard isIslandGame, islandGame?.luxuryFrom == nil, isLuxury(good) else { return }
        let loadedAt = (ship.routeID.flatMap { routes[$0] }?.manifest ?? [:]).filter { _, actions in
            actions.contains { if case .loadUpTo(good, _) = $0 { true } else { false } }
        }
        let home = homeIslandID(in: map)
        let origins = loadedAt.keys.compactMap { buildings[$0] }.compactMap { islandFor(building: $0, tileToIsland: map) }
        islandGame?.luxuryFrom = origins.filter { $0 != home }.min()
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
