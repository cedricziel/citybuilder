import Foundation

/// What a world carries when it is an island game, where climate decides
/// where gardens grow. Spec: `world-terrain` / Island games, Home and colony
/// islands.
public struct IslandGame: Codable, Hashable, Sendable {
    /// The smallest other island that held a town center when the world was
    /// made. Kept, because a town center can be demolished later.
    public let colonyIslandID: IslandID?
    /// The island of the house that asked for the luxury; nil until one asks.
    var askedFrom: IslandID?
    /// The island the first luxury or crop came home from by ship.
    var luxuryFrom: IslandID?
    var hasThanked = false
    var hasHadRoute = false
}

extension Island {
    func grows(_ garden: BuildingKind) -> Bool {
        (garden.climate ?? climate) == climate
    }
}

extension Climate {
    var other: Climate {
        self == .temperate ? .tropical : .temperate
    }
}

public extension World {
    var isIslandGame: Bool {
        islandGame != nil
    }

    var colonyIslandID: IslandID? {
        islandGame?.colonyIslandID
    }

    /// The island to send a player to from `start`, where `garden` does not
    /// grow: the colony, which the ship, the wood and the sailing steps point
    /// at too. Otherwise the player's nearest island that grows it, measured
    /// between town centers; nil when the player has none.
    func island(toGrow garden: BuildingKind, from start: IslandID) -> Island? {
        func grows(_ island: Island) -> Bool {
            owner(ofIsland: island.id) == .player && island.grows(garden)
        }
        if let colony = islands.first(where: { $0.id == colonyIslandID }), grows(colony) { return colony }
        let map = tileToIslandMap()
        func position(_ island: Island) -> TileCoordinate {
            townCenter(onIsland: island.id, tileToIsland: map)?.anchor ?? Self.startTarget(of: island)
        }
        guard let from = islands.first(where: { $0.id == start }).map(position) else { return nil }
        func distance(_ island: Island) -> Int {
            let to = position(island)
            return (to.x - from.x) * (to.x - from.x) + (to.y - from.y) * (to.y - from.y)
        }
        return islands
            .filter(grows)
            .min { (distance($0), $0.id) < (distance($1), $1.id) }
    }
}

extension World {
    /// Makes a freshly generated archipelago an island game: the colony gets
    /// the climate the culture's garden needs, the home island the other one.
    mutating func startIslandGame() {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        let colony = islands
            .filter { $0.id != home && townCenter(onIsland: $0.id, tileToIsland: map) != nil }
            .min { ($0.tileCount, $0.id) < ($1.tileCount, $1.id) }?.id
        islandGame = IslandGame(colonyIslandID: colony)
        guard let needed = culture.luxuryChain.garden.climate else { return }
        for index in islands.indices {
            switch islands[index].id {
            case colony: islands[index].climate = needed
            case home: islands[index].climate = needed.other
            default: break
            }
        }
    }

    /// Spec: `world-terrain` / Garden climates. The last site rule.
    func climateRejection(
        _ kind: BuildingKind, tiles: [TileCoordinate], tileToIsland: [TileCoordinate: IslandID]
    ) -> PlacementRejection? {
        guard isIslandGame, let needed = kind.climate,
              let id = tiles.lazy.compactMap({ tileToIsland[$0] }).first,
              let island = islands.first(where: { $0.id == id }), island.climate != needed
        else { return nil }
        return .wrongClimate(kind, on: id)
    }
}
