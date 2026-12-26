import CityCore

/// What a house card says about its missing luxury.
public struct ShortageNote: Equatable, Sendable {
    /// Where the button under the reason leads.
    public enum Action: Equatable, Sendable {
        case show(IslandID, name: String)
        /// The town center whose market sells the luxury.
        case market(EntityID)

        var title: String {
            switch self {
            case let .show(_, name): GameText.string("sailing.question.show", name)
            case .market: GameText.string("market.goTo")
            }
        }
    }

    /// "Only beer is missing to move up.", for citizens.
    public let lead: String?
    public let reason: String
    /// Nil while there is nothing to do but wait, or no island to show.
    public let action: Action?

    /// Every text on the card, for its height.
    var texts: [String] {
        [lead, reason, action?.title].compactMap(\.self)
    }

    /// Nil when `house` lacks nothing but the luxury, or more than that.
    init?(for house: Building, servedBy hub: EntityID?, in world: World) {
        guard let supply = world.luxuryShortage(of: house.id, servedBy: hub),
              let population = world.populations[house.id]
        else { return nil }
        lead = population.tier == .citizens ? ShortageWords.lead(world.culture) : nil
        reason = ShortageWords.reason(supply, culture: world.culture) { PortHomeSection.islandName($0, in: world) }
        action = if supply.soldOutUntil == nil {
            .market(near: house, in: world)
        } else {
            .island(of: supply, in: world)
        }
    }
}

extension ShortageNote.Action {
    /// The island the crop comes from, when the supply names one.
    static func island(of supply: LuxurySupply, in world: World) -> Self? {
        supply.source.island.map { .show($0, name: PortHomeSection.islandName($0, in: world)) }
    }

    /// The market of the house's island, else of the player's first town center.
    static func market(near house: Building?, in world: World) -> Self? {
        let map = world.tileToIslandMap()
        let local = house.flatMap { world.islandFor(building: $0, tileToIsland: map) }
            .flatMap { world.marketCenter(onIsland: $0, tileToIsland: map) }
        if let local { return .market(local.id) }
        let others = world.buildings.keys.filter { world.hasMarket(at: $0) }
        return others.min { $0.raw < $1.raw }.map { .market($0) }
    }
}

extension GameSession {
    /// The button under the reason, on a house card and on the banner.
    func follow(_ action: ShortageNote.Action, animated: Bool) {
        switch action {
        case let .show(island, _):
            selectedTile = nil
            setSail(to: island, animated: animated)
        case let .market(townCenter):
            // The market opens on a card: without one, the town center takes the selection.
            if !isBuildingCardOpen, let center = world.buildings[townCenter] {
                selectedTile = center.anchor
                centerCamera(on: center, animated: animated)
            }
            openMarket(at: townCenter, first: world.culture.luxury)
        }
    }
}
