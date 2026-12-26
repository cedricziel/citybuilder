import Foundation

// Ships and carriers of home routes, per tick. Spec: `sea-transport` / A
// home route keeps moving, A port gathers for its home route.

extension World {
    /// A ship on a home route tries every action in one tick and sails on
    /// once a unit moved, so a good that ran out does not hold back the
    /// others. At home it lands everything on board.
    mutating func tickDockOnHomeRoute(
        _ ship: inout Ship, route: Route, stop: Int, portID: PortID, events: inout [WorldEvent]
    ) {
        let isLoading = route.waypoints.first == .port(id: portID)
        let actions = homeDockActions(ship, on: route, portID: portID)
        var isDone = !isLoading && ship.cargo.isEmpty
        for action in actions {
            let moved = applyManifestAction(action, ship: &ship, portID: portID, events: &events)
            isDone = isDone || moved
        }
        ship.dockedTicksWaited &+= 1
        guard isDone || ship.dockedTicksWaited >= Self.shipDockTimeout else { return }
        ship.state = .sailing
        ship.waypointIdx = (stop + 1) % route.waypoints.count
        ship.dockedManifestIndex = 0
        ship.dockedTicksWaited = 0
    }

    /// What a home route's ship tries at this port: its loads at the start of
    /// the route, everything on board at the other end.
    func homeDockActions(_ ship: Ship, on route: Route, portID: PortID) -> [ManifestAction] {
        route.waypoints.first == .port(id: portID)
            ? route.manifest[portID] ?? []
            : Good.allCases.filter { ship.cargo[$0] != nil }.map { .unloadUpTo(good: $0, qty: ship.shipClass.capacity) }
    }

    /// Units a carrier on foot brings to a port in one basket.
    private static let homeBasketUnits = 10

    /// Ports fetch what their home route loads from the other stores on
    /// their roads, one load of a good at a time. A hub gives only what it
    /// holds above its reserve: it would fetch the rest back from the port.
    mutating func spawnHomeRouteCarriers(service: HubService, events: inout [WorldEvent]) {
        let gathering = routes.values.filter { $0.isHomeRoute && $0.state == .active }.sorted { $0.id.raw < $1.id.raw }
        guard !gathering.isEmpty else { return }
        let reserves = hubReserves(service: service)
        let vehicle = CarrierConfig.vehicle(in: age(of: .player))
        let stores = goodsBuffers(of: .player).filter { $0.state == .operational && $0.kind != .port }
        for route in gathering {
            guard case let .port(portID)? = route.waypoints.first, let port = buildings[portID], port.state == .operational
            else { continue }
            let roads = accessRoads(of: port)
            guard roads.first != nil else { continue }
            for case let .loadUpTo(good, amount) in route.manifest[portID] ?? [] {
                let short = shortfall(of: good, at: portID, below: amount)
                guard short > 0, inboundUnits(to: portID, good: good).ofGood == 0,
                      let (source, path) = nearestBuffer(
                          holding: good, toRoads: roads, among: stores.filter { spare(good, in: $0.id, reserves: reserves) > 0 }
                      )
                else { continue }
                let ready = min(short, spare(good, in: source, reserves: reserves))
                var haul = CarrierConfig.haul(ready: ready, along: path, vehicle: vehicle)
                if haul.vehicle == nil { haul.amount = min(ready, Self.homeBasketUnits) }
                dispatchSupply(good, from: source, to: portID, along: path, haul: haul, events: &events)
            }
        }
    }
}
