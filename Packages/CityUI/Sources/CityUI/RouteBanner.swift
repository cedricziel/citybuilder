import CityCore

/// What the player is told after tapping a good: on its way, or why not.
/// Spec: `platform-shells` / A new home route is announced.
struct RouteBanner: Equatable {
    let title: String
    let text: String
    /// Takes back what the tap did; nil when it did nothing.
    let undo: Command?
    /// The ship "Follow ship" goes after.
    let ship: EntityID?

    static func title(good: Good) -> String {
        let key = good.takesPluralVerb ? "routeBanner.title.many" : "routeBanner.title.one"
        return GameText.string(key, GameText.inSentence(good.displayName).capitalizedFirst)
    }

    /// `ticks` is the time to the first load at 1×, nil when unknown.
    static func arrivalText(good: Good, from: String, to: String, ticks: Int?) -> String {
        let carries = GameText.string("routeBanner.text", GameText.inSentence(good.displayName), from, to)
        let arrives = ticks.map {
            GameText.string("routeBanner.eta", GameText.string("count.second", max(1, ($0 + 5) / 10)))
        }
        return [carries, arrives, GameText.string("routeBanner.stopHint")].compactMap(\.self).joined(separator: " ")
    }

    /// Reads the world after the order's command ran.
    static func answer(to order: HomeRouteState.Pending, in world: World) -> RouteBanner {
        let offer = world.homeOffer(from: order.port)
        let home = offer.home.map { PortHomeSection.islandName($0, in: world) }
        if let home, let voyage = offer.voyage, voyage.goods.contains(order.good) {
            return RouteBanner(
                title: title(good: order.good),
                text: arrivalText(
                    good: order.good, from: PortHomeSection.islandName(voyage.island, in: world), to: home,
                    ticks: world.ticksToNextLanding(on: voyage.route)
                ),
                undo: order.joins ? .leaveHomeGood(port: order.port, good: order.good) : .deleteRoute(id: voyage.route),
                ship: voyage.ship
            )
        }
        let reason = home.flatMap { home in
            offer.obstacle.map { obstacle in
                let yard = PortHomeSection.shipyard(past: obstacle, in: world)
                return PortHomeSection.message(for: obstacle, home: home, busy: offer.busy, yard: yard, in: world)
            }
        }
        return RouteBanner(
            title: GameText.string("routeBanner.failed.title"),
            text: reason ?? GameText.string("routeBanner.failed.gone", GameText.inSentence(order.good.displayName)),
            undo: nil,
            ship: nil
        )
    }
}
