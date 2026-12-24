import Foundation

/// What a port on another island can bring home. Spec: `sea-transport` /
/// What a port can bring home.
public struct HomeOffer: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let good: Good
        /// Units in the port and in the stores its roads reach.
        public let waiting: Int
    }

    /// The first thing that keeps a ship from sailing.
    public enum Obstacle: Error, Equatable, Sendable {
        case noHomePort
        case noSeaPath
        case noFreeShip
    }

    /// The culture's raw luxury, its finished one, then the rest by units.
    public let goods: [Item]
    public let obstacle: Obstacle?
}

public extension World {
    /// What the player's `port` can bring home. Searches the whole sea when
    /// nothing leads home, so ask when a port is opened, not every frame.
    func homeOffer(from port: EntityID) -> HomeOffer {
        guard let port = offeringPort(port) else { return HomeOffer(goods: [], obstacle: nil) }
        var obstacle: HomeOffer.Obstacle?
        if homeRoute(from: port.id) == nil, case let .failure(reason) = homePassage(from: port) {
            obstacle = reason
        }
        return HomeOffer(goods: homeGoods(at: port), obstacle: obstacle)
    }

    /// The home route that sails from `port`. One that is broken or has no
    /// ship does not sail, and `bringHome` replaces it.
    func homeRoute(from port: EntityID) -> Route? {
        homeRoutes(from: port).first { route in
            !route.state.isBroken && ships.values.contains { $0.routeID == route.id }
        }
    }
}

extension World {
    /// Spec: `sea-transport` / Bring a good home.
    mutating func applyBringHome(port id: EntityID, good: Good) {
        guard let port = offeringPort(id), homeGoods(at: port).contains(where: { $0.good == good }) else { return }
        if let route = homeRoute(from: id) {
            addHomeGood(good, to: route, from: id)
            return
        }
        guard case let .success(passage) = homePassage(from: port), let ship = ships[passage.ship] else { return }
        for stale in homeRoutes(from: id) { applyDeleteRoute(id: stale.id) }

        let between = passage.path.dropFirst().dropLast().map { Waypoint.sea(position: Fixed2D($0)) }
        let route = Route(
            id: EntityID(raw: nextEntityRaw),
            waypoints: [.port(id: id)] + between + [.port(id: passage.homePort)] + between.reversed(),
            manifest: Self.homeManifest([good], from: id, to: passage.homePort, capacity: ship.shipClass.capacity),
            speed: ship.shipClass.baseSpeed,
            state: .active,
            isHomeRoute: true
        )
        nextEntityRaw &+= 1
        routes[route.id] = route
        applyAssignShipToRoute(shipID: ship.id, routeID: route.id)
        let start = route.waypoints.firstIndex { !segmentCrossesLand(from: ship.position, to: waypointPosition($0)) }
        ships[ship.id]?.waypointIdx = start ?? 0
    }

    private mutating func addHomeGood(_ good: Good, to route: Route, from port: EntityID) {
        let loaded = (route.manifest[port] ?? []).map(\.good)
        guard !loaded.contains(good), let homePort = route.manifest.keys.first(where: { $0 != port }),
              let capacity = ships.values.filter({ $0.routeID == route.id }).map(\.shipClass.capacity).min()
        else { return }
        routes[route.id]?.manifest = Self.homeManifest(loaded + [good], from: port, to: homePort, capacity: capacity)
    }

    private static func homeManifest(
        _ goods: [Good], from port: EntityID, to homePort: EntityID, capacity: Int
    ) -> [PortID: [ManifestAction]] {
        [
            port: goods.map { .loadUpTo(good: $0, qty: capacity / goods.count) },
            homePort: goods.map { .unloadUpTo(good: $0, qty: capacity) },
        ]
    }

    private func homeRoutes(from port: EntityID) -> [Route] {
        routes.values.filter { $0.isHomeRoute && $0.waypoints.first == .port(id: port) }.sorted { $0.id.raw < $1.id.raw }
    }

    // MARK: - The port's side

    /// An operational player port on an island other than home.
    private func offeringPort(_ id: EntityID) -> Building? {
        guard let port = buildings[id], port.kind == .port, port.owner == .player, port.state == .operational else { return nil }
        let map = tileToIslandMap()
        guard let island = islandFor(building: port, tileToIsland: map), island != homeIslandID(in: map) else { return nil }
        return port
    }

    private func homeGoods(at port: Building) -> [HomeOffer.Item] {
        var waiting: [Good: Int] = [:]
        for store in homeStores(of: port) {
            for good in Good.allCases {
                let units = stockpiles[store.id]?.quantity(of: good) ?? 0
                if units > 0 { waiting[good, default: 0] += units }
            }
        }
        let map = tileToIslandMap()
        let island = islandFor(building: port, tileToIsland: map)
        for building in buildings.values where building.owner == .player && building.state == .operational {
            guard let made = ProductionCatalog.recipe(for: building.kind)?.outputs,
                  islandFor(building: building, tileToIsland: map) == island
            else { continue }
            for good in made.keys { waiting[good, default: 0] += 0 }
        }
        let chain = culture.luxuryChain
        func rank(_ good: Good) -> Int { good == chain.raw ? 0 : good == chain.good ? 1 : 2 }
        return Good.allCases.enumerated()
            .compactMap { order, good in waiting[good].map { (key: (rank(good), -$0, order), item: HomeOffer.Item(good: good, waiting: $0)) } }
            .sorted { $0.key < $1.key }
            .map(\.item)
    }

    /// The port and the operational player stores that share its roads,
    /// other ports left out.
    private func homeStores(of port: Building) -> [Building] {
        guard let road = anyAdjacentRoad(anchor: port.anchor, footprint: port.footprint) else { return [port] }
        let labels = roadGraph.componentLabels()
        return [port] + goodsBuffers(of: .player).filter { store in
            store.kind != .port && store.state == .operational
                && anyAdjacentRoad(anchor: store.anchor, footprint: store.footprint).map { labels[$0] == labels[road] } == true
        }
    }

    // MARK: - The way home

    private struct HomePassage {
        let homePort: EntityID
        let path: [TileCoordinate]
        let ship: EntityID
    }

    /// The way to the home port with the shortest sea path, ties by lower ID,
    /// and the free ship of the lowest ID.
    private func homePassage(from port: Building) -> Result<HomePassage, HomeOffer.Obstacle> {
        let map = tileToIslandMap()
        let home = homeIslandID(in: map)
        let homePorts = goodsBuffers(of: .player).filter {
            $0.kind == .port && $0.state == .operational && islandFor(building: $0, tileToIsland: map) == home
        }
        guard !homePorts.isEmpty else { return .failure(.noHomePort) }
        var best: (port: EntityID, path: [TileCoordinate], length: Int64)?
        for candidate in homePorts {
            guard let from = port.shipAnchor, let to = candidate.shipAnchor, let path = seaPath(from: from, to: to) else { continue }
            let length = zip(path, path.dropFirst()).reduce(Int64(0)) { $0 + Int64(Fixed2D($1.0).distance(to: Fixed2D($1.1)).raw) }
            if best.map({ length < $0.length }) ?? true { best = (candidate.id, path, length) }
        }
        guard let best else { return .failure(.noSeaPath) }
        let free = ships.values.filter { $0.owner == .player && $0.state == .idle && $0.routeID == nil }
        guard let ship = free.min(by: { $0.id.raw < $1.id.raw }) else { return .failure(.noFreeShip) }
        return .success(HomePassage(homePort: best.port, path: best.path, ship: ship.id))
    }
}
