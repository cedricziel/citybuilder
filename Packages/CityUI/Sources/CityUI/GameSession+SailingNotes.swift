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
        /// A family fell back for want of the luxury.
        case lostLuxury(ShortageNote.Action)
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
        case let .lostLuxury(action): action.title
        }
    }

    /// A cross closes it.
    var hasCross: Bool {
        if case .lostLuxury = kind { true } else { false }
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
    case lostLuxury(house: EntityID)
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

/// Spec: `platform-shells` / A house asks for the luxury, The first luxury
/// after sailing, A ship that waits too long, The game says why a family moved
/// back down.
extension GameSession {
    /// The written note, while nothing else has the player's attention.
    var shownNote: SailingNote? {
        isNoteCovered ? nil : notes.shown
    }

    private var isNoteCovered: Bool {
        // On a narrow screen the order board is a sheet.
        homeRoutes.banner != nil || phonePanel != .none || routeAuthoring != nil || isCovered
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
            case let .familyLostLuxury(house):
                notes.waiting.append(.lostLuxury(house: house))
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
        case let .lostLuxury(house):
            return lostLuxuryNote(house: house)
        }
    }

    /// Nil once a ship brings the luxury. Its button leads to the crop's island, else to the market.
    private func lostLuxuryNote(house: EntityID) -> SailingNote? {
        guard !world.shipsLuxuryHome, let supply = world.luxurySupply,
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
        case let .lostLuxury(action):
            follow(action, animated: animated)
        }
    }

    private func closeNote() {
        notes.shown = nil
        notes.waiting.removeFirst()
    }
}
