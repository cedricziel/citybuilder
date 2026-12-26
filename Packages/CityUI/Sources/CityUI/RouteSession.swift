import CityCore
import Foundation

/// What the scene draws for routes: the in-progress route in route
/// mode, else the selected route. Spec: `rendering-2_5d` / Route overlay
/// from the session.
public struct RouteOverlay: Equatable, Sendable {
    public let waypoints: [Waypoint]
    /// Indices of segments that cross land, drawn red.
    public let redSegments: Set<Int>
    /// A rejected land tap to flash, reported once.
    public let flash: TileCoordinate?

    public init(waypoints: [Waypoint], redSegments: Set<Int> = [], flash: TileCoordinate? = nil) {
        self.waypoints = waypoints
        self.redSegments = redSegments
        self.flash = flash
    }
}

/// Route mode on the session (design D1). Spec: `platform-shells` /
/// Route mode.
public extension GameSession {
    /// The HUD offers "Ships & islands" once the player has a port, a ship or
    /// town centers on two islands, or a route exists. Asked every frame.
    var showsRoutesButton: Bool {
        !world.routes.isEmpty
            || world.ships.values.contains { $0.owner == .player }
            || world.buildings.values.contains { $0.kind == .port && $0.owner == .player }
            || hasTownsOnTwoIslands
    }

    /// Finding each town center's island costs a map of the world, so count them first.
    private var hasTownsOnTwoIslands: Bool {
        world.buildings.values.lazy.filter { $0.kind == .townCenter && $0.owner == .player }.prefix(2).count == 2
            && world.islandPlaces.filter { $0.owner == .player && $0.hasTownCenter }.count >= 2
    }

    /// An iPhone in portrait opens the list at the island's name in the top
    /// row. While the row names no island, More keeps the entry.
    var islandNameOpensList: Bool {
        showsRoutesButton && hud.currentIslandName != nil
    }

    /// Enters route mode, optionally starting at `port`.
    func beginRouteAuthoring(from port: EntityID? = nil) {
        guard !isGameOver else { return }
        cancelPendingPlacement()
        tileMenuRequest = nil
        selectedTile = nil
        selectedTool = .inspect
        routeList.select(nil)
        let authoring = RouteAuthoringViewModel { [weak self] in self?.enqueue($0) }
        authoring.snapshot = snapshot
        if let port {
            authoring.tapHandler(target: .port(id: port))
        }
        routeAuthoring = authoring
        refreshRoutePorts()
    }

    func commitRouteAuthoring() {
        // `commit` empties the plan, so its stops are read first.
        guard let stops = routeAuthoring?.inProgressWaypoints, routeAuthoring?.commit() == true else { return }
        routeAuthoring = nil
        notes.committed = CommittedRoute(stops: stops, routesBefore: Set(world.routes.keys))
    }

    func cancelRouteAuthoring() {
        routeAuthoring = nil
    }

    /// The route overlay for this frame; consumes a rejected-tap flash.
    func routeOverlay() -> RouteOverlay? {
        if let routeAuthoring {
            return RouteOverlay(
                waypoints: routeAuthoring.inProgressWaypoints,
                redSegments: routeAuthoring.redSegments,
                flash: routeAuthoring.consumeRejectedTapFeedback()?.location
            )
        }
        guard let id = routeList.selectedRouteID, let route = world.routes[id] else { return nil }
        return RouteOverlay(waypoints: route.waypoints)
    }
}

extension GameSession {
    func handleRouteTap(at tile: TileCoordinate) {
        guard let routeAuthoring, let snapshot = routeAuthoring.snapshot else { return }
        routeAuthoring.tapHandler(target: .resolve(tile: tile, in: snapshot))
    }
}
