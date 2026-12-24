@testable import CityCore
@testable import CityUI

extension PortTown {
    var ship: EntityID {
        EntityID(raw: 9000)
    }

    /// Opens "Ships & islands" and reads it.
    func openList() -> ShipsList {
        session.isRoutesPresented = false
        session.isRoutesPresented = true
        return session.shipsList ?? ShipsList()
    }

    /// Puts the ship on a route from the colony port to the home port, or to `end`.
    @discardableResult
    func sail(
        _ state: ShipState = .sailing, next: Int = 1, to end: EntityID? = nil, isHome: Bool = true, cargo: [Good: Int] = [:]
    ) -> RouteID {
        let start = colonyPort, end = end ?? id(at: Self.homePortSpot)
        let route = EntityID(raw: session.world.nextEntityRaw)
        session.world.nextEntityRaw &+= 1
        session.world.routes[route] = Route(
            id: route,
            waypoints: [.port(id: start), .port(id: end)],
            manifest: [start: [.loadUpTo(good: .hops, qty: 40)], end: [.unloadUpTo(good: .hops, qty: 40)]],
            speed: ShipClass.default.baseSpeed,
            state: .active,
            isHomeRoute: isHome
        )
        session.world.ships[ship]?.routeID = route
        session.world.ships[ship]?.state = state
        session.world.ships[ship]?.waypointIdx = next
        session.world.ships[ship]?.cargo = cargo
        return route
    }

    /// The colony's island becomes a rival's, with a town center of its own.
    func settleRival(on anchor: TileCoordinate = TileCoordinate(x: 3, y: 3)) {
        let island = colonyIsland
        let center = inject(.townCenter, at: anchor)
        session.world.buildings[center]?.owner = .rival(1)
        session.world.rivals = [RivalTown(
            id: 1, name: "Ravenmoor", islandID: island, culture: .mediterranean, colour: .crimson,
            age: session.world.age, treasury: 100, townCenterID: center, ai: RivalAIState()
        )]
    }
}
