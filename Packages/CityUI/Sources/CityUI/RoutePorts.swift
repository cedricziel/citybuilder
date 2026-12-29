import CityCore
import CoreGraphics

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

/// The port picked by name, and the camera that shows it.
struct PickedPort: Equatable {
    let port: EntityID
    var camera: Camera
}

extension GameSession {
    func refreshRoutePorts() {
        guard let routeAuthoring, let ports = RoutePort.renamed(routeAuthoring.ports, in: world) else { return }
        routeAuthoring.ports = ports
    }

    /// Makes `port` the next stop, with the water stops that lead there, and
    /// shows it on the map.
    func addRouteStop(at port: EntityID, animated: Bool) {
        guard let routeAuthoring, let building = world.buildings[port] else { return }
        let way = routeAuthoring.inProgressWaypoints.last.flatMap { world.waterStops(from: $0, to: .port(id: port)) }
        routeAuthoring.addPort(port, after: way ?? [])
        centerCamera(onX: Double(building.anchor.x), y: Double(building.anchor.y), animated: animated)
        routeAuthoring.pickedPort = PickedPort(port: port, camera: settledCamera)
    }

    /// Moves the picked port to the middle of the map the planner's `panel` leaves free: above it, or
    /// beside it where it stands to one side. A map moved since the pick stays.
    func showPickedPort(clearOf panel: CGRect, on screen: HUDScreen, animated: Bool) {
        guard let routeAuthoring, let picked = routeAuthoring.pickedPort, let building = world.buildings[picked.port]
        else { return }
        guard settledCamera == picked.camera else {
            routeAuthoring.pickedPort = nil
            return
        }
        let (size, insets, layout) = (screen.size, screen.insets, screen.layout)
        let isBeside = panel.width < size.width / 2
        let top = InspectorCalloutLayout.topBarBottom(topInset: insets.top, layout: layout)
        let bottom = isBeside ? size.height - insets.bottom : panel.minY
        // Route mode hides the build rail, so the map starts at the edge.
        let left = insets.leading
        let right = isBeside ? panel.minX : size.width - insets.trailing
        let shift = CGSize(width: (left + right - size.width) / 2, height: (top + bottom - size.height) / 2)
        let move = Self.cameraDelta(forScreenDelta: shift, zoom: picked.camera.zoom)
        let middle = Self.middle(of: building)
        let target = cameraOnMap(x: middle.x + move.x, y: middle.y + move.y)
        centerCamera(onX: target.x, y: target.y, animated: animated)
        routeAuthoring.pickedPort?.camera = settledCamera
    }
}
