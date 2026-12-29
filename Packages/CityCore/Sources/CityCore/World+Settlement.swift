/// The settlers on their way to an island. Spec: `island-settlement` / The
/// voyage.
public struct SettlerVoyage: Codable, Hashable, Sendable {
    public let islandID: IslandID
    public let shipID: EntityID
    /// What comes back if they don't land.
    public let paid: Int64
}

/// The island the player can send settlers to next, and what that takes.
public struct SettlementOffer: Equatable, Sendable {
    public let islandID: IslandID
    public let price: Int64
    /// What stays in the till on top of the price.
    public let reserve: Int64
}

/// What a settled island lacks before its wood comes home. Spec:
/// `platform-shells` / The line leads on after paying.
public enum SettlementNeed: Equatable, Sendable {
    case port(IslandID)
    /// No ship takes wood from the port.
    case woodHome(IslandID, port: EntityID)
}

/// Why sending settlers is refused.
public enum SettlementRefusal: Equatable, Sendable {
    case voyageUnderWay
    /// Not the island on offer: settled, somebody's, or not yet its turn.
    case notOffered
    case notEnoughMoney
    case noSeaPath
}

public extension World {
    var settlerVoyage: SettlerVoyage? {
        islandGame?.voyage
    }

    /// Where settlers would put the town center on `island`; nil unless it is
    /// still free to settle.
    func settlementSite(on island: IslandID) -> TileCoordinate? {
        guard owner(ofIsland: island) == nil else { return nil }
        return islandsToSettle.first { $0.islandID == island }?.townCenterSite
    }

    /// A ship can get from home to `island`; false unless it is one to settle.
    /// The offer stays on such an island, to say so.
    func canSail(to island: IslandID) -> Bool {
        landingTile(of: island) != nil
    }

    /// About how many ticks until the settlers reach the coast; nil while none
    /// sail. Fixed-point steps can add a tick to a leg.
    var settlerTicksLeft: Int? {
        guard let voyage = settlerVoyage, let ship = ships[voyage.shipID] else { return nil }
        let speed = Int64(ship.shipClass.baseSpeed.raw)
        var from = ship.position
        return ship.approach.reduce(0) { ticks, stop in
            let leg = Int64(from.distance(to: Fixed2D(stop)).raw)
            from = Fixed2D(stop)
            // A ship stops at each waypoint, whatever is left of the tick.
            return ticks + Int((leg + speed - 1) / speed)
        }
    }

    /// Nil when every settled island has a port and a ship for its wood, and
    /// while none is settled.
    var settlementNeed: SettlementNeed? {
        let settled = islandsToSettle.filter(\.isSettled).map(\.islandID)
        guard !settled.isEmpty else { return nil }
        let ports = settled.map { (island: $0, port: playerPort(on: $0)) }
        if let bare = ports.first(where: { $0.port == nil }) { return .port(bare.island) }
        // The islands a route with a ship takes wood from, sawn or not.
        let sailed = Set(ships.values.compactMap(\.routeID))
        let loading = routes.values
            .filter { $0.state == .active && sailed.contains($0.id) }
            .flatMap { route in
                route.manifest.filter { _, actions in
                    actions.contains {
                        if case let .loadUpTo(good, _) = $0 { good == .wood || good == .planks } else { false }
                    }
                }.keys
            }
        let map = tileToIslandMap()
        let served = Set(loading.compactMap { buildings[$0] }.compactMap { islandFor(building: $0, tileToIsland: map) })
        guard let waiting = ports.first(where: { !served.contains($0.island) }), let port = waiting.port else { return nil }
        return .woodHome(waiting.island, port: port.id)
    }

    /// The nearest island still free, by sea from home; nil while settlers
    /// sail and when none is left.
    var settlementOffer: SettlementOffer? {
        guard settlerVoyage == nil, let next = islandsToSettle.first(where: { owner(ofIsland: $0.islandID) == nil })
        else { return nil }
        let settled = islandsToSettle.count(where: \.isSettled)
        return SettlementOffer(
            islandID: next.islandID,
            price: IslandStartCatalog.settlePrice + IslandStartCatalog.settlePriceStep * Int64(settled),
            reserve: IslandStartCatalog.settleReserve
        )
    }

    /// Why sending settlers to `island` would be refused, nil when it would
    /// not be.
    func settlementRefusal(of island: IslandID) -> SettlementRefusal? {
        guard settlerVoyage == nil else { return .voyageUnderWay }
        guard let offer = settlementOffer, offer.islandID == island else { return .notOffered }
        guard economy.balance >= offer.price + offer.reserve else { return .notEnoughMoney }
        return landingTile(of: island) == nil ? .noSeaPath : nil
    }
}

extension World {
    func isSettlerShip(_ id: EntityID) -> Bool {
        settlerVoyage?.shipID == id
    }

    // MARK: - Planning

    /// Notes where settlers set out from and where each island is landed on,
    /// and puts the islands in the order they are offered: by the length of
    /// the way from home, ties by lower ID.
    mutating func planVoyages() {
        let dock = ships.values.filter { $0.owner == .player }.min { $0.id.raw < $1.id.raw }?.position.tile
        islandGame?.settlerDock = dock
        let reached = water(besides: dock.map { [$0] } ?? []).isReached
        let map = tileToIslandMap()
        let planned = islandsToSettle.map { island in
            var island = island
            island.landingTile = landingTile(on: island, among: reached, tileToIsland: map)
            let way = island.landingTile.flatMap { tile in dock.flatMap { seaPath(from: $0, to: tile) } }
            return (island: island, length: way.map(Self.seaLength) ?? .max)
        }
        islandGame?.islandsToSettle = planned
            .sorted { ($0.length, $0.island.islandID) < ($1.length, $1.island.islandID) }
            .map(\.island)
    }

    /// The water beside the island nearest its town center site that a ship
    /// reaches from the dock.
    private func landingTile(
        on island: IslandToSettle, among reached: [Bool], tileToIsland: [TileCoordinate: IslandID]
    ) -> TileCoordinate? {
        guard let land = islands.first(where: { $0.id == island.islandID }) else { return nil }
        let site = island.townCenterSite
        func distance(_ tile: TileCoordinate) -> Int {
            let dx = tile.x - site.x - 1, dy = tile.y - site.y - 1
            return dx * dx + dy * dy
        }
        return islandTiles(of: land, tileToIsland: tileToIsland)
            .flatMap { Self.sideNeighbours(of: Footprint(width: 1, height: 1), at: $0) }
            .filter { terrain(at: $0) == .water && reached[$0.y * mapWidth + $0.x] }
            .min { (distance($0), $0.y, $0.x) < (distance($1), $1.y, $1.x) }
    }

    private func landingTile(of island: IslandID) -> TileCoordinate? {
        islandsToSettle.first { $0.islandID == island }?.landingTile
    }

    // MARK: - Commands

    mutating func applySettlementCommand(_ command: Command, events: inout [WorldEvent]) {
        if case let .settleIsland(island) = command {
            applySettle(island)
        } else if case .recallSettlers = command {
            returnSettlers(calledBack: true, events: &events)
        }
    }

    /// From the home port with the shortest way to `landing`, ties by lower
    /// ID, or without one from the settlers' dock.
    private func settlerPath(to landing: TileCoordinate) -> [TileCoordinate]? {
        let fromPorts = homePorts(tileToIsland: tileToIslandMap())
            .compactMap { port in
                port.shipAnchor.flatMap { seaPath(from: $0, to: landing) }
                    .map { (length: Self.seaLength(of: $0), id: port.id.raw, path: $0) }
            }
            .min { ($0.length, $0.id) < ($1.length, $1.id) }
        return fromPorts?.path ?? islandGame?.settlerDock.flatMap { seaPath(from: $0, to: landing) }
    }

    private mutating func applySettle(_ island: IslandID) {
        guard settlementRefusal(of: island) == nil, let price = settlementOffer?.price,
              let path = landingTile(of: island).flatMap(settlerPath), let start = path.first
        else { return }
        economy.deduct(price)
        let ship = addShip(at: start, owner: .player)
        ships[ship]?.state = .sailing
        ships[ship]?.approach = Array(path.dropFirst())
        islandGame?.voyage = SettlerVoyage(islandID: island, shipID: ship, paid: price)
    }

    /// Ends the voyage without a landing: the price is back, the ship and
    /// what came with it are gone.
    private mutating func returnSettlers(calledBack: Bool, events: inout [WorldEvent]) {
        guard let voyage = settlerVoyage else { return }
        economy.credit(voyage.paid)
        ships[voyage.shipID] = nil
        islandGame?.voyage = nil
        events.append(.settlersReturned(island: voyage.islandID, refund: voyage.paid, calledBack: calledBack))
    }

    // MARK: - The landing

    /// Lands the settlers whose ship has reached the coast, or sends them
    /// home when they cannot.
    mutating func runSettlementSystem(events: inout [WorldEvent]) {
        guard let voyage = settlerVoyage else { return }
        if let ship = ships[voyage.shipID], !ship.approach.isEmpty { return }
        guard ships[voyage.shipID] != nil,
              let index = islandsToSettle.firstIndex(where: { $0.islandID == voyage.islandID }),
              canLand(on: islandsToSettle[index])
        else {
            returnSettlers(calledBack: false, events: &events)
            return
        }
        land(voyage, at: index, events: &events)
    }

    /// Still nobody's, its site on land, and nothing on it or on its road ring.
    private func canLand(on island: IslandToSettle) -> Bool {
        let site = island.townCenterSite
        return owner(ofIsland: island.islandID) == nil
            && BuildingCatalog.spec(for: .townCenter).footprint.tiles(anchor: site).allSatisfy { terrain(at: $0) != .water }
            && Self.ringSquare(of: site).allSatisfy { !isTaken($0) }
    }

    private mutating func land(_ voyage: SettlerVoyage, at index: Int, events: inout [WorldEvent]) {
        islandGame?.islandsToSettle?[index].isSettled = true
        islandGame?.voyage = nil
        ships[voyage.shipID]?.state = .idle

        let id = EntityID(raw: nextEntityRaw)
        nextEntityRaw &+= 1
        var center = Building(id: id, kind: .townCenter, anchor: islandsToSettle[index].townCenterSite, state: .constructing)
        center.buildTicksOverride = IslandStartCatalog.settlerBuildTicks
        buildings[id] = center
        for tile in center.footprint.tiles(anchor: center.anchor) {
            occupiedTiles[tile] = id
        }
        var store = Self.newStockpile(for: .townCenter)
        for (good, amount) in IslandStartCatalog.settlerStock {
            store?.deposit(good, amount: amount)
        }
        stockpiles[id] = store
        seedStarterRoads(around: center)
        events.append(.settlersLanded(island: voyage.islandID, townCenter: id))
    }
}
