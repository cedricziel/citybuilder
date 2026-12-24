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

/// The question, the thanks and the idle ship, told once each.
struct SailingNote: Equatable {
    enum Kind: Equatable {
        /// A house asked; the crop grows on the island.
        case question(IslandID, name: String)
        case thanks(EntityID)
        case idleShip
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
        case .idleShip: GameText.string("sailing.idle.button")
        }
    }
}

/// A moment CityCore reported. Its note is written when it shows.
enum SailingMoment: Equatable {
    case question
    case thanks(house: EntityID, from: IslandID)
    case idleShip(EntityID)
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
}

/// Spec: `platform-shells` / A house asks for the luxury, The first merchants
/// after sailing, A ship that waits too long.
extension GameSession {
    /// The written note, while nothing else has the player's attention.
    var shownNote: SailingNote? {
        isNoteCovered ? nil : notes.shown
    }

    private var isNoteCovered: Bool {
        // On a narrow screen the order board is a sheet.
        homeRoutes.banner != nil || phonePanel != .none || routeAuthoring != nil || isUnderSheet
            || showsPhonePanels && isOrdersPresented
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
            default:
                continue
            }
        }
    }

    /// Writes the next note from what the last tick left, so it says nothing
    /// that the player has since put right.
    func presentSailingNote(in snapshot: WorldSnapshot) {
        guard notes.shown == nil, !isNoteCovered else { return }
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
                title: GameText.string("sailing.question.title"),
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
        }
    }

    /// One timer firing: a note keeps its full time until it can be read. A
    /// covered note is written again once it can.
    func ageSailingNote() {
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
            showHarbour(on: island, animated: animated)
            showSailingSteps()
        case let .thanks(house):
            guard let building = world.buildings[house] else { return }
            let footprint = building.footprint
            centerCamera(
                onX: Double(building.anchor.x) + Double(footprint.width - 1) / 2,
                y: Double(building.anchor.y) + Double(footprint.height - 1) / 2,
                animated: animated
            )
        case .idleShip:
            isRoutesPresented = true
        }
    }

    private func closeNote() {
        notes.shown = nil
        notes.waiting.removeFirst()
    }
}
