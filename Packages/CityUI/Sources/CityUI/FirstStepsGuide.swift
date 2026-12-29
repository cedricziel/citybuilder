import CityCore
import Foundation

/// One collection's tax, upkeep and net as the guide shows them.
struct FirstStepsLedger: Equatable {
    let tax: Int64
    let upkeep: Int64

    var net: Int64 {
        tax - upkeep
    }

    var isNegative: Bool {
        net < 0
    }

    static var taxTitle: String {
        GameText.string("stats.series.tax")
    }

    static var upkeepTitle: String {
        GameText.string("stats.series.upkeep")
    }

    static var netTitle: String {
        GameText.string("firstSteps.ledger.net")
    }

    static func money(_ amount: Int64) -> String {
        HUDViewModel.formatMoney(amount)
    }

    /// "minus 24 dollars", for VoiceOver.
    static func spokenMoney(_ amount: Int64) -> String {
        let dollars = GameText.string("count.dollar", abs(amount))
        return amount < 0 ? GameText.string("money.minus", dollars) : dollars
    }
}

struct FirstStep: Equatable {
    let title: String
    /// Empty once the step needs none.
    let reason: String
    let isMet: Bool
    /// Where a tap on the row goes; none for First steps and for a met row.
    var tap: GuideTap?
}

enum GuideTap: Equatable {
    case sailing(SailingSteps.Step)
    case good(Good)
    case build(BuildingKind)
    case research(Tech)
    /// The island on offer, with its card.
    case settlement(IslandID)
    /// The settlers' ship.
    case settlers
    /// The build tray at the port, on a settled island that has none.
    case buildPort(IslandID)
    /// The settled island's port, with its card.
    case islandPort(EntityID)
}

/// The first-hour guide: five steps and one collection's ledger. Spec:
/// `platform-shells` / First-hour guide.
struct FirstStepsGuide: Equatable {
    enum Step: CaseIterable, Hashable {
        case farm, planks, houses, tax, market

        /// The buildings the step asks for.
        var kinds: [BuildingKind] {
            switch self {
            case .farm: [.farm]
            case .planks: [.lumberjackHut, .sawmill]
            case .houses: [.house]
            case .tax, .market: []
            }
        }
    }

    /// Buildings an open step already asks the player for.
    var openStepKinds: Set<BuildingKind> {
        Set(Step.allCases.filter { !met.contains($0) }.flatMap(\.kinds))
    }

    let met: Set<Step>
    let ledger: FirstStepsLedger

    static let houses = 3

    var metCount: Int {
        met.count
    }

    var stepCount: Int {
        Step.allCases.count
    }

    /// The steps in order, with the reasons in `idiom`'s words.
    func steps(idiom: HUDIdiom) -> [FirstStep] {
        Step.allCases.map { step in
            let (title, reason) = Self.text(step, idiom: idiom)
            return FirstStep(title: title, reason: reason, isMet: met.contains(step))
        }
    }

    private static func text(_ step: Step, idiom: HUDIdiom) -> (String, String) {
        switch step {
        case .farm: (GameText.string("firstSteps.farm"), GameText.string("firstSteps.farm.why"))
        case .planks: (GameText.string("firstSteps.planks"), GameText.string("firstSteps.planks.why"))
        case .houses: (GameText.string("firstSteps.houses", houses), GameText.string("firstSteps.houses.why"))
        case .tax: (GameText.string("firstSteps.tax"), GameText.string("firstSteps.tax.why"))
        case .market: (GameText.string("firstSteps.market"), marketReason(idiom))
        }
    }

    private static func marketReason(_ idiom: HUDIdiom) -> String {
        switch idiom {
        case .phone, .pad: GameText.string("firstSteps.market.why.tap")
        case .mac: GameText.string("firstSteps.market.why.click")
        case .tv: GameText.string("firstSteps.market.why.select")
        }
    }

    /// The steps the player's own buildings, ledger and market meet now, or met in a kept season.
    static func steps(metIn world: World, ledger: FirstStepsLedger) -> Set<Step> {
        var operational: [BuildingKind: Int] = [:]
        var housesOnRoads = 0
        var hasFarmOnRoad = false
        for building in world.buildings.values where building.owner == .player && building.state == .operational {
            operational[building.kind, default: 0] += 1
            if building.kind == .house, world.isRoadConnected(building) { housesOnRoads += 1 }
            if building.kind == .farm, world.isRoadConnected(building) { hasFarmOnRoad = true }
        }
        let owns = { (kind: BuildingKind) in operational[kind, default: 0] > 0 }
        var met: Set<Step> = []
        if hasFarmOnRoad { met.insert(.farm) }
        if owns(.lumberjackHut), owns(.sawmill) { met.insert(.planks) }
        if housesOnRoads >= houses { met.insert(.houses) }
        // The live figures first: this runs ten times a second, and the history is the longer read.
        if ledger.tax > ledger.upkeep || world.statistics.holds({ $0.money.tax > $0.money.upkeep }) {
            met.insert(.tax)
        }
        let soldNow = world.market.sold.values.contains { $0 > 0 }
        if soldNow || world.statistics.holds({ season in season.goods.values.contains { $0.sold > 0 } }) {
            met.insert(.market)
        }
        return met
    }
}

private extension StatisticsHistory {
    /// Whether the running season or a kept one passes `test`.
    func holds(_ test: (SeasonStatistics) -> Bool) -> Bool {
        test(current) || seasons.contains(where: test)
    }
}

/// The menu's line for the guide that is up, or hidden. Spec: `platform-shells` / The menu hides
/// and shows the guide.
enum FirstStepsMenu {
    case show, hide, hideSailing, showGoal, hideGoal

    /// The entry brings a hidden guide back.
    var shows: Bool {
        self == .show || self == .showGoal
    }

    var title: String {
        switch self {
        case .showGoal: GameText.string("goal.show")
        case .hideGoal: GameText.string("goal.hide")
        case .show: GameText.string("hud.showFirstSteps")
        case .hide: GameText.string("hud.hideFirstSteps")
        case .hideSailing: GameText.string("hud.hideSailing")
        }
    }
}

public extension GameSession {
    /// Hides the guide for the rest of the session, and keeps no setting: test and shot launches.
    func hideFirstSteps() {
        isFirstStepsHidden = true
        refreshFirstSteps()
    }
}

extension GameSession {
    /// The device setting: the player hid the guide from the menu.
    static let firstStepsHiddenKey = "com.cedricziel.citybuilder.firstSteps.hidden"

    var firstStepsMenu: FirstStepsMenu? {
        if isGameOver { return nil }
        if sailing.card != nil { return .hideSailing }
        if nextGoalGuide != nil { return isFirstStepsHidden ? .showGoal : .hideGoal }
        guard hasOpenFirstSteps, !isFirstStepsDone else { return nil }
        return isFirstStepsHidden ? .show : .hide
    }

    func chooseFirstStepsMenu() {
        switch firstStepsMenu {
        case .hide, .hideGoal: keepFirstSteps(hidden: true)
        case .show, .showGoal: keepFirstSteps(hidden: false)
        case .hideSailing: hideSailingCard()
        case nil: break
        }
    }

    private func keepFirstSteps(hidden: Bool) {
        isFirstStepsHidden = hidden
        writable(firstStepsFlags).setFlag(hidden, forKey: Self.firstStepsHiddenKey)
        refreshFirstSteps()
        if !hidden { expandFirstSteps() }
    }

    /// The guide as a session starts: a town past the first hour opens on its next goal, with no
    /// banner.
    func openFirstSteps() {
        isFirstStepsDone = world.isPastFirstSteps
        refreshFirstSteps()
    }

    /// Recomputes the guide after a timer firing's ticks. A met step stays met for the
    /// session, also while the guide is hidden; once all are met, or the game is over, it is gone.
    func refreshFirstSteps() {
        var guide: FirstStepsGuide?
        // A chapter's goals panel guides instead (`add-campaigns` D9).
        if !isFirstStepsDone, !isGameOver, world.chapterRules.chapterID == nil {
            let (tax, upkeep) = world.playerTaxAndUpkeep
            let ledger = FirstStepsLedger(tax: tax, upkeep: upkeep)
            firstStepsMet.formUnion(FirstStepsGuide.steps(metIn: world, ledger: ledger))
            if firstStepsMet.count == FirstStepsGuide.Step.allCases.count {
                isFirstStepsDone = true
                // A town loaded with every step met knows the basics already.
                if hasOpenFirstSteps, !isFirstStepsHidden { show(firstStepsDoneBanner) }
            } else {
                hasOpenFirstSteps = true
                if !isFirstStepsHidden { guide = FirstStepsGuide(met: firstStepsMet, ledger: ledger) }
            }
        }
        // The sailing steps take the guide's place while they are up.
        if sailing.card != nil { guide = nil }
        if guide != firstStepsGuide { firstStepsGuide = guide }
        refreshNextGoal()
    }

    private var firstStepsDoneBanner: SessionBanner {
        let text = hasNextGoal ? "firstSteps.done.text.goal" : "firstSteps.done.text"
        return SessionBanner(title: GameText.string("firstSteps.done.title"), description: GameText.string(text))
    }

    /// The tool strip's warning for the armed building while the guide
    /// shows, with the upkeep it would pay at its candidate site. Spec:
    /// `platform-shells` / Tool strip warns while the guide shows.
    func armedGuideWarning(idiom: HUDIdiom) -> String? {
        guard case let .place(kind) = selectedTool, firstStepsGuide != nil else { return nil }
        // The farm step latches, so read the farms standing now: a
        // demolished farm brings the warning back.
        let hasFarm = world.buildings.values.contains {
            $0.owner == .player && $0.kind == .farm && $0.state == .operational
        }
        if kind == .house, !hasFarm { return GameText.string("firstSteps.noFarm") }
        let upkeep = world.upkeepPerCollection(of: kind, at: armedCandidateSite(idiom: idiom)?.anchor)
        return upkeep > 0 ? GameText.string("firstSteps.upkeep", FirstStepsLedger.money(upkeep)) : nil
    }
}
