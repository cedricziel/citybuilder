import CityCore

/// What an order that goes by ship says about the player's own. Spec: `platform-shells` / An
/// accepted order by ship says what to do.
enum OrderShipWords {
    /// An offer keeps the room of its own line and of the longest an accepted order says, so
    /// accepting it moves no card.
    struct Room: Equatable {
        let offerStatus: String
        let note: String
    }

    /// The season an offer ends with, as a sentence names it.
    static func lastOfferSeason(_ order: Order, in world: World) -> String {
        let season = world.calendar.date(atTick: order.offerEndsTick &- 1).season
        return GameText.inSentence(GameText.string(season.nameKey))
    }

    static func offerStatus(_ order: Order, to town: String, in world: World) -> String {
        GameText.string("orders.offerEnds.byShip", town, lastOfferSeason(order, in: world))
    }

    static func room(_ order: Order, to town: String, in world: World) -> Room {
        // The plural is the longer of the two "busy" lines in every language shipped.
        Room(
            offerStatus: offerStatus(order, to: town, in: world),
            note: plan(order, to: town) + " " + GameText.string("orders.shipsBusy")
        )
    }

    /// Whether no route of the player's brings the good there yet.
    static func needsRoute(_ order: Order, rival: RivalID, in world: World) -> Bool {
        !world.hasRoute(landing: order.good, at: rival)
    }

    /// That a route brings the good there, or how to plan one, and that no ship is free for it.
    static func note(_ order: Order, rival: RivalID, to town: String, in world: World) -> String {
        if world.hasRoute(landing: order.good, at: rival) {
            return GameText.string("orders.routeSet", GameText.inSentence(order.good.displayName), town)
        }
        let ships = world.fleet.values
        guard !ships.isEmpty, ships.allSatisfy({ $0.routeID != nil }) else { return plan(order, to: town) }
        return plan(order, to: town) + " " + GameText.string(ships.count == 1 ? "orders.shipBusy" : "orders.shipsBusy")
    }

    private static func plan(_ order: Order, to town: String) -> String {
        GameText.string("orders.planRoute", GameText.inSentence(order.good.displayName), town)
    }
}

private extension World {
    /// Whether a ship of the player's sails a route that unloads `good` at a port of `rival`.
    func hasRoute(landing good: Good, at rival: RivalID) -> Bool {
        ships.values.contains { ship in
            guard ship.owner == .player, let route = ship.routeID.flatMap({ routes[$0] }), !route.state.isBroken
            else { return false }
            return route.manifest.contains { port, actions in
                buildings[port]?.owner == .rival(rival) && actions.contains {
                    if case .unloadUpTo(good, _) = $0 { true } else { false }
                }
            }
        }
    }
}
