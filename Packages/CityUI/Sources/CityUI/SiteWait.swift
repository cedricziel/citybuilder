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
    /// The town center whose market sells the first missing good, where none of it is coming; nil hides the button.
    public let market: EntityID?

    var texts: [String] {
        lines.map(\.text) + [help].compactMap(\.self)
    }

    /// Nil unless `site` is the player's and waits for materials.
    init?(site: Building, world: World, issues: [EntityID: BuildingIssue], isLocked: (BuildingKind) -> Bool) {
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
        // The island's town center, where its market sells the good.
        func seller() -> EntityID? {
            guard world.marketQuotes.contains(where: { $0.good == first && $0.buyLimit > 0 }) else { return nil }
            let center = home.flatMap { world.townCenter(onIsland: $0, tileToIsland: map) }
            return center.flatMap { world.hasMarket(at: $0.id) ? $0.id : nil }
        }
        let producers = home.map { world.producers(of: first, onIsland: $0, tileToIsland: map) } ?? []
        if let oldest = producers.first {
            if producers.allSatisfy({ issues[$0.id]?.stopsWork == true }) {
                help = GameText.string("site.makerStopped", oldest.kind.displayName)
                market = seller()
            } else {
                help = GameText.string(world.olderSiteWaits(for: first, than: site) ? "site.olderFirst" : "site.madeHere")
                market = nil
            }
            return
        }
        market = seller()
        let maker = BuildingCatalog.all.first {
            (ProductionCatalog.recipe(for: $0.kind)?.outputs[first] ?? 0) > 0 && !isLocked($0.kind)
        }
        let key = market == nil ? "site.notMadeHere.noMarket" : "site.notMadeHere"
        help = maker.map { GameText.string(key, $0.kind.displayName) }
    }
}

private extension BuildingIssue {
    /// Nothing is made until the player changes something. Missing inputs may arrive by themselves,
    /// and counting them would make the card's text flicker.
    var stopsWork: Bool {
        self == .noRoad || self == .noRouteToStorage || self == .noTreesInReach
    }
}
