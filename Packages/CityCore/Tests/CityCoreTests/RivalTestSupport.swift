@testable import CityCore

// Shared helpers for the `add-rival-towns` tests.

extension World {
    func testTownCenter(onIsland islandID: IslandID) -> Building? {
        townCenter(onIsland: islandID, tileToIsland: tileToIslandMap())
    }

    /// First tile on `islandID`, row-major, matching `predicate`.
    func testFirstTile(onIsland islandID: IslandID, where predicate: (TileCoordinate) -> Bool) -> TileCoordinate? {
        let map = tileToIslandMap()
        guard let island = islands.first(where: { $0.id == islandID }) else { return nil }
        for y in island.bounds.minY ... island.bounds.maxY {
            for x in island.bounds.minX ... island.bounds.maxX {
                let tile = TileCoordinate(x: x, y: y)
                if map[tile] == islandID, predicate(tile) { return tile }
            }
        }
        return nil
    }

    /// First anchor on `islandID` where `owner` may place `kind`.
    func testFirstPlaceable(_ kind: BuildingKind, onIsland islandID: IslandID, for owner: Owner) -> TileCoordinate? {
        testFirstTile(onIsland: islandID) { canPlace(kind, at: $0, for: owner) == .allowed }
    }

    func testFirstForest(onIsland islandID: IslandID) -> TileCoordinate? {
        testFirstTile(onIsland: islandID) { terrain(at: $0) == .forest }
    }

    /// Adds an operational building off the map, outside any island.
    @discardableResult
    mutating func testAddBuilding(_ kind: BuildingKind, owner: Owner) -> EntityID {
        let id = EntityID(raw: nextEntityRaw)
        nextEntityRaw &+= 1
        buildings[id] = Building(
            id: id, kind: kind, anchor: TileCoordinate(x: -10, y: -10 - 3 * Int(id.raw)),
            state: .operational, owner: owner
        )
        return id
    }

    /// Adds an operational house off the map holding `residents`, so
    /// population totals can be set up without a working town.
    @discardableResult
    mutating func testAddHouse(owner: Owner, residents: UInt32, tier: HouseTier = .peasants) -> EntityID {
        let id = testAddBuilding(.house, owner: owner)
        var pop = HousePopulation()
        pop.tier = tier
        pop.population = residents
        populations[id] = pop
        return id
    }

    /// Adds `residents` to `owner`, four (peasants) per house.
    mutating func testAddResidents(_ residents: UInt32, owner: Owner, tier: HouseTier = .peasants) {
        var left = residents
        while left > 0 {
            let here = min(left, tier.capacity)
            testAddHouse(owner: owner, residents: here, tier: tier)
            left -= here
        }
    }

    /// Seats rival 1 without an island, for fixture worlds.
    /// Seats rival `id` in `age` (default: the world's), replacing any
    /// rival with that ID.
    mutating func testSeatRival(_ id: RivalID = 1, age: Age? = nil, on island: IslandID? = nil) {
        rivals.removeAll { $0.id == id }
        rivals.append(RivalTown(
            id: id, name: "Ravenshore", islandID: island ?? 98 + IslandID(id), culture: .mediterranean, colour: .crimson,
            age: age ?? self.age, treasury: 0, townCenterID: EntityID(raw: 9998 + UInt32(id)), ai: RivalAIState()
        ))
    }

    @discardableResult
    mutating func testRun(ticks: Int) -> [WorldEvent] {
        (0 ..< ticks).flatMap { _ in tick().events }
    }

    mutating func setRival(_ id: RivalID, _ change: (inout RivalTown) -> Void) {
        guard let index = rivalIndex(id) else { return }
        change(&rivals[index])
    }

    /// Replaces the rival town center's stock.
    mutating func setRivalStock(_ id: RivalID, _ stock: [Good: Int]) {
        guard let rival = rival(id) else { return }
        testSetStock(stock, in: rival.townCenterID)
    }

    /// Replaces a building's stock, keeping its kind's capacity.
    mutating func testSetStock(_ stock: [Good: Int], in id: EntityID) {
        var pile = buildings[id].flatMap { World.newStockpile(for: $0.kind) } ?? Stockpile(capacity: 0)
        for good in Good.allCases {
            if let amount = stock[good] { pile.deposit(good, amount: amount) }
        }
        stockpiles[id] = pile
    }

    /// Takes one turn for the rival and returns what it enqueued.
    mutating func takeTurn(_ id: RivalID) -> [Command] {
        let before = pendingCommands.count
        var events: [WorldEvent] = []
        runRivalTurn(id, events: &events)
        return Array(pendingCommands[before...])
    }
}

func placedKind(_ command: Command?) -> BuildingKind? {
    if case let .rivalPlace(_, kind, _) = command { kind } else { nil }
}

func placedAnchor(_ command: Command?) -> TileCoordinate? {
    if case let .rivalPlace(_, _, anchor) = command { anchor } else { nil }
}
