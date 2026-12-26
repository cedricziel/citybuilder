import CityCore

/// A port by name, as the route planner and the ships list call it. Spec: `platform-shells` / Route mode.
struct RoutePort: Equatable, Identifiable {
    let id: EntityID
    var name: String
    let isYours: Bool
    /// "#RRGGBB" of its town.
    let colourHex: String

    /// "Your port on Ashford", or "<rival>'s port".
    var title: String {
        isYours ? GameText.string("routes.yourPortOn", name) : GameText.string("routes.rivalPort", name)
    }
}

extension RoutePort {
    /// Every port named anew once one was built or demolished, else nil. Finding
    /// their islands maps the whole world, so not on every tick.
    static func renamed(_ known: [RoutePort], in world: World) -> [RoutePort]? {
        let standing = world.buildings.values.lazy.filter { $0.kind == .port }.map(\.id)
        return Set(standing) == Set(known.map(\.id)) ? nil : all(in: world)
    }

    /// Yours first; two of one name are told apart by their place.
    private static func all(in world: World) -> [RoutePort] {
        let buildings = world.buildings.values.filter { $0.kind == .port }.sorted { $0.id.raw < $1.id.raw }
        var ports = buildings.map { named($0, in: world) }
        let sharing = Dictionary(grouping: ports, by: \.name)
        for (index, port) in buildings.enumerated() where sharing[ports[index].name, default: []].count > 1 {
            ports[index].name += " (\(port.anchor.x), \(port.anchor.y))"
        }
        return ports.filter(\.isYours) + ports.filter { !$0.isYours }
    }

    private static func named(_ port: Building, in world: World) -> RoutePort {
        if let rival = port.owner.rivalID.flatMap(world.rival) {
            return RoutePort(id: port.id, name: rival.displayName, isYours: false, colourHex: rival.colour.hex)
        }
        let island = PortHomeSection.island(of: port, in: world).map { PortHomeSection.islandName($0, in: world) } ?? ""
        return RoutePort(id: port.id, name: island, isYours: true, colourHex: RivalColour.playerHex)
    }
}

extension GameSession {
    func refreshRoutePorts() {
        guard let routeAuthoring, let ports = RoutePort.renamed(routeAuthoring.ports, in: world) else { return }
        routeAuthoring.ports = ports
    }

    /// Makes `port` the next stop, with the water stops that lead there, and
    /// shows it on the map.
    func addRouteStop(at port: EntityID, animated: Bool) {
        guard let routeAuthoring, let site = world.buildings[port]?.anchor else { return }
        let way = routeAuthoring.inProgressWaypoints.last.flatMap { world.waterStops(from: $0, to: .port(id: port)) }
        routeAuthoring.addPort(port, after: way ?? [])
        centerCamera(onX: Double(site.x), y: Double(site.y), animated: animated)
    }
}
