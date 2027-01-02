import CityCore
import Foundation
import QuartzCore

/// Spec: `platform-shells` / Ships and islands.
extension GameSession {
    /// Reads the list again while it is open; the queries behind it look at
    /// every building, so a tick asks once and a closed list not at all. A
    /// closed list keeps its rows, which the sheet shows while it slides away.
    func refreshShipsList() {
        guard isRoutesPresented else { return }
        routeList.snapshot = snapshot
        if let ports = RoutePort.renamed(routeList.ports, in: world) { routeList.ports = ports }
        let list = ShipsList.make(world: world, routes: routeList.rows)
        if list != shipsList { shipsList = list }
    }

    /// The wish's "Show me", the same as the question's.
    func showWish(_ wish: ShipsList.Wish, animated: Bool) {
        isRoutesPresented = false
        setSail(to: wish.islandID, animated: animated)
    }

    func showIsland(_ place: ShipsList.Place, animated: Bool) {
        isRoutesPresented = false
        selectedTile = nil
        centerCamera(onX: Double(place.focus.x), y: Double(place.focus.y), animated: animated)
    }

    func followFromList(_ ship: EntityID, now: TimeInterval = CACurrentMediaTime()) {
        isRoutesPresented = false
        selectedTile = nil
        follow(ship, now: now)
    }

    /// The list stays open and shows that the order waits.
    func stopFromList(_ route: RouteID) {
        stopHomeRoute(route)
        refreshShipsList()
    }

    func planRoute() {
        isRoutesPresented = false
        isOrdersPresented = false
        beginRouteAuthoring()
    }

    /// What an order card's ship words do: where they ask for a route, lead to planning it.
    func routePlanner(for card: OrdersBoardModel.Card) -> (() -> Void)? {
        guard card.needsRoute, showsRoutesButton, !isGameOver else { return nil }
        return { [weak self] in self?.planRoute() }
    }
}
