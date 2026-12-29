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

/// Spec: `platform-shells` / Sailing steps, A step opens the build tray.
extension GameSession {
    var sailingCard: SailingCard? {
        sailing.card
    }

    /// The card under the top-right buttons. A player who hid the guide has no next goal either.
    var guideCard: GuideCard? {
        sailing.card.map(GuideCard.sailing) ?? firstStepsGuide.map(GuideCard.firstSteps) ?? goalCard
    }

    /// The next goal with the island's line at its foot; in the last age the line stands alone.
    private var goalCard: GuideCard? {
        guard !isFirstStepsHidden else { return nil }
        let line = isFirstStepsDone && !isGameOver ? SettlementLine.make(world: world, speed: speed) : nil
        guard var goal = nextGoalGuide else { return line.map(GuideCard.settlement) }
        goal.settlement = line
        return .nextGoal(goal)
    }

    /// Puts the card up, in First steps' place.
    func showSailingSteps() {
        sailing.isCardUp = true
        refreshSailingCard()
        refreshFirstSteps()
        if sailing.card != nil { expandFirstSteps() }
    }

    /// "Show me <colony>": the card goes up, and the first open step on that
    /// island is done as if tapped.
    func setSail(to island: IslandID, animated: Bool) {
        showSailingSteps()
        let there: [SailingSteps.Step] = [.port, .gardens, .bringHome]
        guard sailing.card != nil, let step = there.first(where: { !sailing.met.contains($0) }) else {
            return showHarbour(on: island, animated: animated)
        }
        showSailingStep(step, animated: animated)
    }

    /// The menu's "Hide Set Sail".
    func hideSailingCard() {
        sailing.isCardUp = false
        refreshSailingCard()
        refreshFirstSteps()
    }

    /// A tap on an open step goes to the island it names and opens the tray
    /// at what is missing there, or the port whose card brings the crop home.
    func showSailingStep(_ step: SailingSteps.Step, animated: Bool) {
        guard let steps = world.sailingSteps else { return }
        let island = step == .homePortAndWorkshop ? steps.homeIslandID : steps.islandID
        guard let site = world.harbour(on: island) else { return }
        if let kind = missingKind(for: step, on: island, chain: steps.chain) {
            openTray(at: kind, over: site, animated: animated)
            return
        }
        showHarbour(on: island, animated: animated)
        if step == .bringHome { selectedTile = site }
    }

    /// What `step` still needs on `island`; nil once all of it is at least
    /// being built.
    private func missingKind(for step: SailingSteps.Step, on island: IslandID, chain: LuxuryChain) -> BuildingKind? {
        let map = world.tileToIslandMap()
        func count(_ kind: BuildingKind) -> Int {
            world.buildings.values.count {
                $0.kind == kind && $0.owner == .player && world.islandFor(building: $0, tileToIsland: map) == island
            }
        }
        return switch step {
        case .port, .bringHome: count(.port) == 0 ? .port : nil
        case .gardens: count(chain.garden) < SailingSteps.gardenCount ? chain.garden : nil
        case .homePortAndWorkshop: [.port, chain.producer].first { count($0) == 0 }
        }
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
