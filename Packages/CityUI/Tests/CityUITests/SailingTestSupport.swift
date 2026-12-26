import Testing
@testable import CityCore
@testable import CityUI

/// `PortTown` as an island game: hops grow on the colony only.
extension PortTown {
    static func islandGame(homePort: Bool = true, colonyPort: Bool = true) -> PortTown {
        let town = PortTown(homePort: homePort, colonyPort: colonyPort)
        let colony = town.session.world.tileToIslandMap()[TileCoordinate(x: 3, y: colonyPortSpot.y)]
        town.session.world.islandGame = IslandGame(colonyIslandID: colony)
        for index in town.session.world.islands.indices {
            let isColony = town.session.world.islands[index].id == colony
            town.session.world.islands[index].climate = isColony ? .temperate : .tropical
        }
        return town
    }

    var colonyIsland: IslandID {
        session.world.colonyIslandID ?? 0
    }

    var homeIsland: IslandID {
        session.world.homeIslandID(in: session.world.tileToIslandMap()) ?? 0
    }

    /// Puts an operational building straight into the world.
    @discardableResult
    func inject(_ kind: BuildingKind, at anchor: TileCoordinate) -> EntityID {
        let id = EntityID(raw: session.world.nextEntityRaw)
        session.world.nextEntityRaw &+= 1
        session.world.buildings[id] = Building(id: id, kind: kind, anchor: anchor, state: .operational, owner: .player)
        for tile in BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor) {
            session.world.occupiedTiles[tile] = id
        }
        session.world.stockpiles[id] = World.newStockpile(for: kind)
        return id
    }

    /// A town center on a road at home that holds what merchants need but `missing`.
    func addHomeStore(without missing: Set<Good> = [.beer]) {
        let center = inject(.townCenter, at: TileCoordinate(x: 17, y: 8))
        for x in 16 ... 22 {
            add(.road, at: TileCoordinate(x: x, y: 7))
        }
        for good in HouseTier.merchants.needs(in: session.world.culture) where !missing.contains(good) {
            store(60, good, in: center)
        }
    }

    /// A full citizen house with a stocked larder. Fed at its last meal, only the next tier's needs are open.
    @discardableResult
    func addCitizens(at anchor: TileCoordinate = TileCoordinate(x: 17, y: 5), isFed: Bool = false) -> EntityID {
        let house = inject(.house, at: anchor)
        var population = HousePopulation()
        population.tier = .citizens
        population.population = population.capacity
        for good in HouseTier.citizens.needs(in: session.world.culture) {
            population.addStock(good, amount: 60)
            if isFed { population.setSatisfied(good, true) }
        }
        session.world.populations[house] = population
        return house
    }

    func step(_ ticks: Int = 5) {
        for _ in 0 ..< ticks {
            session.step()
        }
    }

    func fire(_ times: Int) {
        for _ in 0 ..< times {
            session.timerFired()
        }
    }

    /// Runs until a house of a town with enough citizens has asked.
    func askForLuxury() {
        addHomeStore()
        for x in [17, 19, 21] {
            addCitizens(at: TileCoordinate(x: x, y: 5))
        }
        step()
    }
}
