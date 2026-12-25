import Testing
@testable import CityCore

// What the shots and hands-on checks of "Ships & islands" rely on from
// `seedShipsShowcase`.

private func seeded() -> World {
    var world = islandGame(seed: 0)
    world.seedShipsShowcase()
    return world
}

private extension World {
    func islandName(_ id: IslandID) -> String {
        islands.first { $0.id == id }?.name ?? "?"
    }

    /// The player's ships in the order the list numbers them.
    var errandLines: [String] {
        shipErrands.sorted { $0.key.raw < $1.key.raw }.map { _, errand in
            switch errand {
            case .atAnchor: "at anchor"
            case let .inPort(island, _): "in \(islandName(island))"
            case let .sailing(from?, to, _): "\(islandName(from)) to \(islandName(to))"
            case let .sailing(nil, to, _): "to \(islandName(to))"
            case .turningBack: "turning back"
            }
        }
    }
}

@Test("The seeded list has a ship in every state, between islands with long German names")
func theSeededListHasAShipInEveryState() {
    let world = seeded()
    #expect(world.islandPlaces.prefix(3).map { world.islandName($0.islandID) } == ["Yarrowmoor", "Petrelroost", "Hawkroost"])
    #expect(world.errandLines == [
        "at anchor",
        "Petrelroost to Yarrowmoor",
        "in Hawkroost",
        "Petrelroost to Yarrowmoor",
        "Petrelroost to Hawkroost",
        "to Petrelroost",
        "to Hawkroost",
        "in Yarrowmoor",
        "in Petrelroost",
        "turning back",
        "Hawkroost to Petrelroost",
        "Yarrowmoor to Hawkroost"
    ])
    #expect(world.routes.values.count { $0.isHomeRoute } == 3)
    #expect(world.routes.values.count { $0.state == .paused } == 2)
}

@Test("The seeded list names each rival town after its island")
func theSeededListNamesTheRivalTowns() {
    let world = seeded()
    #expect(!world.rivals.isEmpty)
    #expect(world.rivals.map(\.name) == world.rivals.map { world.islandName($0.islandID) })
}

@Test("The seeded list keeps its wish open")
func theSeededListKeepsItsWishOpen() {
    var world = seeded()
    for _ in 0 ..< 5 {
        _ = world.tick()
    }
    #expect(world.luxuryWish?.islandID == world.colonyIslandID)
}

@Test("The seeded list leaves a game without islands to sail alone")
func theSeededListNeedsAnIslandGame() {
    var world = World.newGame()
    let buildings = world.buildings.count
    world.seedShipsShowcase()
    #expect(world.buildings.count == buildings)
    #expect(world.ships.isEmpty)
}

@Test("The seeded list adds no ships where no coast is free for a port")
func theSeededListNeedsAFreeCoast() {
    var world = islandGame(seed: 0)
    let ships = world.ships.count
    for tile in world.tileToIslandMap().keys where world.occupiedTiles[tile] == nil {
        world.occupiedTiles[tile] = EntityID(raw: .max)
    }
    world.seedShipsShowcase()
    #expect(world.ships.count == ships)
    #expect(world.routes.isEmpty)
}
