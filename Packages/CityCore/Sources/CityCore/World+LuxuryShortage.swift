import Foundation

/// Why a town has none of its culture's luxury, and where more comes from.
/// Spec: `population-and-needs` / A house can say why it has no luxury.
public struct LuxurySupply: Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        /// The crop grows on this island of the player's.
        case grows(on: IslandID)
        /// Crop lies there, and a ship has no route to fetch it.
        case waits(units: Int, on: IslandID)
        /// A route brings it, but none has landed yet, or the crop waits at home for the workshop.
        case onTheWay
        /// A route brings it, and the town uses up more.
        case tooLittle(from: IslandID)
        /// The crop grows on no island of the player's.
        case nowhere

        /// The island the supply names to fetch the crop from.
        public var island: IslandID? {
            switch self {
            case let .grows(on: island), let .waits(_, on: island), let .tooLittle(from: island): island
            case .onTheWay, .nowhere: nil
            }
        }
    }

    /// The season the market sells more in; nil while it has some left.
    public let soldOutUntil: Season?
    public let source: Source
}

public extension World {
    /// Why `house` lacks the culture's luxury and nothing else; nil when it
    /// lacks nothing, or more. Works out the house's hub from every road and
    /// hub: a caller with a snapshot passes it from `marketServing` instead.
    func luxuryShortage(of house: EntityID) -> LuxurySupply? {
        luxuryShortage(of: house, servedBy: hubService().hubOf[house]?.hub)
    }

    /// `luxuryShortage(of:)` for a house that `hub` serves.
    func luxuryShortage(of house: EntityID, servedBy hub: @autoclosure () -> EntityID?) -> LuxurySupply? {
        guard isIslandGame, let building = buildings[house], building.kind == .house, building.owner == .player,
              building.state == .operational, let pop = populations[house], pop.tier >= .citizens,
              let hub = hub(), !hubHolds(culture.luxury, hub), lacksOnlyLuxury(pop, building: building, hub: hub)
        else { return nil }
        return luxurySupply
    }

    /// Where the town's luxury comes from as the world stands; nil when it is
    /// not an island game.
    var luxurySupply: LuxurySupply? {
        guard isIslandGame else { return nil }
        let isSoldOut = marketLeft(culture.luxury, .bought) == 0
        return LuxurySupply(soldOutUntil: isSoldOut ? date.season.next : nil, source: luxurySource)
    }

    /// Whether any of the player's stores holds the culture's luxury.
    var storesHoldLuxury: Bool {
        storesHold(culture.luxury)
    }

    /// Units of the luxury the player's merchants drink in a season when none
    /// runs short. Spec: `population-and-needs` / The town knows what its merchants drink.
    var merchantsLuxuryPerSeason: Int {
        let perInterval = populations(of: .player).reduce(0) { $0 + $1.consumption(of: culture.luxury, in: culture) }
        return perInterval * Int(CalendarState.ticksPerSeason / HousePopulation.consumptionIntervalTicks)
    }
}

extension World {
    func storesHold(_ good: Good) -> Bool {
        goodsBuffers(of: .player).contains { hubHolds(good, $0.id) }
    }

    /// Reports once per game that a family fell back for want of the luxury,
    /// unless a ship brings it. Spec: `population-and-needs` / The first
    /// family that loses the luxury is reported.
    mutating func noteLostLuxury(_ house: Building, events: inout [WorldEvent]) {
        guard let islandGame, islandGame.firstFallen == nil, islandGame.luxuryFrom == nil, house.owner == .player, !shipsLuxuryHome
        else { return }
        self.islandGame?.firstFallen = house.id
        markShortageTold(culture.luxury)
        events.append(.familyLostLuxury(house: house.id))
    }

    /// Merchants lack what their last meal was short of, and citizens what
    /// keeps a full house from moving up. In a fever that is the fever.
    private func lacksOnlyLuxury(_ pop: HousePopulation, building: Building, hub: EntityID) -> Bool {
        if pop.tier == .merchants {
            return bindingNeeds(of: .merchants, for: building.owner, advancing: false).filter(pop.isShort) == [culture.luxury]
        }
        let modifiers = houseModifiers(of: building.id)
        return missingToAdvance(pop, building: building, modifiers: modifiers, hub: hub) == [culture.luxury]
            && !feverHouses().contains { $0.id == building.id }
    }

    private var luxurySource: LuxurySupply.Source {
        let map = tileToIslandMap()
        func crop(on island: IslandID?) -> Int {
            goodsBuffers(of: .player)
                .filter { islandFor(building: $0, tileToIsland: map) == island }
                .reduce(0) { $0 + (stockpiles[$1.id]?.quantity(of: culture.luxuryChain.raw) ?? 0) }
        }
        if shipsLuxuryHome {
            guard let from = islandGame?.luxuryFrom, crop(on: homeIslandID(in: map)) == 0 else { return .onTheWay }
            return .tooLittle(from: from)
        }
        guard let island = luxuryIslandID else { return .nowhere }
        let units = crop(on: island)
        let hasFreeShip = fleet.values.contains { $0.routeID == nil }
        return units > 0 && hasFreeShip ? .waits(units: units, on: island) : .grows(on: island)
    }
}
