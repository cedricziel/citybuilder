import CityCore

/// What the callout of a port on another island says about bringing its goods
/// home. Spec: `platform-shells` / Bring home from a port, A port shows and
/// stops its home route, A port leads past what stands in the way.
struct PortHomeSection: Equatable {
    /// Whether the section offers anything to tap.
    var hasButtons: Bool {
        voyage != nil || showMe != nil || main != nil
    }

    /// A good that can sail.
    struct Choice: Equatable, Identifiable {
        let good: Good
        let title: String
        let waiting: String
        /// The entry under "Other goods".
        let menuTitle: String
        let spoken: String

        var id: Good {
            good
        }
    }

    /// What sails from this port already.
    struct Voyage: Equatable {
        let good: Good
        let title: String
        let detail: String
        let route: RouteID
        /// Stop was tapped and its order waits, as it does while the game is paused.
        let isStopping: Bool
        let stopSpoken: String
    }

    /// The way to a missing port or shipyard, or to the shipyard the player has.
    struct ShowMe: Equatable {
        let kind: BuildingKind
        let site: TileCoordinate
        let title: String
        /// A building stands at `site`, so its card opens there.
        let isBuilt: Bool
    }

    /// "Kelpwall, your island".
    let place: String
    /// "Bring home to Ashford", above the first route's button.
    let heading: String?
    let voyage: Voyage?
    /// What stands in the way of the first route.
    let message: String?
    let main: Choice?
    let others: [Choice]
    let showMe: ShowMe?
}

extension PortHomeSection {
    /// Nil for a port that cannot bring goods home: one at home, a rival's or
    /// one still being built. `site` is where "Show me" leads, nil when no
    /// place is free or the building is not researched.
    static func make(offer: HomeOffer, port: Building, site: TileCoordinate?, world: World) -> PortHomeSection? {
        guard let homeID = offer.home else { return nil }
        let home = islandName(homeID, in: world)
        let island = Self.island(of: port, in: world).map { islandName($0, in: world) } ?? ""
        let voyage = offer.voyage.flatMap { voyage(of: $0, to: home, in: world) }
        let yard = shipyard(past: offer.obstacle, in: world)
        // Goods are offered only when a ship can take them.
        let choices = offer.obstacle == nil
            ? offer.goods.map { choice($0, home: home, joins: voyage != nil) }
            : []
        return PortHomeSection(
            place: GameText.string("home.place", island),
            heading: voyage == nil && !choices.isEmpty ? GameText.string("home.heading", home) : nil,
            voyage: voyage,
            message: offer.obstacle.map { message(for: $0, home: home, busy: offer.busy, yard: yard, in: world) },
            main: choices.first,
            others: Array(choices.dropFirst()),
            showMe: showMe(past: offer.obstacle, site: site, yard: yard)
        )
    }

    /// A port's anchor can be in the sea, so the first tile ashore names the island.
    static func island(of port: Building, in world: World) -> IslandID? {
        port.footprint.tiles(anchor: port.anchor).lazy.compactMap { world.islandID(at: $0) }.first
    }

    static func islandName(_ id: IslandID, in world: World) -> String {
        GameText.townName(world.islands.first { $0.id == id }?.name ?? "")
    }

    /// The building that gets the player past `obstacle`, if one does.
    static func missingBuilding(for obstacle: HomeOffer.Obstacle?) -> BuildingKind? {
        switch obstacle {
        case .noHomePort: .port
        case .noShip, .noFreeShip: .shipyard
        case .noSeaPath, nil: nil
        }
    }

    /// The player's shipyard that gets them past `obstacle`. Asked on every
    /// read, not cached with the offer: an order changes what it says.
    static func shipyard(past obstacle: HomeOffer.Obstacle?, in world: World) -> Building? {
        missingBuilding(for: obstacle) == .shipyard ? world.calloutShipyard() : nil
    }

    /// "Hops sail to Ashford", or "Wood sails to Ashford".
    static func sails(_ goods: [Good], to home: String) -> String {
        let key = goods.count > 1 || goods.first?.takesPluralVerb == true ? "home.sails.many" : "home.sails.one"
        return GameText.string(key, list(goods).capitalizedFirst, home)
    }

    /// "40 hops, 20 planks"; nil when nothing is on board.
    static func cargo(of ship: Ship) -> String? {
        let aboard = Good.allCases.compactMap { good in
            ship.cargo[good].flatMap { $0 > 0 ? amount($0, good) : nil }
        }
        return aboard.isEmpty ? nil : aboard.joined(separator: ", ")
    }

    /// "40 hops", in a sentence.
    static func amount(_ count: Int, _ good: Good, in language: Language = .current) -> String {
        let name = GameText.inSentence(good.name(counting: count, in: language), in: language)
        return "\(GameText.number(count, in: language)) \(name)"
    }

    /// "hops", "hops and wood", "hops, wine and wood".
    static func list(_ goods: [Good]) -> String {
        let names = goods.map { GameText.inSentence($0.displayName) }
        guard names.count > 1, let last = names.last else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + GameText.string("list.and") + last
    }

    static func message(
        for obstacle: HomeOffer.Obstacle, home: String, busy: HomeOffer.Voyage?, yard: Building?, in world: World
    ) -> String {
        let ships: ShipLines = switch yard.map({ world.isShipOnOrder(at: $0.id) }) {
        case nil: .noYard
        case false?: .orderAtYard
        case true?: .onOrder
        }
        return switch obstacle {
        case .noHomePort: GameText.string("home.needsPort", home)
        case .noSeaPath: GameText.string("home.noSeaPath")
        case .noShip: GameText.string(ships.noShip)
        case .noFreeShip:
            if let busy {
                GameText.string(ships.busy, list(busy.goods), islandName(busy.island, in: world))
            } else {
                GameText.string(ships.allBusy)
            }
        }
    }

    private static func choice(_ item: HomeOffer.Item, home: String, joins: Bool) -> Choice {
        let good = GameText.inSentence(item.good.displayName)
        let title = GameText.string(joins ? "home.bringToo" : "home.bring", good)
        let waiting = GameText.string("home.waiting", item.waiting)
        return Choice(
            good: item.good,
            title: title,
            waiting: waiting,
            menuTitle: "\(item.good.displayName) · \(waiting)",
            spoken: GameText.string("a11y.homeBring", good, home, waiting)
        )
    }

    private static func voyage(of voyage: HomeOffer.Voyage, to home: String, in world: World) -> Voyage? {
        guard let first = voyage.goods.first, let ship = world.ships[voyage.ship] else { return nil }
        let fleet = world.ships.values.filter { $0.owner == .player }.map(\.id.raw).sorted()
        let number = (fleet.firstIndex(of: ship.id.raw) ?? 0) + 1
        let aboard = cargo(of: ship)
        return Voyage(
            good: first,
            title: sails(voyage.goods, to: home),
            detail: noRoom(for: ship, in: world)
                ?? aboard.map { GameText.string("home.ship", number, $0) }
                ?? GameText.string("home.shipEmpty", number),
            route: voyage.route,
            isStopping: world.pendingCommands.contains(.deleteRoute(id: voyage.route)),
            stopSpoken: GameText.string("a11y.homeStop", list(voyage.goods), home)
        )
    }

    /// Nil unless the ship lies in a port that has no room for what it brings.
    private static func noRoom(for ship: Ship, in world: World) -> String? {
        guard let stalled = world.stalledAction(of: ship), stalled.rival == nil,
              case let .unloadUpTo(good, _) = stalled.action,
              let waypoints = ship.routeID.flatMap({ world.routes[$0] })?.waypoints,
              case let .port(id) = waypoints[ship.waypointIdx % waypoints.count],
              let port = world.buildings[id], let island = island(of: port, in: world)
        else { return nil }
        return ShipsWords.noRoom(for: good, on: islandName(island, in: world))
    }

    private static func showMe(past obstacle: HomeOffer.Obstacle?, site: TileCoordinate?, yard: Building?) -> ShowMe? {
        if let yard {
            return ShowMe(kind: .shipyard, site: yard.anchor, title: GameText.string("home.showYard"), isBuilt: true)
        }
        guard let kind = missingBuilding(for: obstacle), let site else { return nil }
        let key = kind == .port ? "home.showMe" : "home.showShipyard"
        return ShowMe(kind: kind, site: site, title: GameText.string(key), isBuilt: false)
    }
}

/// The texts for a port without a free ship, by what the player's shipyard can do.
private struct ShipLines {
    let noShip: String
    let busy: String
    let allBusy: String

    static let noYard = ShipLines(noShip: "home.noShip", busy: "home.busy", allBusy: "home.allBusy")
    static let orderAtYard = ShipLines(noShip: "home.noShip.yard", busy: "home.busy.yard", allBusy: "home.allBusy.yard")
    static let onOrder = ShipLines(
        noShip: "home.noShip.ordered", busy: "home.busy.ordered", allBusy: "home.allBusy.ordered"
    )
}
