import CityCore

/// The notes about a family that moved back down: the island's luxury and any other good. Spec:
/// `platform-shells` / The game names the good a family moved down for.
extension GameSession {
    func fallNote(for moment: SailingMoment) -> SailingNote? {
        switch moment {
        case let .lostLuxury(house): lostLuxuryNote(house: house)
        case let .lostGood(house, good): lostGoodNote(house: house, good: good)
        default: nil
        }
    }

    func acceptFallNote(_ kind: SailingNote.Kind, animated: Bool) {
        switch kind {
        case let .lostLuxury(action):
            follow(action, animated: animated)
        case let .lostGood(house, build?):
            withBuilding(house) { openTray(at: build, over: $0.anchor, animated: animated) }
        default:
            break
        }
    }

    /// Nil once a store or the fallen house holds the good again, a route brings it, or that
    /// family has moved up again, as the text says there is none.
    func lostGoodNote(house: EntityID, good: Good) -> SailingNote? {
        let family = world.populations[house]
        guard !world.townGets(good), family?.tier != .merchants, family?.stock(of: good) ?? 0 == 0,
              let maker = maker(of: good)
        else { return nil }
        // A button for a building that can't be built yet would lead nowhere.
        let canBuild = !isLocked(maker) && !isHidden(maker)
        return SailingNote(
            kind: .lostGood(house: house, build: canBuild ? maker : nil),
            title: GameText.string("lostLuxury.title"),
            text: GameText.string("lostGood.text.\(good.rawValue)")
        )
    }

    private func maker(of good: Good) -> BuildingKind? {
        switch good {
        case .planks: .sawmill
        case .bread: .bakery
        case .tools: .toolsmith
        case .cloth: .weaver
        case world.culture.luxury: world.culture.luxuryChain.producer
        default: nil
        }
    }
}
