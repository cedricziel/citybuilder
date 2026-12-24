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

/// The notes still to be told. View state only: CityCore decides when each
/// moment happens.
struct SailingNotes {
    /// The first of them is next.
    var waiting: [SailingNote] = []
    /// The time the first one has left.
    var countdown = BannerCountdown()
}

/// Spec: `platform-shells` / A house asks for the luxury, The first merchants
/// after sailing, A ship that waits too long.
extension GameSession {
    /// The first note that waits, while nothing else has the player's attention.
    var shownNote: SailingNote? {
        // On a narrow screen the order board is a sheet.
        let isCovered = homeRoutes.banner != nil || phonePanel != .none || routeAuthoring != nil || isUnderSheet
            || showsPhonePanels && isOrdersPresented
        return isCovered ? nil : notes.waiting.first
    }

    func noteSailingEvents(in events: [WorldEvent]) {
        for event in events {
            switch event {
            case .houseAskedForLuxury:
                guard let wish = world.luxuryWish else { continue }
                let island = islandName(wish.islandID)
                notes.waiting.append(SailingNote(
                    kind: .question(wish.islandID, name: island),
                    title: GameText.string("sailing.question.title"),
                    text: SailingWords.question(world.culture, island: island)
                ))
            case let .shipThankedForLuxury(house, from):
                notes.waiting.append(SailingNote(
                    kind: .thanks(house),
                    title: SailingWords.thanksTitle(world.culture),
                    text: SailingWords.thanks(world.culture, island: islandName(from))
                ))
            case .shipStillIdle:
                guard let colony = world.colonyIslandID else { continue }
                notes.waiting.append(SailingNote(
                    kind: .idleShip,
                    title: GameText.string("sailing.idle.title"),
                    text: SailingWords.idle(
                        island: islandName(colony), stock: snapshot.islandSummaries[colony]?.stockpile ?? [:]
                    )
                ))
            default:
                continue
            }
        }
    }

    /// One timer firing: a note keeps its full time until it can be read.
    func ageSailingNote() {
        guard !notes.waiting.isEmpty else { return }
        if shownNote == nil {
            notes.countdown.restart()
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
        notes.waiting.removeFirst()
        notes.countdown.restart()
    }
}
