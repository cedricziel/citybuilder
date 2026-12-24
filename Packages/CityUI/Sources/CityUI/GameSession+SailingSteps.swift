import CityCore

/// The sailing steps' card. View state only: CityCore says which steps the
/// world meets.
struct SailingState {
    var isCardUp = false
    /// A met step stays met for the session.
    var met: Set<SailingSteps.Step> = []
    /// Refreshed after each timer firing's ticks while the card is up.
    var card: SailingCard?
}

/// Spec: `platform-shells` / Sailing steps.
extension GameSession {
    var sailingCard: SailingCard? {
        sailing.card
    }

    /// The card under the top-right buttons.
    var guideCard: GuideCard? {
        sailing.card.map(GuideCard.sailing) ?? firstStepsGuide.map(GuideCard.firstSteps)
    }

    /// Puts the card up, in First steps' place.
    func showSailingSteps() {
        sailing.isCardUp = true
        refreshSailingCard()
        refreshFirstSteps()
        if sailing.card != nil { expandFirstSteps() }
    }

    /// The card's close button, or First steps' while that shows.
    func hideGuideCard() {
        guard sailing.card != nil else { return hideFirstSteps() }
        sailing.isCardUp = false
        refreshSailingCard()
        refreshFirstSteps()
    }

    /// A tap on an open step goes to the island it names.
    func showSailingStep(_ step: SailingSteps.Step, animated: Bool) {
        guard let steps = world.sailingSteps else { return }
        showHarbour(on: step == .homePortAndWorkshop ? steps.homeIslandID : steps.islandID, animated: animated)
    }

    /// Reads the steps again while the card is up, which looks at every
    /// building. Once all four are met the card leaves.
    func refreshSailingCard() {
        var card: SailingCard?
        if sailing.isCardUp, !isGameOver, let steps = world.sailingSteps {
            sailing.met.formUnion(steps.met)
            if sailing.met.count == SailingSteps.Step.allCases.count {
                sailing.isCardUp = false
            } else {
                card = SailingCard(
                    chain: steps.chain, islandName: islandName(steps.islandID),
                    homeName: islandName(steps.homeIslandID), met: sailing.met
                )
            }
        }
        if card != sailing.card { sailing.card = card }
    }

    func islandName(_ island: IslandID) -> String {
        PortHomeSection.islandName(island, in: world)
    }
}
