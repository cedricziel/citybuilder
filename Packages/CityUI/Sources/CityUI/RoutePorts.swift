import CityCore

/// A port that the route planner offers by name. Spec: `platform-shells` / Route mode.
struct RoutePort: Equatable, Identifiable {
    let id: EntityID
    var name: String
    let isYours: Bool
    /// "#RRGGBB" of its town.
    let colourHex: String
}

extension GameSession {
    /// Names every port anew when one was built or demolished. Finding their
    /// islands maps the whole world, so not on every tick.
    func refreshRoutePorts() {
        guard let routeAuthoring else { return }
        let buildings = world.buildings.values.filter { $0.kind == .port }.sorted { $0.id.raw < $1.id.raw }
        guard Set(buildings.map(\.id)) != Set(routeAuthoring.ports.map(\.id)) else { return }
        var ports = buildings.map(routePort)
        let sharing = Dictionary(grouping: ports, by: \.name)
        for (index, port) in buildings.enumerated() where sharing[ports[index].name, default: []].count > 1 {
            ports[index].name += " (\(port.anchor.x), \(port.anchor.y))"
        }
        routeAuthoring.ports = ports.filter(\.isYours) + ports.filter { !$0.isYours }
    }

    private func routePort(_ port: Building) -> RoutePort {
        if let rival = port.owner.rivalID.flatMap(world.rival) {
            return RoutePort(id: port.id, name: rival.displayName, isYours: false, colourHex: rival.colour.hex)
        }
        let island = PortHomeSection.island(of: port, in: world).map(islandName) ?? ""
        return RoutePort(id: port.id, name: island, isYours: true, colourHex: RivalColour.playerHex)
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
