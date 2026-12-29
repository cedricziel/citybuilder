@testable import CityCore

/// Where the scripted player gets the luxury in an island game, whose crop
/// does not grow at home (`add-reason-to-sail` tasks 8.1).
enum LuxuryPlan: String, CaseIterable {
    /// Never sails and buys the market's import by hand.
    case buys
    /// Buys the import too, and brings the crop home from the colony.
    case sails
}

/// How the scripted player buys the luxury at the market (`town-market` /
/// Regular delivery of the luxury).
enum ImportHabit: String {
    case byHand
    /// Switches the regular delivery on and buys nothing by hand.
    case delivery
    /// Buys by hand until the first route sails, and nothing from then on.
    case untilRoute
}

extension PlayerBot {
    /// Units of bread and of tools below which the town builds more of the chain.
    static let chainStore = 20

    /// An island game goes on to the Industrial age.
    var research: [Tech] {
        Self.midGameResearch + (luxury == nil ? [] : [.steamPower])
    }

    /// In an island game, the next building of a chain whose good runs low:
    /// the user of the first good that waits in the stores, or the chain's
    /// raw end; a producer when the luxury's crop waits. Without it a full
    /// town never builds again and lives with the workshops it has.
    func shortChainKinds(in world: World, town: Town, stock: [Good: Int]) -> [BuildingKind] {
        guard luxury != nil else { return [] }
        func waits(_ good: Good) -> Bool {
            stock[good, default: 0] > 4
        }
        var kinds: [BuildingKind] = []
        let chain = world.culture.luxuryChain
        if stock[chain.good, default: 0] < Self.chainStore, waits(chain.raw) { kinds.append(chain.producer) }
        if stock[.bread, default: 0] < Self.chainStore, town.counts[.bakery, default: 0] > 0 {
            let mill: BuildingKind = world.research.isAvailable(.windmill) ? .windmill : .quernHouse
            kinds.append(waits(.flour) ? .bakery : waits(.grain) ? mill : .grainFarm)
        }
        if stock[.tools, default: 0] < Self.chainStore, town.counts[.toolsmith, default: 0] > 0 {
            let fuel: BuildingKind = waits(.wood) ? .charcoalBurner : .lumberjackHut
            kinds.append(waits(.iron) ? .toolsmith : !waits(.ore) ? .mine : waits(.charcoal) ? .smelter : fuel)
        }
        return kinds
    }

    typealias Slot = (roads: [TileCoordinate], anchor: TileCoordinate)

    /// A site beyond the town plan for a workshop or a field, which need no
    /// hub near them, or for a hut where forest stands.
    func outerSlot(_ kind: BuildingKind, in world: World) -> Slot? {
        Self.slot(for: kind, within: 40, of: center.anchor, in: world) { site in
            kind != .lumberjackHut || world.forestTiles(inCatchmentOf: kind, at: site) >= RivalAI.hutMinForest
        }
    }

    /// The site nearest `middle` with a short road to it.
    static func slot(
        for kind: BuildingKind, within radius: Int, of middle: TileCoordinate, in world: World,
        where fits: (TileCoordinate) -> Bool = { _ in true }
    ) -> Slot? {
        let map = world.tileToIslandMap()
        let footprint = BuildingCatalog.spec(for: kind).footprint
        let sites = tiles(from: middle.x - radius, middle.y - radius, to: middle.x + radius, middle.y + radius)
            .filter { world.siteRejection(kind, at: $0, for: .player, tileToIsland: map) == nil }
            .sorted { (distance($0, middle), $0.y, $0.x) < (distance($1, middle), $1.y, $1.x) }
        for site in sites where fits(site) {
            if let roads = link(site, footprint, in: world, limit: 8) { return (roads, site) }
        }
        return nil
    }

    static func link(_ site: TileCoordinate, _ footprint: Footprint, in world: World, limit: Int) -> [TileCoordinate]? {
        if world.anyAdjacentRoad(anchor: site, footprint: footprint) != nil { return [] }
        return PlayerBot.roadLink(to: site, footprint: footprint, in: world, tileToIsland: world.tileToIslandMap(), limit: limit)
    }

    static func tiles(from minX: Int, _ minY: Int, to maxX: Int, _ maxY: Int) -> [TileCoordinate] {
        (minY ... maxY).flatMap { y in (minX ... maxX).map { TileCoordinate(x: $0, y: y) } }
    }

    static func distance(_ lhs: TileCoordinate, _ rhs: TileCoordinate) -> Int {
        (lhs.x - rhs.x) * (lhs.x - rhs.x) + (lhs.y - rhs.y) * (lhs.y - rhs.y)
    }
}

/// The island game next to the PlayerBot's mid-game kit: the import, the
/// colony with its port and two gardens, the home port and the route home.
struct IslandKit {
    let home: Building
    let colony: Building
    let plan: LuxuryPlan
    let importing: ImportHabit
    /// The town sails for the crop from this many houses on.
    let sailsFromHouses: Int
    /// Taps on the market's "Buy 5" button, which buys what is left below 5.
    private(set) var importTaps: [Age: Int] = [:]
    private var savingTurns = 0
    private var mineSite: TileCoordinate?
    private var mineTurns = 0

    /// Turns the town waits at most, in all, while the kit saves for a building.
    static let maxSavingTurns = 60
    static let gardens = 2
    /// The import stops at this much luxury in the town center.
    static let luxuryInStore = 6

    init?(
        _ world: World, plan: LuxuryPlan, importing: ImportHabit = .byHand, sailsFromHouses: Int = PlayerBot.midGameHouses
    ) {
        let map = world.tileToIslandMap()
        guard let homeID = world.homeIslandID(in: map), let colonyID = world.colonyIslandID,
              let home = world.townCenter(onIsland: homeID, tileToIsland: map),
              let colony = world.townCenter(onIsland: colonyID, tileToIsland: map)
        else { return nil }
        self.home = home
        self.colony = colony
        self.plan = plan
        self.importing = importing
        self.sailsFromHouses = sailsFromHouses
    }

    /// Plays the kit's part of a turn; false when the town must wait for it.
    mutating func takeTurn(_ world: inout World) -> Bool {
        buyImport(in: &world)
        let isSaving = plan == .sails && !sail(in: &world)
        if openMine(in: &world) { return false }
        guard isSaving, savingTurns < Self.maxSavingTurns else { return true }
        savingTurns += 1
        return false
    }

    // MARK: - Import

    /// Buys once a house has asked, or the rest of what merchants need is there, or merchants are.
    private mutating func buyImport(in world: inout World) {
        let luxury = world.culture.luxury
        guard let store = world.stockpiles[home.id], store.quantity(of: luxury) < Self.luxuryInStore,
              world.luxuryWish != nil || world.residents(atLeast: .merchants) > 0
              || [Good.bread, .tools, .cloth].allSatisfy({ store.quantity(of: $0) > 0 })
        else { return }
        if importing == .delivery {
            if world.regularDelivery?.isOn == false { world.enqueue(.setRegularDelivery(true)) }
            return
        }
        if importing == .untilRoute, !world.routes.isEmpty { return }
        let quote = world.marketQuote(luxury)
        let amount = min(quote.buyLeft, 8, Int(max(0, world.economy.balance - 100) / quote.buyPrice))
        guard amount > 0 else { return }
        world.enqueue(.marketBuy(home.id, luxury, amount))
        importTaps[world.age, default: 0] += (amount + 4) / 5
    }

    // MARK: - Mine

    /// Lays a road to the mine site nearest the town and keeps its tiles with
    /// roads, or the town builds over it before Mining is known.
    mutating func keepMineSite(for bot: PlayerBot, in world: inout World) {
        var future = world
        future.research.markResearched(.mining)
        guard let slot = bot.roadsideMineSlot(.mine, in: future) else { return }
        mineSite = slot.anchor
        for tile in slot.roads + mineTiles(at: slot.anchor) {
            world.enqueue(.place(.road, at: tile))
        }
    }

    private func mineTiles(at anchor: TileCoordinate) -> [TileCoordinate] {
        BuildingCatalog.spec(for: .mine).footprint.tiles(anchor: anchor)
    }

    /// Clears the kept site once Mining is known and builds the mine there;
    /// true while it is busy with that.
    private mutating func openMine(in world: inout World) -> Bool {
        guard let site = mineSite, world.research.isResearched(.mining) else { return false }
        mineTurns += 1
        if mineTurns == 1 {
            for tile in mineTiles(at: site) {
                world.enqueue(.demolish(at: tile))
            }
        } else if mineTurns > Self.maxSavingTurns || world.buildings.values.contains(where: { $0.kind == .mine && $0.owner == .player }) {
            mineSite = nil
            return false
        } else if case .allowed = world.canPlace(.mine, at: site) {
            if world.economy.balance > BuildingCatalog.spec(for: .mine).cost + 20 { world.enqueue(.place(.mine, at: site)) }
        } else {
            for (good, amount) in world.materialCost(of: .mine, for: .player).sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                world.enqueue(.marketBuy(home.id, good, min(amount, world.marketLeft(good, .bought))))
            }
        }
        return true
    }

    // MARK: - Sailing

    /// The next step toward the crop at home, once a house has asked and the
    /// town is big enough for the mid-game kit: the colony's port, its
    /// gardens, the home port, then the route. False while a step waits for
    /// money or materials.
    private func sail(in world: inout World) -> Bool {
        guard world.luxuryWish != nil, !world.shipsLuxuryHome, world.research.isResearched(.cultivation),
              world.buildings.values.count(where: { $0.kind == .house && $0.owner == .player }) >= sailsFromHouses
        else { return true }
        let map = world.tileToIslandMap()
        let garden = world.culture.luxuryChain.garden
        func owned(_ kind: BuildingKind, beside center: Building) -> [Building] {
            world.buildings.values
                .filter { $0.kind == kind && $0.owner == .player && world.islandFor(building: $0, tileToIsland: map) == map[center.anchor] }
                .sorted { $0.id.raw < $1.id.raw }
        }
        guard let port = owned(.port, beside: colony).first else {
            return PlayerBot.build(.port, from: colony, in: &world) { shoreSlot(on: colony, isLinked: false, in: $0) }
        }
        guard port.state == .operational else { return true }
        if owned(garden, beside: colony).count < Self.gardens {
            return PlayerBot.build(garden, from: colony, in: &world) { PlayerBot.slot(for: garden, within: 14, of: port.anchor, in: $0) }
        }
        guard let homePort = owned(.port, beside: home).first else {
            return PlayerBot.build(.port, from: home, in: &world) { shoreSlot(on: home, isLinked: true, in: $0) }
        }
        if homePort.state == .operational {
            world.enqueue(.bringHome(port: port.id, good: world.culture.luxuryChain.raw))
        }
        return true
    }

    private func shoreSlot(on center: Building, isLinked: Bool, in world: World) -> PlayerBot.Slot? {
        guard let island = world.tileToIslandMap()[center.anchor] else { return nil }
        return PlayerBot.portSlot(on: island, nearest: home.anchor, isLinked: isLinked, in: world)
    }
}

extension PlayerBot {
    /// Buys what the island lacks and builds; false while money or the
    /// season's market must grow first. A kind without a slot waits for nothing.
    static func build(
        _ kind: BuildingKind, from center: Building, in world: inout World, slot find: (World) -> Slot?
    ) -> Bool {
        let map = world.tileToIslandMap()
        let stock = world.islandStockpile(on: map[center.anchor], tileToIsland: map)
        var commands: [Command] = []
        var cost = BuildingCatalog.spec(for: kind).cost + cushion
        for (good, amount) in world.materialCost(of: kind, for: .player).sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            let missing = amount - stock[good, default: 0]
            guard missing > 0 else { continue }
            guard world.marketLeft(good, .bought) >= missing else { return false }
            commands.append(.marketBuy(center.id, good, missing))
            cost += Int64(missing) * world.marketQuote(good).buyPrice
        }
        guard world.economy.balance >= cost else { return false }
        guard let slot = find(world) else { return true }
        cost += Int64(slot.roads.count) * BuildingCatalog.spec(for: .road).cost
        guard world.economy.balance >= cost else { return false }
        commands += slot.roads.map { .place(.road, at: $0) }
        for command in commands + [.place(kind, at: slot.anchor)] {
            world.enqueue(command)
        }
        return true
    }

    /// The port site on `island` nearest `anchor`: with a road to that
    /// island's network, or with one road tile beside it.
    static func portSlot(
        on island: IslandID, nearest anchor: TileCoordinate, isLinked: Bool = true, in world: World
    ) -> Slot? {
        let map = world.tileToIslandMap()
        guard let bounds = world.islands.first(where: { $0.id == island })?.bounds else { return nil }
        let footprint = BuildingCatalog.spec(for: .port).footprint
        let sites = tiles(from: bounds.minX - 3, bounds.minY - 3, to: bounds.maxX + 1, bounds.maxY + 1)
            .filter { site in
                footprint.tiles(anchor: site).contains { map[$0] == island }
                    && world.siteRejection(.port, at: site, for: .player, tileToIsland: map) == nil
            }
            .sorted { (distance($0, anchor), $0.y, $0.x) < (distance($1, anchor), $1.y, $1.x) }
        for site in sites {
            if isLinked {
                if let roads = link(site, footprint, in: world, limit: 80) { return (roads, site) }
                continue
            }
            let besides = World.sideNeighbours(of: footprint, at: site)
            if let road = besides.first(where: { world.siteRejection(.road, at: $0, for: .player, tileToIsland: map) == nil }) {
                return ([road], site)
            }
        }
        return nil
    }
}
