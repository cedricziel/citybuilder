import Foundation

/// What a port on another island can bring home. Spec: `sea-transport` /
/// What a port can bring home.
public struct HomeOffer: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let good: Good
        /// Units in the port, and in the stores its roads reach beyond what
        /// those keep for their houses.
        public let waiting: Int
    }

    /// The first thing that keeps a ship from sailing.
    public enum Obstacle: Error, Equatable, Sendable {
        case noHomePort
        case noSeaPath
        case noShip
        case noFreeShip
    }

    /// What a home route carries now.
    public struct Voyage: Equatable, Sendable {
        public let route: RouteID
        /// The island the goods come from.
        public let island: IslandID
        public let goods: [Good]
        public let ship: EntityID
    }

    /// The island the goods go to; nil when the port cannot bring any home.
    public let home: IslandID?
    /// What is not on its way yet: the culture's raw luxury, its finished
    /// one, then the rest by units.
    public let goods: [Item]
    /// What sails from this port already.
    public let voyage: Voyage?
    public let obstacle: Obstacle?
    /// What the player's only ship does instead, when it is on another
    /// port's home route.
    public let busy: Voyage?
}

public extension World {
    /// What the player's `port` can bring home. Searches the whole sea when
    /// nothing leads home, so ask when a port is opened, not every frame.
    func homeOffer(from port: EntityID) -> HomeOffer {
        guard let port = offeringPort(port) else {
            return HomeOffer(home: nil, goods: [], voyage: nil, obstacle: nil, busy: nil)
        }
        let voyage = homeRoute(from: port.id).flatMap(homeVoyage)
        var obstacle: HomeOffer.Obstacle?
        if voyage == nil, case let .failure(reason) = homePassage(from: port) {
            obstacle = reason
        }
        let onlyRoute = fleet.count == 1 ? fleet.values.first?.routeID.flatMap { routes[$0] } : nil
        return HomeOffer(
            home: homeIslandID(in: tileToIslandMap()),
            goods: homeGoods(at: port).filter { voyage?.goods.contains($0.good) != true },
            voyage: voyage,
            obstacle: obstacle,
            busy: obstacle == .noFreeShip ? onlyRoute.flatMap(homeVoyage) : nil
        )
    }

    /// Ticks until the ship of a home route has loaded at its port and
    /// reached home, when the load is ready. Nil for any other route.
    func ticksToNextLanding(on route: RouteID) -> Int? {
        guard let route = routes[route], route.isHomeRoute, let ship = homeShip(of: route),
              let home = route.waypoints.lastIndex(where: { if case .port = $0 { true } else { false } })
        else { return nil }
        var ticks = 0, position = ship.position
        func sail(to target: Fixed2D) {
            let speed = max(1, Int(route.speed.raw))
            ticks += (Int(position.distance(to: target).raw) + speed - 1) / speed
            position = target
        }
        for stop in ship.approach {
            sail(to: Fixed2D(stop))
        }
        // On to the port, the first stop, and from there home.
        let count = route.waypoints.count
        let next = ship.waypointIdx == 0 ? count : ship.waypointIdx
        for step in next ... count + home {
            sail(to: waypointPosition(route.waypoints[step % count]))
        }
        return ticks
    }

    /// The player's shipyard a port's callout leads to: one with a ship on
    /// order before one without, then the lowest ID. Spec: `platform-shells`
    /// / A port leads to the shipyard the player has.
    func calloutShipyard() -> Building? {
        buildings.values.lazy
            .filter { $0.kind == .shipyard && $0.owner == .player }
            .min { (isShipOnOrder(at: $0.id) ? 0 : 1, $0.id.raw) < (isShipOnOrder(at: $1.id) ? 0 : 1, $1.id.raw) }
    }

    /// The home route that sails from `port`. One that is broken or has no
    /// ship does not sail, and `bringHome` replaces it.
    func homeRoute(from port: EntityID) -> Route? {
        homeRoutes(from: port).first { route in
            !route.state.isBroken && homeShip(of: route) != nil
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
        guard case let .success(passage) = homePassage(from: port) else { return }
        let way = passage.way, ship = passage.ship
        for stale in homeRoutes(from: id) {
            applyDeleteRoute(id: stale.id)
        }

        let between = way.path.dropFirst().dropLast().map { Waypoint.sea(position: Fixed2D($0)) }
        let route = Route(
            id: EntityID(raw: nextEntityRaw),
            waypoints: [.port(id: id)] + between + [.port(id: way.homePort)] + between.reversed(),
            manifest: Self.homeManifest([good], from: id, to: way.homePort, capacity: ship.shipClass.capacity),
            speed: ship.shipClass.baseSpeed,
            state: .active,
            isHomeRoute: true
        )
        nextEntityRaw &+= 1
        routes[route.id] = route
        applyAssignShipToRoute(shipID: ship.id, routeID: route.id)
        ships[ship.id]?.approach = passage.approach
    }

    /// Spec: `sea-transport` / Take a good off a home route.
    mutating func applyLeaveHomeGood(port id: EntityID, good: Good) {
        guard let route = homeRoute(from: id), let loaded = route.manifest[id]?.map(\.good), loaded.contains(good) else { return }
        let left = loaded.filter { $0 != good }
        if left.isEmpty {
            applyDeleteRoute(id: route.id)
        } else {
            setHomeGoods(left, on: route, from: id)
        }
    }

    private mutating func addHomeGood(_ good: Good, to route: Route, from port: EntityID) {
        let loaded = (route.manifest[port] ?? []).map(\.good)
        guard !loaded.contains(good) else { return }
        setHomeGoods(loaded + [good], on: route, from: port)
    }

    private mutating func setHomeGoods(_ goods: [Good], on route: Route, from port: EntityID) {
        guard let homePort = route.manifest.keys.first(where: { $0 != port }),
              let capacity = ships.values.filter({ $0.routeID == route.id }).map(\.shipClass.capacity).min()
        else { return }
        routes[route.id]?.manifest = Self.homeManifest(goods, from: port, to: homePort, capacity: capacity)
    }

    private static func homeManifest(
        _ goods: [Good], from port: EntityID, to homePort: EntityID, capacity: Int
    ) -> [PortID: [ManifestAction]] {
        [
            port: goods.map { .loadUpTo(good: $0, qty: capacity / goods.count) },
            homePort: goods.map { .unloadUpTo(good: $0, qty: capacity) }
        ]
    }

    private func homeRoutes(from port: EntityID) -> [Route] {
        routes.values.filter { $0.isHomeRoute && $0.waypoints.first == .port(id: port) }.sorted { $0.id.raw < $1.id.raw }
    }

    private func homeShip(of route: Route) -> Ship? {
        ships.values.filter { $0.routeID == route.id }.min { $0.id.raw < $1.id.raw }
    }

    private func homeVoyage(of route: Route) -> HomeOffer.Voyage? {
        guard route.isHomeRoute, let ship = homeShip(of: route), case let .port(id)? = route.waypoints.first,
              let port = buildings[id], let island = islandFor(building: port, tileToIsland: tileToIslandMap())
        else { return nil }
        return .init(route: route.id, island: island, goods: (route.manifest[id] ?? []).map(\.good), ship: ship.id)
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
        let reserves = hubReserves(service: hubService())
        for store in homeStores(of: port) {
            for good in Good.allCases {
                let units = spare(good, in: store.id, reserves: reserves)
                if units > 0 { waiting[good, default: 0] += units }
            }
        }
        let map = tileToIslandMap()
        let island = islandFor(building: port, tileToIsland: map)
        for building in buildings.values where building.owner == .player && building.state == .operational {
            guard let made = ProductionCatalog.recipe(for: building.kind)?.outputs,
                  islandFor(building: building, tileToIsland: map) == island
            else { continue }
            for good in made.keys {
                waiting[good, default: 0] += 0
            }
        }
        let chain = culture.luxuryChain
        func rank(_ good: Good) -> Int {
            good == chain.raw ? 0 : good == chain.good ? 1 : 2
        }
        return Good.allCases.enumerated()
            .compactMap { order, good in
                waiting[good].map { (key: (rank(good), -$0, order), item: HomeOffer.Item(good: good, waiting: $0)) }
            }
            .sorted { $0.key < $1.key }
            .map(\.item)
    }

    /// The port and the operational player stores that share its roads,
    /// other ports left out.
    func homeStores(of port: Building) -> [Building] {
        let roads = accessRoads(of: port)
        return [port] + goodsBuffers(of: .player).filter { store in
            store.kind != .port && store.state == .operational && joinedRoads(roads, accessRoads(of: store)) != nil
        }
    }

    // MARK: - The way home

    /// The player's operational ports on the home island.
    func homePorts(tileToIsland: [TileCoordinate: IslandID]) -> [Building] {
        let home = homeIslandID(in: tileToIsland)
        return goodsBuffers(of: .player).filter {
            $0.kind == .port && $0.state == .operational && islandFor(building: $0, tileToIsland: tileToIsland) == home
        }
    }

    /// The length of a sea path, leg by leg.
    static func seaLength(of path: [TileCoordinate]) -> Int64 {
        zip(path, path.dropFirst()).reduce(Int64(0)) { sum, leg in
            sum + Int64(Fixed2D(leg.0).distance(to: Fixed2D(leg.1)).raw)
        }
    }

    private struct Crossing {
        let homePort: EntityID
        let path: [TileCoordinate]
        let length: Int64
    }

    private struct Passage {
        let way: Crossing
        let ship: Ship
        let approach: [TileCoordinate]
    }

    /// The way to the home port with the shortest sea path, ties by lower ID,
    /// and the free ship of the lowest ID that can reach the port.
    private func homePassage(from port: Building) -> Result<Passage, HomeOffer.Obstacle> {
        let homePorts = homePorts(tileToIsland: tileToIslandMap())
        guard !homePorts.isEmpty else { return .failure(.noHomePort) }
        let crossings = homePorts.compactMap { crossing(from: port, to: $0) }
        guard let best = crossings.min(by: { ($0.length, $0.homePort.raw) < ($1.length, $1.homePort.raw) }) else {
            return .failure(.noSeaPath)
        }
        let fleet = ships.values.filter { $0.owner == .player }
        guard !fleet.isEmpty else { return .failure(.noShip) }
        // A returning ship's route has ended.
        let free = fleet.filter { $0.state == .returning || ($0.state == .idle && $0.routeID == nil) }
        for ship in free.sorted(by: { $0.id.raw < $1.id.raw }) {
            guard let start = waterTile(nearest: ship.position.tile), let path = seaPath(from: start, to: best.path[0]) else { continue }
            return .success(Passage(way: best, ship: ship, approach: path.dropLast()))
        }
        return .failure(.noFreeShip)
    }

    private func crossing(from port: Building, to homePort: Building) -> Crossing? {
        guard let from = port.shipAnchor, let to = homePort.shipAnchor, let path = seaPath(from: from, to: to) else { return nil }
        return Crossing(homePort: homePort.id, path: path, length: Self.seaLength(of: path))
    }
}
