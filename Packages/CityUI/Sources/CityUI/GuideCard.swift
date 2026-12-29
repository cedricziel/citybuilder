import CityCore

/// The "Set sail" card: four steps to the luxury's crop.
struct SailingCard: Equatable {
    let chain: LuxuryChain
    let islandName: String
    let homeName: String
    let met: Set<SailingSteps.Step>

    /// The steps in order, with the reasons in `idiom`'s words. A met step
    /// loses its reason.
    func rows(idiom: HUDIdiom) -> [FirstStep] {
        SailingSteps.Step.allCases.map { step in
            let (title, reason) = text(step, idiom: idiom)
            let isMet = met.contains(step)
            return FirstStep(title: title, reason: isMet ? "" : reason, isMet: isMet, tap: isMet ? nil : .sailing(step))
        }
    }

    private func text(_ step: SailingSteps.Step, idiom: HUDIdiom) -> (String, String) {
        let garden = chain.garden.rawValue
        return switch step {
        case .port: (GameText.string("sailing.step.port", islandName), GameText.string("sailing.step.port.why"))
        case .gardens:
            (GameText.string("sailing.step.gardens.\(garden)"), GameText.string("sailing.step.gardens.\(garden).why"))
        case .homePortAndWorkshop:
            (GameText.string("sailing.step.home.\(garden)", homeName), GameText.string("sailing.step.home.\(garden).why"))
        case .bringHome: (GameText.string("sailing.step.bring.\(garden)"), bringReason(idiom))
        }
    }

    private func bringReason(_ idiom: HUDIdiom) -> String {
        switch idiom {
        case .phone, .pad: GameText.string("sailing.step.bring.why.tap", islandName)
        case .mac: GameText.string("sailing.step.bring.why.click", islandName)
        case .tv: GameText.string("sailing.step.bring.why.select", islandName)
        }
    }
}

/// What the card under the top-right buttons shows: the first-hour guide, then
/// the next goal; the sailing steps take either's place.
enum GuideCard: Equatable {
    case firstSteps(FirstStepsGuide)
    case sailing(SailingCard)
    case nextGoal(NextGoalGuide)
    case settlement(SettlementLine)

    var foot: SettlementLine? {
        switch self {
        case .firstSteps, .sailing: nil
        case let .nextGoal(guide): guide.settlement
        case let .settlement(line): line
        }
    }

    var title: String {
        switch self {
        case .firstSteps: GameText.string("firstSteps.title")
        case .sailing: GameText.string("sailing.card.title")
        case let .nextGoal(guide): guide.title
        case let .settlement(line): line.title
        }
    }

    /// The line under the title.
    var subtitle: String? {
        if case let .nextGoal(guide) = self { guide.subtitle } else { nil }
    }

    /// The next goal's rows are a list of places to go: ruled, and each tall enough to tap.
    var isList: Bool {
        if case .nextGoal = self { true } else { false }
    }

    var metCount: Int {
        switch self {
        case let .firstSteps(guide): guide.metCount
        case let .sailing(card): card.met.count
        case let .nextGoal(guide): guide.metCount
        case .settlement: 0
        }
    }

    var stepCount: Int {
        switch self {
        case let .firstSteps(guide): guide.stepCount
        case .sailing: SailingSteps.Step.allCases.count
        case let .nextGoal(guide): guide.rowCount
        case .settlement: 0
        }
    }

    /// The sailing steps have no money to watch.
    var ledger: FirstStepsLedger? {
        if case let .firstSteps(guide) = self { guide.ledger } else { nil }
    }

    func rows(idiom: HUDIdiom) -> [FirstStep] {
        switch self {
        case let .firstSteps(guide): guide.steps(idiom: idiom)
        case let .sailing(card): card.rows(idiom: idiom)
        case let .nextGoal(guide): guide.rows()
        case .settlement: []
        }
    }

    var collapsedText: String {
        switch self {
        case .firstSteps: GameText.string("firstSteps.progress", metCount, stepCount)
        case .sailing: GameText.string("sailing.card.progress", metCount, stepCount)
        case let .nextGoal(guide): guide.collapsedText
        case let .settlement(line): line.title
        }
    }

    var spokenCollapsed: String {
        switch self {
        case let .firstSteps(guide):
            GameText.string("firstSteps.a11y.collapsed", metCount, stepCount, FirstStepsLedger.spokenMoney(guide.ledger.net))
        case .sailing: GameText.string("sailing.card.a11y.collapsed", metCount, stepCount)
        case let .nextGoal(guide): guide.spokenCollapsed
        case let .settlement(line): "\(line.title). \(line.detail)"
        }
    }
}
