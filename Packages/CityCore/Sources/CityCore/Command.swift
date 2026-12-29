import Foundation

/// A player- or system-issued command queued for application at the next tick
/// boundary. Per spec `simulation-core` ("Command applied at next tick") and
/// design D2.
///
/// Cases will grow over time. M1 only needs a non-empty placeholder so the
/// enum can compile and the queue can be exercised.
public enum Command: Codable, Equatable, Sendable {
    /// No-op command. Useful for testing the queue plumbing without other side
    /// effects. Removed once real commands exist for every behavior.
    case noop

    /// Mark a forest tile as harvested. Used by world-terrain to drive the
    /// "Forest tile can be cleared" scenario.
    case harvestForest(at: TileCoordinate)

    /// Place a building of the given kind at the given anchor tile.
    /// Validation runs at tick time via `World.canPlace`; rejected
    /// placements are dropped without effect. Buildings get a freshly
    /// allocated EntityID and are recorded in `occupiedTiles`.
    case place(BuildingKind, at: TileCoordinate)

    /// A rival AI placement, applied like `place` with the rival as
    /// owner and payer. Rejections are silent. Spec: `rival-towns` /
    /// Rival turns go through the command queue.
    case rivalPlace(RivalID, BuildingKind, at: TileCoordinate)

    /// Demolish the building anchored at the given tile (if any).
    case demolish(at: TileCoordinate)

    /// Put a decoration on each tile of the list, in its order. Spec:
    /// `decorations` / A row is one command.
    case decorate(DecorationKind, at: [TileCoordinate])

    /// Remove the top piece on each tile, or with `all` the paving below it
    /// too. Spec: `decorations` / Removing gives everything back.
    case clearDecorations(at: [TileCoordinate], all: Bool)

    /// Open a placement step: the player's placements after it are one
    /// undo. Never saved.
    case beginUndoStep

    /// Take the offered step back, if it is still `step`. Never saved.
    case undoPlacement(step: UInt32)

    /// Make `tech` the current research. Spec: `research` / Choosing
    /// research.
    case chooseResearch(Tech)

    // MARK: - sea-transport / Route lifecycle commands (M3)

    /// Create a new route. The command applies at the next tick
    /// boundary; if `validate(route:)` returns `.invalid` the command
    /// is dropped and no route is added.
    case createRoute(
        waypoints: [Waypoint],
        manifest: [PortID: [ManifestAction]],
        speed: Fixed
    )

    /// Replace an extant route's waypoints/manifest. Recomputes the
    /// `waypointIdx` of each assigned ship to the smallest-index
    /// waypoint in the new list that lies ahead along the new route,
    /// falling back to 0 when none qualifies.
    case editRoute(
        id: RouteID,
        waypoints: [Waypoint],
        manifest: [PortID: [ManifestAction]]
    )

    /// Remove a route. Every ship currently assigned to it transitions
    /// to `.returning`; the route is removed from world storage.
    case deleteRoute(id: RouteID)

    /// Assign an existing ship to an existing route.
    case assignShipToRoute(shipID: EntityID, routeID: RouteID)

    /// Clear the ship's route assignment. The ship transitions to
    /// `.idle` next tick.
    case unassignShip(shipID: EntityID)

    /// Pause or resume a route. Spec: `sea-transport` / Pausing a route.
    case setRoutePaused(id: RouteID, paused: Bool)

    /// Pay for a commission at a gallery. Spec: `age-signatures` /
    /// Gallery commissions inspire houses.
    case commission(EntityID)

    /// Order a ship at a shipyard, or cancel the order. Spec:
    /// `port-and-shipyard` / Ships are built to order.
    case orderShip(EntityID, Bool)

    /// Set or clear a caravanserai's export good. Spec:
    /// `culture-signatures` / The caravanserai exports a chosen good.
    case setExport(EntityID, Good?)

    /// Buy up to the quantity of a good into a player town center.
    /// Spec: `town-market` / Buying at the town center.
    case marketBuy(EntityID, Good, Int)

    /// Sell up to the quantity of a good from the town center's island.
    /// Spec: `town-market` / Selling at the town center.
    case marketSell(EntityID, Good, Int)

    /// A rival buys up to the quantity of a good into its town center.
    /// Spec: `rival-towns` / Rival market trades.
    case rivalMarketBuy(RivalID, Good, Int)

    /// A rival sells up to the quantity of a good from its goods buffers.
    /// Spec: `rival-towns` / Rival market trades.
    case rivalMarketSell(RivalID, Good, Int)

    /// Bring a good from a port on another island to the home port, with a
    /// free ship or the one that already sails home from there. Spec:
    /// `sea-transport` / Bring a good home.
    case bringHome(port: EntityID, good: Good)

    /// Takes a good off the port's home route again; the last one ends the
    /// route. Spec: `sea-transport` / Take a good off a home route.
    case leaveHomeGood(port: EntityID, good: Good)

    /// Switch the regular delivery of the luxury on or off. Spec:
    /// `town-market` / Regular delivery of the luxury.
    case setRegularDelivery(Bool)

    // MARK: - orders

    /// Take an offer on. Spec: `orders` / The player accepts, declines and
    /// abandons orders.
    case acceptOrder(OrderID)

    /// Turn an offer down; it costs nothing.
    case declineOrder(OrderID)

    /// Give up an accepted order that has nothing sent; it costs favour.
    case abandonOrder(OrderID)

    /// Send a crown order's goods from the stores to a town center.
    case dispatchOrder(OrderID)

    // MARK: - island-settlement

    /// Pay for the island on offer and send settlers to it.
    case settleIsland(IslandID)

    /// Call the settlers back before they land, for the full price.
    case recallSettlers
}
