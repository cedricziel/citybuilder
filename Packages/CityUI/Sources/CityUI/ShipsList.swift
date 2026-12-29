import CityCore

/// What "Ships & islands" lists, as plain values. Spec: `platform-shells` /
/// Ships and islands, Routes button and route list.
struct ShipsList: Equatable {
    /// The open wish for the culture's luxury.
    struct Wish: Equatable {
        /// Where its crop grows.
        let islandID: IslandID
        let good: Good
        let title: String
        let detail: String
        let spoken: String
    }

    /// An island of the player's, or a rival's.
    struct Place: Equatable, Identifiable {
        let id: IslandID
        let name: String
        let detail: String
        /// Nil for the player's.
        let rivalColour: RivalColour?
        let focus: TileCoordinate
    }

    /// A ship of the player's.
    struct Vessel: Equatable, Identifiable {
        let id: EntityID
        let title: String
        let detail: String
        let stop: Stop?
        /// On the settlers' ship.
        var recall: Recall?
    }

    /// "Call back", on the settlers' ship.
    struct Recall: Equatable {
        /// The order waits for its tick.
        let isSending: Bool
    }

    /// The island on offer, listed after the player's.
    struct Settling: Equatable {
        let island: IslandID
        let name: String
        let detail: String
        /// Nil when no ship can reach the island: its card says so.
        let price: String?
        /// The row at the top, while the town can pay.
        let readyTitle: String?
    }

    /// "Stop", on a ship of a home route.
    struct Stop: Equatable {
        let route: RouteID
        /// The order waits, as it does while the game is paused.
        let isStopping: Bool
        let spoken: String
    }

    var wish: Wish?
    var islands: [Place] = []
    var ships: [Vessel] = []
    var routes: [RouteListRow] = []
    var settling: Settling?

    /// The player's islands, which `islands` begins with.
    var ownIslands: [Place] {
        Array(islands.prefix { $0.rivalColour == nil })
    }
}

extension ShipsList {
    /// `routes` are the route list's rows. Looks at every building, so make it
    /// once a tick at most.
    static func make(world: World, routes: [RouteListRow]) -> ShipsList {
        let places = world.islandPlaces
        let errands = world.shipErrands
        let fleet = world.ships.values.filter { $0.owner == .player }.sorted { $0.id.raw < $1.id.raw }
        let home = places.first(where: \.isHome)?.islandID
        let ships = fleet.enumerated().compactMap { index, ship in
            errands[ship.id].map { vessel(ship, number: index + 1, errand: $0, home: home, in: world) }
        }
        // A home route that sails is its ship's row, which stops it.
        let sailing = Set(ships.compactMap(\.stop?.route).filter { world.routes[$0]?.state == .active })
        return ShipsList(
            wish: world.luxuryWish.map { wish(for: $0, in: world) },
            islands: places.map { place(for: $0, in: world) },
            ships: ships + [settlers(among: fleet, in: world)].compactMap(\.self),
            routes: routes.filter { !sailing.contains($0.id) },
            settling: settling(in: world)
        )
    }

    /// The settlers' ship is nobody's to route until it lands, so it is not among the fleet.
    private static func settlers(among fleet: [Ship], in world: World) -> Vessel? {
        guard let voyage = world.settlerVoyage, let index = fleet.firstIndex(where: { $0.id == voyage.shipID })
        else { return nil }
        return Vessel(
            id: voyage.shipID,
            title: GameText.string("ships.ship", index + 1),
            detail: GameText.string("settle.voyage.title", name(of: voyage.islandID, in: world)),
            stop: nil,
            recall: Recall(isSending: world.pendingCommands.contains(.recallSettlers))
        )
    }

    private static func settling(in world: World) -> Settling? {
        world.settlementOffer.map { offer in
            let island = name(of: offer.islandID, in: world)
            let isInReach = world.canSail(to: offer.islandID)
            return Settling(
                island: offer.islandID,
                name: island,
                detail: GameText.string("settle.list.detail"),
                price: isInReach ? HUDViewModel.formatMoney(offer.price) : nil,
                readyTitle: isInReach && world.economy.balance >= offer.price + offer.reserve
                    ? GameText.string("settle.list.ready", island) : nil
            )
        }
    }

    /// One name per island in the whole list: the rival town's, where there is one.
    private static func name(of island: IslandID, in world: World) -> String {
        world.rivals.first { $0.islandID == island }?.displayName ?? PortHomeSection.islandName(island, in: world)
    }

    private static func wish(for wish: LuxuryWish, in world: World) -> Wish {
        let island = name(of: wish.islandID, in: world)
        return Wish(
            islandID: wish.islandID,
            good: wish.chain.good,
            title: ShipsWords.wishTitle(world.culture),
            detail: ShipsWords.wishDetail(world.culture, island: island),
            spoken: GameText.string("sailing.question.show", island)
        )
    }

    private static func place(for place: IslandPlace, in world: World) -> Place {
        let rival = world.rivals.first { $0.id == place.owner.rivalID }
        var detail: String
        if rival != nil {
            detail = GameText.string("ships.island.rival")
        } else {
            let residents = GameText.string("count.resident", place.residents)
            detail = place.isHome
                ? GameText.string("ships.island.home", residents)
                : place.residents > 0 ? residents : GameText.string("ships.island.yours")
            if place.growsLuxury { detail += " · " + ShipsWords.cropNote(world.culture) }
        }
        return Place(
            id: place.islandID,
            name: name(of: place.islandID, in: world),
            detail: detail,
            rivalColour: rival?.colour,
            focus: place.focus
        )
    }

    private static func vessel(_ ship: Ship, number: Int, errand: ShipErrand, home: IslandID?, in world: World) -> Vessel {
        let title = GameText.string("ships.ship", number)
        let cargo = PortHomeSection.cargo(of: ship)
        let detail: String
        var route: RouteID?
        switch errand {
        case let .atAnchor(missing):
            let names = missing.map { name(of: $0, in: world) }
            detail = switch names.count {
            case 0: GameText.string("ships.atAnchor")
            case 1: GameText.string("ships.atAnchor.one", names[0])
            default: GameText.string("ships.atAnchor.two", names[0], names[1])
            }
        case let .inPort(island, sailed):
            route = sailed
            let port = name(of: island, in: world)
            detail = world.stalledAction(of: ship).map { waiting(at: $0.action, rival: $0.rival, ship: ship, port: port) }
                ?? cargo.map { GameText.string("ships.inPort", $0, port) }
                ?? GameText.string("ships.inPort.empty", port)
        case let .sailing(from, to, sailed):
            route = sailed
            let target = name(of: to, in: world)
            // `from` is nil when the ship brings nothing it loads there.
            detail = if let cargo, let from, from != to {
                GameText.string("ships.sailing", cargo, name(of: from, in: world), target)
            } else if let cargo {
                GameText.string("ships.toward", cargo, target)
            } else {
                GameText.string("ships.toward.empty", target)
            }
        case .turningBack:
            detail = GameText.string("ships.turningBack")
        }
        let sailed = route.flatMap { world.routes[$0] }
        return Vessel(
            id: ship.id,
            title: title,
            detail: sailed?.state == .paused ? "\(GameText.string("routes.paused")) · \(detail)" : detail,
            stop: sailed.flatMap { stop(for: $0, ship: title, home: home, in: world) }
        )
    }

    /// Why a ship stays in port.
    private static func waiting(at action: ManifestAction, rival: RivalID?, ship: Ship, port: String) -> String {
        switch action {
        case .loadUpTo where ship.freeSpace == 0:
            GameText.string("ships.waiting.shipFull")
        case let .loadUpTo(good, _):
            GameText.string("ships.waiting.for", InspectorViewModel.goodName(good))
        case let .unloadUpTo(good, _) where rival != nil:
            GameText.string("ships.waiting.noBuyer", InspectorViewModel.goodName(good))
        case let .unloadUpTo(good, _):
            ShipsWords.noRoom(for: good, on: port)
        }
    }

    private static func stop(for route: Route, ship: String, home: IslandID?, in world: World) -> Stop? {
        guard route.isHomeRoute, let home, case let .port(start)? = route.waypoints.first else { return nil }
        // A route nobody edited loads with `loadUpTo` only.
        let loaded = (route.manifest[start] ?? []).compactMap { action in
            if case let .loadUpTo(good, _) = action { good } else { nil }
        }
        let goods = PortHomeSection.list(loaded)
        let spoken = GameText.string("a11y.homeStop", goods, name(of: home, in: world))
        return Stop(
            route: route.id,
            isStopping: world.pendingCommands.contains(.deleteRoute(id: route.id)),
            // VoiceOver reads the button by itself, so it names the ship.
            spoken: "\(ship): \(spoken)"
        )
    }
}
