import Foundation
@testable import CityCore

/// `World.twoIslandsFixture` with a port on the colony and one at home. The
/// home port stands on the far shore, so the way there leads around the island.
struct TwoIslands {
    static let colonyPortSpot = TileCoordinate(x: 8, y: 7)
    static let homePortSpot = TileCoordinate(x: 24, y: 7)

    var world: World
    var colonyPort = EntityID(raw: 0)
    var homePort = EntityID(raw: 0)

    init(homePort hasHomePort: Bool = true) {
        world = World.twoIslandsFixture()
        colonyPort = add(.port, at: Self.colonyPortSpot)
        if hasHomePort { homePort = add(.port, at: Self.homePortSpot) }
    }

    /// Places an operational player building.
    @discardableResult
    mutating func add(_ kind: BuildingKind, at anchor: TileCoordinate) -> EntityID {
        world.pendingCommands.append(.place(kind, at: anchor))
        _ = world.tick()
        guard let id = world.occupiedTiles[anchor] else { preconditionFailure("\(kind) at \(anchor) was refused") }
        precondition(world.buildings[id]?.kind == kind, "\(anchor) was taken")
        world.buildings[id]?.state = .operational
        return id
    }

    /// The road beside the colony port, which a 3 by 3 store at (4, 4) touches.
    mutating func addPortRoad() {
        for y in 4 ... 8 {
            add(.road, at: TileCoordinate(x: 7, y: y))
        }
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
        for _ in 0 ..< ticks {
            _ = world.tick()
        }
    }
}

extension TwoIslands {
    /// An island game whose hops grow on the colony only.
    static func islandGame(homePort: Bool = true) -> TwoIslands {
        var sea = TwoIslands(homePort: homePort)
        let colony = sea.world.tileToIslandMap()[colonyPortSpot]
        sea.world.islandGame = IslandGame(colonyIslandID: colony)
        for index in sea.world.islands.indices {
            sea.world.islands[index].climate = sea.world.islands[index].id == colony ? .temperate : .tropical
        }
        return sea
    }

    mutating func saveAndLoad() throws {
        world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
    }
}

extension TwoIslands {
    /// A town center on a road at home that holds what merchants need but `missing`.
    mutating func addHomeStore(without missing: Set<Good> = [.beer]) -> EntityID {
        let store = SignatureFixture.inject(.townCenter, at: TileCoordinate(x: 17, y: 8), in: &world)
        for x in 16 ... 22 {
            add(.road, at: TileCoordinate(x: x, y: 7))
        }
        for good in HouseTier.merchants.needs(in: world.culture) where !missing.contains(good) {
            self.store(60, good, in: store)
        }
        return store
    }

    /// A full citizen house with a stocked larder.
    @discardableResult
    mutating func addCitizens(at anchor: TileCoordinate = TileCoordinate(x: 17, y: 5)) -> EntityID {
        let house = SignatureFixture.inject(.house, at: anchor, in: &world)
        var population = HousePopulation()
        population.tier = .citizens
        population.population = population.capacity
        for good in HouseTier.citizens.needs(in: world.culture) {
            population.addStock(good, amount: 60)
        }
        world.populations[house] = population
        return house
    }
}
