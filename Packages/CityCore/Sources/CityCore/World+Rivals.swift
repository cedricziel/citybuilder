import Foundation

/// Ownership queries and rival setup. Spec: `rival-towns`.
public extension World {
    func rival(_ id: RivalID) -> RivalTown? {
        rivals.first { $0.id == id }
    }

    /// The rival seated on the island, otherwise the player (design D3); nil
    /// for an island still to settle, which is nobody's.
    func owner(ofIsland islandID: IslandID) -> Owner? {
        if let rival = rivals.first(where: { $0.islandID == islandID }) { return rival.owner }
        return islandsToSettle.contains { $0.islandID == islandID && !$0.isSettled } ? nil : .player
    }

    /// A building's owner. Unknown IDs count as the player's, so houses
    /// set up without a building stay in the player's totals.
    func owner(of id: EntityID) -> Owner {
        buildings[id]?.owner ?? .player
    }

    /// The owner's culture: the world's for the player, the rival's own
    /// otherwise.
    func culture(of owner: Owner) -> Culture {
        owner.rivalID.flatMap { rival($0)?.culture } ?? culture
    }

    /// The owner's age: the world's for the player, the rival's own otherwise.
    func age(of owner: Owner) -> Age {
        owner.rivalID.flatMap { rival($0)?.age } ?? age
    }

    /// Goods buffers belonging to `owner`, in entity ID order.
    func goodsBuffers(of owner: Owner) -> [Building] {
        buildings.values
            .filter { Self.logisticsBufferKinds.contains($0.kind) && $0.owner == owner }
            .sorted { $0.id.raw < $1.id.raw }
    }

    /// Residents in `owner`'s houses.
    func population(of owner: Owner) -> Int {
        populations(of: owner).reduce(0) { $0 + Int($1.population) }
    }
}

/// One town's row in the standings (design D9).
public struct TownStanding: Hashable, Sendable {
    public let owner: Owner
    public let name: String
    public let colourHex: String
    public let population: Int
    public let age: Age
    /// The player's balance or the rival's treasury.
    public let wealth: Int64
}

public extension World {
    /// Every town by population, ties with the player first, then by
    /// rival ID. Spec: `rival-towns` / Standings.
    func standings() -> [TownStanding] {
        let you = TownStanding(
            owner: .player, name: "You", colourHex: RivalColour.playerHex,
            population: population(of: .player), age: age, wealth: economy.balance
        )
        let others = rivals.map { rival in
            TownStanding(
                owner: rival.owner, name: rival.name, colourHex: rival.colour.hex,
                population: population(of: rival.owner), age: rival.age, wealth: rival.treasury
            )
        }
        // `rivals` is sorted by ID, so a stable sort keeps the tie order.
        return ([you] + others).enumerated()
            .sorted { ($0.element.population, $1.offset) > ($1.element.population, $0.offset) }
            .map(\.element)
    }
}

extension World {
    /// The building a player command targets, when it is the player's
    /// and of `kind`; player commands never reach a rival's buildings.
    func playerBuilding(_ id: EntityID, kind: BuildingKind) -> Building? {
        buildings[id].flatMap { $0.kind == kind && $0.owner == .player ? $0 : nil }
    }

    /// Populations of `owner`'s houses.
    func populations(of owner: Owner) -> [HousePopulation] {
        populations.filter { self.owner(of: $0.key) == owner }.map(\.value)
    }

    /// False on a rival's island; the player may not clear its forests.
    func isPlayerLand(_ coord: TileCoordinate) -> Bool {
        islandID(at: coord).map { owner(ofIsland: $0) == .player } ?? true
    }

    /// The lowest-ID town center standing on the island.
    public func townCenter(onIsland islandID: IslandID, tileToIsland: [TileCoordinate: IslandID]) -> Building? {
        buildings.values
            .filter { $0.kind == .townCenter && buildingIsOnIsland($0, islandID: islandID, tileToIsland: tileToIsland) }
            .min { $0.id.raw < $1.id.raw }
    }

    func rivalIndex(_ id: RivalID) -> Int? {
        rivals.firstIndex { $0.id == id }
    }

    /// Takes `amount` from `owner`'s purse when it covers it.
    mutating func charge(_ amount: Int64, to owner: Owner) -> Bool {
        switch owner {
        case .player:
            guard economy.balance >= amount else { return false }
            economy.deduct(amount)
        case let .rival(id):
            guard let index = rivalIndex(id), rivals[index].treasury >= amount else { return false }
            rivals[index].treasury -= amount
        }
        return true
    }

    /// Adds `amount` (negative for a payment) to `owner`'s purse.
    mutating func credit(_ amount: Int64, to owner: Owner) {
        switch owner {
        case .player: economy.credit(amount)
        case let .rival(id): if let index = rivalIndex(id) { rivals[index].treasury += amount }
        }
    }

    /// Rejects a footprint with a land tile on an island `owner` doesn't
    /// own, naming the island's owner, or the island when it is nobody's.
    /// Water tiles are not checked.
    func foreignIslandRejection(
        tiles: [TileCoordinate],
        for owner: Owner,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> PlacementRejection? {
        for tile in tiles {
            guard let islandID = tileToIsland[tile] else { continue }
            guard let islandOwner = self.owner(ofIsland: islandID) else { return .nobodyLives(on: islandID) }
            if islandOwner != owner { return .foreignIsland(islandOwner) }
        }
        return nil
    }

    /// Seats `count` rivals, by default `difficulty.rivalCount`, on the
    /// islands other than the home island, largest first, and hands each
    /// the town center already seeded there (design D2).
    mutating func seedRivals(count: Int? = nil) {
        let map = tileToIslandMap()
        guard let home = homeIslandID(in: map) else { return }
        let rivalCultures = Culture.allCases.filter { $0 != culture }
        let seats = otherIslandsBySize(home: home).prefix(count ?? difficulty.rivalCount)
        for (offset, island) in seats.enumerated() {
            let id = RivalID(offset + 1)
            guard let townCenter = townCenter(onIsland: island.id, tileToIsland: map), offset < rivalCultures.count else { continue }
            buildings[townCenter.id]?.owner = .rival(id)
            rivals.append(RivalTown(
                id: id, name: island.name, islandID: island.id, culture: rivalCultures[offset],
                colour: .forRival(id), age: age, treasury: difficulty.rivalTreasury,
                townCenterID: townCenter.id, ai: RivalAIState()
            ))
        }
    }
}
