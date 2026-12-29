import CityCore

/// A parchment banner's 20 seconds of play, counted in timer firings.
struct BannerCountdown: Equatable {
    static let lifetime = 200

    private var left = lifetime

    mutating func restart() {
        left = Self.lifetime
    }

    /// One firing of play; true once the time is up.
    mutating func fire() -> Bool {
        left -= 1
        return left <= 0
    }
}

/// The question, the thanks, the idle ship, the route without one and the winter
/// ahead, told once each, a building that stands idle without a road, and hunger,
/// told once a shortage.
struct SailingNote: Equatable {
    enum Kind: Equatable {
        /// A house asked; the crop grows on the island.
        case question(IslandID, name: String)
        case thanks(EntityID)
        case idleShip
        /// The route the planner just committed has no ship.
        case routeNeedsShip(RouteID)
        /// A family fell back for want of the luxury.
        case lostLuxury(ShortageNote.Action)
        /// The food won't last the winter on that island.
        case winter(IslandID)
        case idleBuilding(EntityID, BuildingKind)
        /// People are leaving this house for lack of food.
        case hunger(EntityID)
    }

    let kind: Kind
    let title: String
    let text: String

    /// "Not now"; only the question has a second button.
    var dismiss: String? {
        if case .question = kind { GameText.string("sailing.question.notNow") } else { nil }
    }

    var action: String {
        switch kind {
        case let .question(_, name): GameText.string("sailing.question.show", name)
        case .thanks: GameText.string("sailing.thanks.button")
        case .idleShip, .routeNeedsShip: GameText.string("sailing.idle.button")
        case let .lostLuxury(action): action.title
        case .winter: GameText.string("note.winter.button")
        case .idleBuilding, .hunger: GameText.string("roadGap.show")
        }
    }

    /// A cross closes it.
    var hasCross: Bool {
        switch kind {
        case .lostLuxury, .winter, .idleBuilding, .hunger: true
        default: false
        }
    }

    /// The main button is green where another control dismisses the note.
    var isActionPrimary: Bool {
        dismiss != nil || hasCross
    }
}

/// A moment CityCore reported. Its note is written when it shows.
enum SailingMoment: Equatable {
    case question
    case thanks(house: EntityID, from: IslandID)
    case idleShip(EntityID)
    case routeNeedsShip(RouteID)
    case lostLuxury(house: EntityID)
    case winter
    case idleBuilding(EntityID)
    case hunger(house: EntityID)
}

/// The planner's Commit, until the route exists.
struct CommittedRoute {
    let stops: [Waypoint]
    let routesBefore: Set<RouteID>
}

/// The notes still to be told. View state only: CityCore decides when each
/// moment happens, and whether it still holds.
struct SailingNotes {
    /// The first of them is next.
    var waiting: [SailingMoment] = []
    /// The first one's note, once written.
    var shown: SailingNote?
    /// The time it has left.
    var countdown = BannerCountdown()
    var committed: CommittedRoute?
    /// The tick a resident last left hungry; a season without ends the shortage.
    var lastHungryLeaving: UInt64?
    /// The layout folds the guide into a capsule: opened, its card takes a note's room.
    var guideFolds = false
    /// The opened guide card holds a note back.
    var isHeldByGuide = false
}

/// Spec: `platform-shells` / A house asks for the luxury, The first luxury
/// after sailing, A ship that waits too long, The game says why a family moved
/// back down, A planned route without a ship says so, A note warns of a hungry winter,
/// Hunger is told once a shortage.
extension GameSession {
    /// The written note, while nothing else has the player's attention.
    var shownNote: SailingNote? {
        isNoteCovered ? nil : notes.shown
    }

    private var isNoteCovered: Bool {
        // On a narrow screen the order board is a sheet. A lost town has nothing left to act on.
        isGameOver || homeRoutes.banner != nil || phonePanel != .none || routeAuthoring != nil || isCovered
            || showsPhonePanels && isOrdersPresented || isGuideCardOpen
    }

    /// Where the guide folds into a capsule, its card is open. A wide screen's card stands aside.
    private var isGuideCardOpen: Bool {
        notes.guideFolds && hud.isFirstStepsExpanded && guideCard != nil
    }

    func noteSailingEvents(in events: [WorldEvent]) {
        for event in events {
            switch event {
            case .houseAskedForLuxury:
                notes.waiting.append(.question)
            case let .shipThankedForLuxury(house, from):
                notes.waiting.append(.thanks(house: house, from: from))
            case let .shipStillIdle(ship):
                notes.waiting.append(.idleShip(ship))
            case let .familyLostLuxury(house):
                notes.waiting.append(.lostLuxury(house: house))
            case let .residentLeftHungry(house):
                noteHunger(house)
            case .seasonChanged(.autumn):
                notes.waiting.removeAll { $0 == .winter }
                notes.waiting.append(.winter)
            default:
                continue
            }
        }
    }

    /// Puts the note about a route the planner committed ahead of the others,
    /// once the command has run. It speaks for an idle ship too.
    func noteCommittedRoute() {
        guard let committed = notes.committed,
              !world.pendingCommands.contains(where: { if case .createRoute = $0 { true } else { false } })
        else { return }
        notes.committed = nil
        let new = world.routes.values.filter { !committed.routesBefore.contains($0.id) && $0.waypoints == committed.stops }
        guard let route = new.map(\.id).max(by: { $0.raw < $1.raw }) else { return }
        notes.waiting.removeAll {
            switch $0 {
            case .idleShip, .routeNeedsShip: true
            default: false
            }
        }
        notes.waiting.insert(.routeNeedsShip(route), at: 0)
        notes.shown = nil
    }

    /// Writes the next note from what the last tick left, so it says nothing
    /// that the player has since put right.
    func presentSailingNote(in snapshot: WorldSnapshot) {
        // The route's note follows what the player does with the route.
        if case .routeNeedsShip = notes.shown?.kind, let moment = notes.waiting.first {
            guard let note = note(for: moment, in: snapshot) else { return closeNote() }
            notes.shown = note
        }
        guard notes.shown == nil, !isNoteCovered else { return }
        // A sailing note comes once a game, so it goes before an idle building.
        if case .idleBuilding = notes.waiting.first, notes.waiting.count > 1 { notes.waiting.append(notes.waiting.removeFirst()) }
        if notes.waiting.isEmpty, let idle = nameIdleBuilding() { notes.waiting.append(.idleBuilding(idle)) }
        while let moment = notes.waiting.first {
            if let note = note(for: moment, in: snapshot) {
                notes.shown = note
                notes.countdown.restart()
                return
            }
            notes.waiting.removeFirst()
        }
    }

    /// Nil once the moment has passed.
    private func note(for moment: SailingMoment, in snapshot: WorldSnapshot) -> SailingNote? {
        switch moment {
        case .question:
            guard let wish = world.luxuryWish, !world.shipsLuxuryHome else { return nil }
            let island = islandName(wish.islandID)
            return SailingNote(
                kind: .question(wish.islandID, name: island),
                title: SailingWords.questionTitle(world.culture),
                text: SailingWords.question(world.culture, island: island)
            )
        case let .thanks(house, from):
            return SailingNote(
                kind: .thanks(house),
                title: SailingWords.thanksTitle(world.culture),
                text: SailingWords.thanks(world.culture, island: islandName(from))
            )
        case let .idleShip(id):
            guard let colony = world.colonyIslandID, let ship = world.ships[id], ship.routeID == nil, ship.state == .idle
            else { return nil }
            return SailingNote(
                kind: .idleShip,
                title: GameText.string("sailing.idle.title"),
                text: SailingWords.idle(island: islandName(colony), stock: snapshot.islandSummaries[colony]?.stockpile ?? [:])
            )
        case let .routeNeedsShip(route):
            return routeNeedsShipNote(route)
        case let .lostLuxury(house):
            return lostLuxuryNote(house: house)
        case .winter:
            return winterNote()
        case let .idleBuilding(building):
            return idleNote(building, in: snapshot)
        case let .hunger(house):
            return hungerNote(house: house)
        }
    }

    /// Nil once the route has a ship or is gone.
    private func routeNeedsShipNote(_ route: RouteID) -> SailingNote? {
        guard world.routes[route] != nil, !world.ships.values.contains(where: { $0.routeID == route }) else { return nil }
        let hasFreeShip = world.ships.values.contains(where: RouteListViewModel.isIdle)
        return SailingNote(
            kind: .routeNeedsShip(route),
            title: GameText.string("sailing.routeNeedsShip.title"),
            text: GameText.string(hasFreeShip ? "sailing.routeNeedsShip.free" : "sailing.routeNeedsShip.none")
        )
    }

    /// Nil once a ship brings the luxury, or a store or the fallen house holds some again, as the
    /// text says there is none; nil too once that family has moved up again.
    /// Its button leads to the crop's island, else to the market.
    private func lostLuxuryNote(house: EntityID) -> SailingNote? {
        let family = world.populations[house]
        guard !world.shipsLuxuryHome, !world.storesHoldLuxury, family?.tier != .merchants,
              family?.stock(of: world.culture.luxury) ?? 0 == 0, let supply = world.luxurySupply,
              let action = ShortageNote.Action.island(of: supply, in: world)
              ?? .market(near: world.buildings[house], in: world)
        else { return nil }
        return SailingNote(
            kind: .lostLuxury(action),
            title: GameText.string("lostLuxury.title"),
            text: ShortageWords.banner(supply, culture: world.culture, island: islandName)
        )
    }

    /// One timer firing: a note keeps its full time until it can be read. A
    /// covered note is written again once it can.
    func ageSailingNote() {
        if isGuideCardOpen {
            // Written on a change only: every write redraws what shows the notes.
            let held = !notes.waiting.isEmpty
            if notes.isHeldByGuide != held { notes.isHeldByGuide = held }
        } else if notes.isHeldByGuide, !isNoteCovered {
            // The note returns as the card closes, in a paused game too.
            notes.isHeldByGuide = false
            return presentSailingNote(in: snapshot)
        }
        guard notes.shown != nil else { return }
        if isNoteCovered {
            notes.shown = nil
        } else if isBannerTimeRunning, notes.countdown.fire() {
            closeNote()
        }
    }

    /// "Not now".
    func dismissNote() {
        guard shownNote != nil else { return }
        closeNote()
    }

    /// The note's main button.
    func acceptNote(animated: Bool) {
        guard let note = shownNote else { return }
        closeNote()
        switch note.kind {
        case let .question(island, _):
            setSail(to: island, animated: animated)
        case let .thanks(house):
            guard let building = world.buildings[house] else { return }
            centerCamera(on: building, animated: animated)
        case .idleShip:
            isRoutesPresented = true
        case let .routeNeedsShip(route):
            routeToReveal = route
            isRoutesPresented = true
        case let .lostLuxury(action):
            follow(action, animated: animated)
        case let .winter(island):
            openFarmTray(on: island, animated: animated)
        case let .idleBuilding(building, _):
            guard let gap = wayToShow(to: building) else { return }
            openRoadGap(to: building, gap)
        case let .hunger(house):
            guard let building = world.buildings[house] else { return }
            selectAndCenter(building, animated: animated)
        }
    }

    /// The farm has to go where the hungry town is, wherever the map was left.
    private func openFarmTray(on island: IslandID, animated: Bool) {
        guard let town = world.islandPlaces.first(where: { $0.islandID == island }) else { return }
        openTray(at: .farm, over: town.focus, animated: animated)
    }

    private func closeNote() {
        notes.shown = nil
        notes.waiting.removeFirst()
    }
}
