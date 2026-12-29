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
    /// How the last regular delivery went; nil while the delivery is off, and
    /// in saves from before it existed.
    var lastDelivery: DeliveryReport?
    /// The house of the first family that fell back for want of the luxury;
    /// nil until one does, and in saves from before it was noted.
    var firstFallen: EntityID?
    /// Nil in a game without islands to settle, and so in every save from
    /// before them.
    var islandsToSettle: [IslandToSettle]?
    /// Felled trees that will stand again, in the order they were felled.
    var regrowing: [Regrowth]?
    /// The settlers on their way; nil while none sail.
    var voyage: SettlerVoyage?
    /// Where settlers set out from without a home port: where the game's first
    /// ship started.
    var settlerDock: TileCoordinate?
}

/// An island an island game leaves to nobody until the player settles it.
/// Spec: `island-settlement` / Islands that belong to nobody.
public struct IslandToSettle: Codable, Hashable, Sendable {
    public let islandID: IslandID
    /// Where its town center will stand.
    public let townCenterSite: TileCoordinate
    /// The island stays in the list once it is the player's.
    public internal(set) var isSettled = false
    /// The water where the settlers land; nil when no ship can get there.
    var landingTile: TileCoordinate?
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

    /// The islands nobody had at the start, settled or not.
    var islandsToSettle: [IslandToSettle] {
        islandGame?.islandsToSettle ?? []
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
    /// The colony of an island game: the smallest island other than home
    /// that can hold a town center, ties going to the lower ID.
    func colonyCandidate() -> Island? {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        return islands.filter { $0.id != home }
            .sorted { ($0.tileCount, $0.id) < ($1.tileCount, $1.id) }
            .first { fitsTownCenter(on: $0, tileToIsland: map) }
    }

    /// Makes a freshly generated archipelago an island game: the colony gets
    /// the climate the culture's garden needs and the home island the other
    /// one, the technologies of the first load are known, a ship waits off
    /// the home coast and the colony holds the materials for its port. Spec:
    /// `world-terrain` / What an island game starts with.
    mutating func startIslandGame(colony: Island?) {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        islandGame = IslandGame(colonyIslandID: colony?.id)
        let chain = culture.luxuryChain
        for kind in [.port, chain.garden, chain.producer] {
            if let tech = Tech.unlocking(kind) { research.markResearched(tech) }
        }
        if let needed = chain.garden.climate {
            for index in islands.indices {
                switch islands[index].id {
                case colony?.id: islands[index].climate = needed
                case home: islands[index].climate = needed.other
                default: break
                }
            }
        }
        guard let colony, let store = townCenter(onIsland: colony.id, tileToIsland: map) else { return }
        for (good, amount) in IslandStartCatalog.colonyStock {
            stockpiles[store.id]?.deposit(good, amount: amount)
        }
        if let home, let center = townCenter(onIsland: home, tileToIsland: map) {
            anchorStartingShip(near: center, reaching: colony, tileToIsland: map)
        }
    }

    /// The IDs of the two islands only a world with islands to settle has.
    func addedIslandIDs() -> Set<IslandID> {
        let map = tileToIslandMap()
        return Set(ArchipelagoGenerator.settlingCentres.compactMap { map[$0] })
    }

    /// Takes the town center of every island that is neither home, the colony
    /// nor a rival's away again and keeps its site. Seeded first like the
    /// others, so the terrain does not depend on the difficulty.
    mutating func leaveIslandsToSettle() {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        let taken = Set([home, colonyIslandID].compactMap(\.self) + rivals.map(\.islandID))
        var open: [IslandToSettle] = []
        for island in islands where !taken.contains(island.id) {
            guard let center = townCenter(onIsland: island.id, tileToIsland: map) else { continue }
            remove(center)
            open.append(IslandToSettle(islandID: island.id, townCenterSite: center.anchor))
        }
        islandGame?.islandsToSettle = open
        planVoyages()
    }

    /// The water a ship can sail to from the water beside `starts`, as tile
    /// indices: the sea is most of the map.
    func water(besides starts: [TileCoordinate]) -> (tiles: [Int], isReached: [Bool]) {
        var reached = [Bool](repeating: false, count: terrainGrid.count)
        var queue: [Int] = []
        func visit(_ index: Int) {
            if !reached[index], terrainGrid[index] == .water {
                reached[index] = true
                queue.append(index)
            }
        }
        func visit(besides index: Int) {
            let x = index % mapWidth
            if x > 0 { visit(index - 1) }
            if x < mapWidth - 1 { visit(index + 1) }
            if index >= mapWidth { visit(index - mapWidth) }
            if index < terrainGrid.count - mapWidth { visit(index + mapWidth) }
        }
        for tile in starts {
            visit(besides: tile.y * mapWidth + tile.x)
        }
        var head = 0
        while head < queue.count {
            visit(besides: queue[head])
            head += 1
        }
        return (queue, reached)
    }

    /// Puts the player's first ship on the water tile nearest `center`, ties
    /// by row then column, among those a ship can sail from to the coast of
    /// `colony`.
    private mutating func anchorStartingShip(
        near center: Building, reaching colony: Island, tileToIsland: [TileCoordinate: IslandID]
    ) {
        let sea = water(besides: islandTiles(of: colony, tileToIsland: tileToIsland)).tiles
        let footprint = BuildingCatalog.spec(for: .townCenter).footprint
        let middleX = center.anchor.x + footprint.width / 2, middleY = center.anchor.y + footprint.height / 2
        func distance(_ index: Int) -> Int {
            let dx = index % mapWidth - middleX, dy = index / mapWidth - middleY
            return dx * dx + dy * dy
        }
        // Index order is row, then column.
        if let index = sea.min(by: { (distance($0), $0) < (distance($1), $1) }) {
            addShip(at: TileCoordinate(x: index % mapWidth, y: index / mapWidth), owner: .player)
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
