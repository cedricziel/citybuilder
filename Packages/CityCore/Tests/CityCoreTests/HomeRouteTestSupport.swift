@testable import CityCore

/// Two islands in open water: home under the map's centre, and the colony
/// west of it. The home port stands on the far shore, so the way there leads
/// around the island.
struct TwoIslands {
    static let colonyPortSpot = TileCoordinate(x: 8, y: 7)
    static let homePortSpot = TileCoordinate(x: 24, y: 7)

    var world: World
    var colonyPort = EntityID(raw: 0)
    var homePort = EntityID(raw: 0)

    init(homePort hasHomePort: Bool = true) {
        world = World.fixtureWithTerrain(width: 40, height: 16, fill: .water, seed: 11)
        for y in 0 ..< world.mapHeight {
            for x in 0 ..< world.mapWidth where (2 ... 8).contains(x) || ((16 ... 24).contains(x) && (4 ... 11).contains(y)) {
                world.terrainGrid[y * world.mapWidth + x] = .grass
            }
        }
        for x in 0 ..< world.mapWidth {
            for y in [0, 1, 14, 15] { world.terrainGrid[y * world.mapWidth + x] = .water }
        }
        world.economy.credit(100_000)
        world.islands = IslandDetector.detectIslands(
            width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid,
            mapHeightForClimate: world.mapHeight, seed: 11
        )
        world.seedUnlimitedTestInventory()
        colonyPort = add(.port, at: Self.colonyPortSpot)
        if hasHomePort { homePort = add(.port, at: Self.homePortSpot) }
    }

    /// Places an operational player building.
    @discardableResult
    mutating func add(_ kind: BuildingKind, at anchor: TileCoordinate) -> EntityID {
        world.pendingCommands.append(.place(kind, at: anchor))
        _ = world.tick()
        guard let id = world.occupiedTiles[anchor] else { preconditionFailure("\(kind) at \(anchor) was refused") }
        world.buildings[id]?.state = .operational
        return id
    }

    /// Roads along `y` from `xs`.
    mutating func addRoad(_ xs: ClosedRange<Int>, y: Int) {
        for x in xs { add(.road, at: TileCoordinate(x: x, y: y)) }
    }

    @discardableResult
    mutating func addShip(_ raw: UInt32 = 9000, x: Int32 = 12, y: Int32 = 2, cargo: [Good: Int] = [:]) -> EntityID {
        let id = EntityID(raw: raw)
        world.ships[id] = Ship(
            id: id, position: Fixed2D(x: Fixed(x), y: Fixed(y)), heading: .zero, routeID: nil,
            waypointIdx: 0, cargo: cargo, state: .idle, shipClass: .default
        )
        return id
    }

    mutating func store(_ amount: Int, _ good: Good, in building: EntityID) {
        _ = world.stockpiles[building]?.deposit(good, amount: amount)
    }

    func stock(_ good: Good, in building: EntityID) -> Int {
        world.stockpiles[building]?.quantity(of: good) ?? 0
    }

    /// Applies the command at a tick boundary, with no time for the ship to sail.
    mutating func bringHome(_ good: Good) {
        var events: [WorldEvent] = []
        world.apply(.bringHome(port: colonyPort, good: good), events: &events)
    }

    mutating func run(_ ticks: Int) {
        for _ in 0 ..< ticks { _ = world.tick() }
    }
}
