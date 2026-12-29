import Foundation

// Per-tick ship integration + state machine + dock manifest execution.
// Spec: `sea-transport`, Requirements: Ship state machine, Per-tick
// ship integration, Dock timeout policy, Manifest actions.
//
// All arithmetic on the tick path uses `Fixed`; the SwiftLint
// `tick_float_ban` rule scopes to this directory and forbids
// `Float` / `Double` / `CGFloat` here.

public extension World {
    /// Arrival epsilon — a ship within this distance of its target
    /// waypoint counts as having arrived. `0.25` tile in `Fixed`.
    static let shipArrivalEpsilon = Fixed(raw: 1024)

    /// Default dock timeout — a docked ship that cannot make any
    /// progress on its current manifest action waits at most this
    /// many ticks before skipping the action. 3000 ticks = 5
    /// simulated minutes at 10 Hz.
    static let shipDockTimeout = 3000

    /// The manifest action a docked ship could not move a unit for on its
    /// last turn, and the rival whose port it lies in; nil while it works,
    /// sails or is held by a paused route.
    func stalledAction(of ship: Ship) -> (action: ManifestAction, rival: RivalID?)? {
        guard ship.state == .docked, ship.dockedTicksWaited > 0, let route = ship.routeID.flatMap({ routes[$0] }),
              route.state == .active, !route.waypoints.isEmpty,
              case let .port(port) = route.waypoints[ship.waypointIdx % route.waypoints.count]
        else { return nil }
        let actions = route.isHomeRoute ? homeDockActions(ship, on: route, portID: port) : route.manifest[port] ?? []
        guard actions.indices.contains(ship.dockedManifestIndex) else { return nil }
        return (actions[ship.dockedManifestIndex], buildings[port]?.owner.rivalID)
    }

    /// Per-tick ship system. Drives the four-state machine, ship
    /// integration, dock manifest execution, and the
    /// route-broken / returning transitions. Called once per tick
    /// after building advance and before economy.
    mutating func runShipSystem(events: inout [WorldEvent]) {
        // Snapshot ship IDs at the start of the tick so additions
        // mid-system (the ship-emission factory invoked elsewhere)
        // do not race with the iteration.
        let shipIDs = ships.keys.sorted { $0.raw < $1.raw }
        for shipID in shipIDs {
            guard var ship = ships[shipID] else { continue }
            tickShip(&ship, events: &events)
            ships[shipID] = ship
        }
    }

    private mutating func tickShip(_ ship: inout Ship, events: inout [WorldEvent]) {
        // A broken route sends a sailing ship home; a paused one holds
        // sailing and docked ships in place (spec `sea-transport` /
        // Pausing a route).
        if let routeID = ship.routeID {
            switch routes[routeID]?.state {
            case .broken? where ship.state == .sailing:
                ship.turnBack()
            case .paused? where ship.state == .sailing || ship.state == .docked:
                return
            default:
                break
            }
        }

        switch ship.state {
        case .idle:
            // No-op. The Assign command flips to .sailing.
            return
        case .sailing:
            tickShipSailing(&ship)
        case .docked:
            tickShipDocked(&ship, events: &events)
        case .returning:
            tickShipReturning(&ship)
        }
    }

    private mutating func tickShipSailing(_ ship: inout Ship) {
        guard let routeID = ship.routeID, let route = routes[routeID] else {
            // Settlers have no route, only the way they set out on.
            _ = followApproach(&ship, speed: ship.shipClass.baseSpeed)
            return
        }
        guard !route.waypoints.isEmpty else { return }
        let idx = ((ship.waypointIdx % route.waypoints.count) + route.waypoints.count)
            % route.waypoints.count
        let waypoint = route.waypoints[idx]
        let target = shipTargetPosition(for: waypoint)
        guard keepToWater(&ship, toward: target) else {
            ship.state = .idle
            ship.routeID = nil
            return
        }
        guard !followApproach(&ship, speed: route.speed) else { return }
        moveShip(&ship, toward: target, speed: route.speed)
        // A home route hugs the coast: a turn before the stop would cut a corner.
        let reach = route.isHomeRoute ? Fixed.zero : Self.shipArrivalEpsilon
        if ship.position.distance(to: target) <= reach {
            // Arrived at the waypoint.
            if case .port = waypoint {
                ship.state = .docked
                ship.dockedManifestIndex = 0
                ship.dockedTicksWaited = 0
            } else {
                ship.waypointIdx = (idx + 1) % route.waypoints.count
            }
        }
    }

    private mutating func tickShipDocked(_ ship: inout Ship, events: inout [WorldEvent]) {
        guard let routeID = ship.routeID, let route = routes[routeID] else {
            // Route disappeared mid-dock — flip to returning.
            ship.state = .returning
            return
        }
        guard !route.waypoints.isEmpty else { return }
        let idx = ((ship.waypointIdx % route.waypoints.count) + route.waypoints.count)
            % route.waypoints.count
        guard case let .port(portID) = route.waypoints[idx] else {
            // Should not happen — sailing only docks on .port waypoints.
            ship.state = .sailing
            return
        }
        if route.isHomeRoute {
            tickDockOnHomeRoute(&ship, route: route, stop: idx, portID: portID, events: &events)
            return
        }
        let actions = route.manifest[portID] ?? []
        // Drain the manifest until either it's exhausted or the current
        // action stalls. The same-docking-turn rule (spec scenario
        // "manifest actions execute in declared order") means an
        // unload that frees capacity lets a subsequent load proceed
        // without waiting another tick.
        while ship.dockedManifestIndex < actions.count {
            var progressed = true
            if let action = due(actions[ship.dockedManifestIndex], stop: idx, on: route, ship: ship) {
                progressed = applyManifestAction(action, ship: &ship, portID: portID, events: &events)
            }
            if progressed {
                ship.dockedManifestIndex &+= 1
                ship.dockedTicksWaited = 0
            } else {
                ship.dockedTicksWaited &+= 1
                if ship.dockedTicksWaited >= Self.shipDockTimeout {
                    ship.dockedManifestIndex &+= 1
                    ship.dockedTicksWaited = 0
                }
                break
            }
        }
        if ship.dockedManifestIndex >= actions.count {
            // Manifest exhausted (or never existed) — sail to next.
            ship.state = .sailing
            ship.waypointIdx = (idx + 1) % route.waypoints.count
            ship.dockedManifestIndex = 0
            ship.dockedTicksWaited = 0
        }
    }

    private mutating func tickShipReturning(_ ship: inout Ship) {
        guard !followApproach(&ship, speed: ship.shipClass.baseSpeed) else { return }
        // The nearest port that water leads to (by Fixed distance).
        // Tie-break by EntityID for determinism. Ports are the only valid
        // drop-off.
        let ports = buildings.values.filter { $0.kind == .port }
            .map { (id: $0.id.raw, position: portShipPosition($0)) }
            .map { (key: (ship.position.distance(to: $0.position).raw, $0.id), position: $0.position) }
            .sorted { $0.key < $1.key }
        guard let target = ports.first(where: { keepToWater(&ship, toward: $0.position) })?.position else {
            // No port remains, or no water leads to one: idle in place.
            ship.state = .idle
            ship.routeID = nil
            return
        }
        guard !followApproach(&ship, speed: ship.shipClass.baseSpeed) else { return }
        moveShip(&ship, toward: target, speed: ship.shipClass.baseSpeed)
        if ship.position.distance(to: target) <= Self.shipArrivalEpsilon {
            ship.state = .idle
            ship.routeID = nil
            ship.dockedManifestIndex = 0
            ship.dockedTicksWaited = 0
        }
    }

    // MARK: - Integration helpers

    /// Gives a ship whose straight line to `target` crosses land the stops
    /// of a way around it. False when no water leads there.
    private func keepToWater(_ ship: inout Ship, toward target: Fixed2D) -> Bool {
        guard ship.approach.isEmpty else { return true }
        guard let course = course(from: ship.position, to: target) else { return false }
        ship.approach = course
        return true
    }

    /// Moves the ship toward the next stop of its approach. False when it
    /// has none.
    private func followApproach(_ ship: inout Ship, speed: Fixed) -> Bool {
        guard let stop = ship.approach.first else { return false }
        moveShip(&ship, toward: Fixed2D(stop), speed: speed)
        if ship.position == Fixed2D(stop) { ship.approach.removeFirst() }
        return true
    }

    /// Advance `ship.position` toward `target` by at most `speed` (in
    /// Fixed tiles-per-tick). Snaps to the target if the remaining
    /// distance is ≤ speed. Updates `ship.heading` via `Fixed.atan2`.
    private func moveShip(_ ship: inout Ship, toward target: Fixed2D, speed: Fixed) {
        let delta = target - ship.position
        let distance = ship.position.distance(to: target)
        if distance.raw == 0 { return }
        // Heading first so an arrived-this-tick ship still reflects
        // the direction it was traveling.
        ship.heading = Fixed.atan2(delta.y, delta.x)
        if speed.raw >= distance.raw {
            ship.position = target
            return
        }
        // step = (delta / distance) * speed, in raw Int64 to avoid
        // intermediate overflow.
        let dRaw = Int64(distance.raw)
        let stepX = Int64(speed.raw) * Int64(delta.x.raw) / dRaw
        let stepY = Int64(speed.raw) * Int64(delta.y.raw) / dRaw
        ship.position = Fixed2D(
            x: Fixed(raw: ship.position.x.raw &+ Int32(truncatingIfNeeded: stepX)),
            y: Fixed(raw: ship.position.y.raw &+ Int32(truncatingIfNeeded: stepY))
        )
    }

    /// Target position a ship should integrate toward for a given
    /// waypoint. For `.sea` it's the literal position; for `.port`
    /// it's the port's `shipAnchor` water tile (or the building
    /// anchor if no anchor was recorded — pre-M4 stand-in saves).
    func shipTargetPosition(for waypoint: Waypoint) -> Fixed2D {
        switch waypoint {
        case let .sea(pos):
            return pos
        case let .port(id):
            return portShipPosition(forID: id)
        }
    }

    /// Convenience: ship-position for a given port building.
    private func portShipPosition(_ building: Building) -> Fixed2D {
        if let anchor = building.shipAnchor {
            return Fixed2D(x: Fixed(Int32(anchor.x)), y: Fixed(Int32(anchor.y)))
        }
        return Fixed2D(x: Fixed(Int32(building.anchor.x)), y: Fixed(Int32(building.anchor.y)))
    }

    private func portShipPosition(forID id: EntityID) -> Fixed2D {
        guard let building = buildings[id] else { return .zero }
        return portShipPosition(building)
    }

    // MARK: - Manifest execution

    /// `action`, the ship's current one, as it runs now; nil when there is
    /// nothing to do. A load fills the ship up to what the route wants on
    /// board, so it asks only for what is missing. An unload of a good the
    /// ship has none of has nothing to wait for. Spec: `sea-transport` /
    /// Manifest actions.
    private func due(_ action: ManifestAction, stop: Int, on route: Route, ship: Ship) -> ManifestAction? {
        switch action {
        case let .loadUpTo(good, _):
            let missing = wanted(good, stop: stop, on: route, at: ship.dockedManifestIndex) - (ship.cargo[good] ?? 0)
            return missing > 0 ? .loadUpTo(good: good, qty: missing) : nil
        case let .unloadUpTo(good, _):
            return ship.cargo[good] == nil ? nil : action
        }
    }

    /// The units of `good` the route's loads ask for since its last unload
    /// of it, up to and including action `index` at `stop`. A route that
    /// never unloads it counts from its first stop.
    private func wanted(_ good: Good, stop: Int, on route: Route, at index: Int) -> Int {
        let stops = route.waypoints.map { waypoint -> [ManifestAction] in
            guard case let .port(id) = waypoint else { return [] }
            return route.manifest[id] ?? []
        }
        let before = stops[..<stop].joined() + stops[stop].prefix(index + 1)
        let lap = stops[stop].dropFirst(index + 1) + stops[(stop + 1)...].joined()
        let isUnload = { (action: ManifestAction) in
            if case .unloadUpTo(good, _) = action { true } else { false }
        }
        let since = (lap + before).contains(where: isUnload) ? Array(lap + before) : Array(before)
        return since.reversed().prefix { !isUnload($0) }.reduce(0) { sum, action in
            if case .loadUpTo(good, let qty) = action { sum + qty } else { sum }
        }
    }

    /// Apply one manifest action and return `true` if any cargo
    /// transfer occurred (so the caller advances to the next
    /// action). Returns `false` when the port's stock/free-capacity
    /// prevents any progress (the caller stalls or times out). At a
    /// rival's port the action is a trade (spec `rival-trade`).
    internal mutating func applyManifestAction(
        _ action: ManifestAction,
        ship: inout Ship,
        portID: EntityID,
        events: inout [WorldEvent]
    ) -> Bool {
        if let rivalID = buildings[portID]?.owner.rivalID {
            return applyTrade(action, ship: &ship, rival: rivalID, events: &events)
        }
        guard var portStockpile = stockpiles[portID] else { return false }
        defer { stockpiles[portID] = portStockpile }
        switch action {
        case let .loadUpTo(good, qty):
            let portStock = portStockpile.quantity(of: good)
            let amount = min(qty, portStock, ship.freeSpace)
            if amount <= 0 { return false }
            let withdrawn = portStockpile.withdraw(good, amount: amount)
            ship.cargo[good, default: 0] += withdrawn
            return withdrawn > 0
        case let .unloadUpTo(good, qty):
            let shipStock = ship.cargo[good] ?? 0
            let amount = min(qty, shipStock, portStockpile.room(for: good))
            if amount <= 0 { return false }
            let deposited = portStockpile.deposit(good, amount: amount)
            if let port = buildings[portID] {
                recordLanding(good, deposited, ship: ship, port: port)
            }
            ship.cargo[good] = shipStock - deposited
            if ship.cargo[good] == 0 { ship.cargo.removeValue(forKey: good) }
            return deposited > 0
        }
    }
}
