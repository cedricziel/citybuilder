import CityCore

/// What a waiting building site's card adds: each missing good, what helps with the first, and the
/// market to buy it at. Spec: `platform-shells` / A building site says what it waits for, A waiting
/// site's card says what helps.
public struct SiteWait: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public let good: Good
        public let text: String
    }

    public let lines: [Line]
    /// Nil when no building the player may place makes the good.
    public let help: String?
    /// The town center whose market sells the first missing good; nil hides the button.
    public let market: EntityID?

    var texts: [String] {
        lines.map(\.text) + [help].compactMap(\.self)
    }

    /// Nil unless `site` is the player's and waits for materials.
    init?(site: Building, world: World, isLocked: (BuildingKind) -> Bool) {
        guard site.owner == .player, site.isWaitingForMaterials else { return nil }
        let cost = BuildingCatalog.spec(for: site.kind).materialCost
        let missing = Good.allCases.filter { (site.materialsDelivered[$0] ?? 0) < (cost[$0] ?? 0) }
        guard let first = missing.first else { return nil }
        lines = missing.map { good in
            Line(good: good, text: GameText.string(
                "site.waits", InspectorViewModel.goodName(good), site.materialsDelivered[good] ?? 0, cost[good] ?? 0
            ))
        }

        let map = world.tileToIslandMap()
        let home = world.islandID(for: site.kind, at: site.anchor, tileToIsland: map)
        if let home, world.producesGood(onIsland: home, good: first, tileToIsland: map) {
            help = GameText.string(world.olderSiteWaits(for: first, than: site) ? "site.olderFirst" : "site.madeHere")
            market = nil
            return
        }
        let sells = world.marketQuotes.contains { $0.good == first && $0.buyLimit > 0 }
        let center = home.flatMap { world.townCenter(onIsland: $0, tileToIsland: map) }
        market = sells ? center.flatMap { world.hasMarket(at: $0.id) ? $0.id : nil } : nil
        let maker = BuildingCatalog.all.first {
            (ProductionCatalog.recipe(for: $0.kind)?.outputs[first] ?? 0) > 0 && !isLocked($0.kind)
        }
        let key = market == nil ? "site.notMadeHere.noMarket" : "site.notMadeHere"
        help = maker.map { GameText.string(key, $0.kind.displayName) }
    }
}
