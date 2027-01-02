import CityCore
import SwiftUI

/// Headless-testable inspector model. Given a world snapshot and a
/// selected EntityID (or tile), returns what the card shows. Spec:
/// `platform-shells` / A card shows what the player can use.
public struct InspectorViewModel: Sendable {
    /// The lines every card shows.
    public let frontLines: [String]
    /// The lines under a house's Details.
    public let detailLines: [String]
    /// The share of a building site's work that is done, nil once it stands.
    public let buildProgress: Double?
    /// The building's name, such as "House"; nil for an empty tile.
    public let title: String?
    /// A house's tier name, nil for other buildings.
    public let tier: String?
    /// A house's residents over its capacity, 0...1; nil for other buildings.
    public let residentsFill: Double?
    /// The gallery's commission button, nil for other buildings.
    public let commission: CommissionButton?
    /// The caravanserai's export picker, nil for other buildings.
    public let exportPicker: ExportPicker?
    /// The rival owning the building, nil for the player's.
    public let rival: RivalSummary?
    /// A rival port's market, nil elsewhere.
    public let market: RivalMarketSection?
    /// A port of any owner, for Route from here; nil elsewhere.
    public let routeStartPort: EntityID?
    /// What stops the building working, nil when nothing does.
    public let problem: String?
    /// The problem is one a missing road causes, so the card can offer to show the way.
    var hasRoadNotice = false
    /// Demolish when it costs money (ruins, a burning building), nil when free.
    public internal(set) var demolish: DemolishButton?
    /// A house's needs, one chip each; empty for other buildings.
    public let needChips: [NeedChip]
    /// What a producer takes in and makes per cycle, nil for other buildings.
    public let recipe: RecipeSummary?
    /// The shipyard's line and button, nil for other buildings.
    public let shipyard: ShipyardCard?
    /// Why a house that lacks only the luxury has none, nil otherwise.
    public private(set) var shortage: ShortageNote?
    /// What a site waits for and what helps; needs the world, so `GameSession.inspector` sets it.
    public internal(set) var siteWait: SiteWait?

    /// Every text whose coming or going changes the card's height.
    var lines: [String] {
        frontLines + detailLines + [problem].compactMap(\.self) + (shortage?.texts ?? []) + (siteWait?.texts ?? [])
    }

    /// Whether the card lists a control of the building's own without Details.
    var hasControls: Bool {
        commission != nil || exportPicker != nil || shipyard != nil || shortage?.action != nil
    }

    public init(
        frontLines: [String] = [],
        detailLines: [String] = [],
        buildProgress: Double? = nil,
        title: String? = nil,
        tier: String? = nil,
        residentsFill: Double? = nil,
        commission: CommissionButton? = nil,
        exportPicker: ExportPicker? = nil,
        rival: RivalSummary? = nil,
        market: RivalMarketSection? = nil,
        routeStartPort: EntityID? = nil,
        problem: String? = nil,
        demolish: DemolishButton? = nil,
        needChips: [NeedChip] = [],
        recipe: RecipeSummary? = nil,
        shipyard: ShipyardCard? = nil
    ) {
        self.frontLines = frontLines
        self.detailLines = detailLines
        self.buildProgress = buildProgress
        self.title = title
        self.tier = tier
        self.residentsFill = residentsFill
        self.commission = commission
        self.exportPicker = exportPicker
        self.rival = rival
        self.market = market
        self.routeStartPort = routeStartPort
        self.problem = problem
        self.demolish = demolish
        self.needChips = needChips
        self.recipe = recipe
        self.shipyard = shipyard
    }

    /// Build an inspector model from a snapshot + a target tile. Returns
    /// an empty model when the tile is unoccupied — the view hides itself.
    /// `fireWatchCover` counts what a fire watch covers (`World.fireWatchCover(of:)`); a snapshot
    /// alone can't, so without it a watch covers nothing.
    public static func make(
        from snapshot: WorldSnapshot, tile: TileCoordinate, buildings: [EntityID: Building],
        fireWatchCover: (Building) -> Int = { _ in 0 },
        shipyard: (Building) -> ShipyardCard? = { _ in nil },
        shortage: (Building) -> ShortageNote? = { _ in nil },
        blamesWinter: (Building) -> Bool = { _ in false },
        lovesStreet: (Building) -> Bool = { _ in false }
    ) -> InspectorViewModel {
        guard let entityID = snapshot.occupiedTiles[tile],
              let building = buildings[entityID]
        else { return InspectorViewModel() }

        let rival = building.owner.rivalID.flatMap(snapshot.rival)
        let culture = snapshot.culture(for: building.owner)
        let issue = snapshot.buildingIssues[entityID]
        var houseLines: [String] = []
        var houseDetails: [String] = []
        var tier: String?
        var residentsFill: Double?
        var needChips: [NeedChip] = []
        let shortage = shortage(building)
        if let pop = snapshot.housePopulations[entityID] {
            let modifiers = snapshot.houseModifiers[entityID]
            let capacity = (modifiers ?? .none).capacity(of: pop.tier)
            tier = pop.tier.displayName(in: culture)
            residentsFill = capacity > 0 ? min(1, Double(pop.population) / Double(capacity)) : 0
            needChips = NeedChip.chips(for: pop, in: culture)
            // The reason says it all: what moves the house up, and worth more than the tax.
            let outlook = shortage == nil ? outlookLines(pop, of: building, culture: culture, in: snapshot) : []
            houseLines = [GameText.string("inspector.residents", pop.population, capacity)] + outlook
                + (pop.population > 0 && lovesStreet(building) ? [GameText.string("inspector.lovesStreet")] : [])
            houseDetails = houseNotes(modifiers)
                + houseMarketLines(house: entityID, population: pop, culture: culture, in: snapshot)
                + residentLines(house: entityID, population: pop, culture: culture)
                + leavingLine(issue, tick: snapshot.tickCount)
        }
        // The map marks the player's buildings without a road, so their cards say why.
        let lacksRoad = building.owner == .player && snapshot.roadDisconnectedBuildings.contains(entityID)
        // Paving looks like a way to the door, so a house beside it is told what it is for.
        let onlyPaved = building.kind == .house && lacksRoad && touchesPaving(building, in: snapshot)
        let noRoad = GameText.string(onlyPaved ? "problem.noRoad.paving" : "problem.noRoad")
        let problem = issue.map { $0 == .noRoad && onlyPaved ? noRoad : problemText($0, blamesWinter: blamesWinter(building)) }
            ?? (lacksRoad ? noRoad : nil)
        let reach = inReachLine(for: building.kind, count: snapshot.catchments[entityID]) + hubLines(for: building, in: snapshot)
        let signature = signatureLines(for: building, in: snapshot)
        let events = fireLines(for: building, in: snapshot) + seasonalEventLines(for: building, in: snapshot)
            + fireWatchLines(for: building, covering: fireWatchCover(building), in: snapshot)
            + physicianLines(for: building, in: snapshot)
        let yard = shipyard(building)
        var card = InspectorViewModel(
            frontLines: houseLines + reach + signature + events + [yard?.line].compactMap(\.self),
            detailLines: houseDetails,
            buildProgress: buildProgress(of: building),
            title: title(of: building),
            tier: tier,
            residentsFill: residentsFill,
            // A rival's building is read-only.
            commission: rival == nil ? commissionButton(for: building, balance: snapshot.economy.balance) : nil,
            exportPicker: rival == nil ? exportPicker(for: building) : nil,
            rival: rival,
            market: building.kind == .port ? rival.map(RivalMarketSection.init) : nil,
            routeStartPort: building.kind == .port ? entityID : nil,
            problem: problem,
            demolish: rival == nil ? demolishButton(for: building, balance: snapshot.economy.balance) : nil,
            needChips: needChips,
            recipe: RecipeSummary(kind: building.kind),
            shipyard: yard
        )
        card.shortage = shortage
        card.hasRoadNotice = issue?.isRoadProblem ?? lacksRoad
        return card
    }

    private static func touchesPaving(_ building: Building, in snapshot: WorldSnapshot) -> Bool {
        guard let paved = snapshot.decorations?.pavedTiles else { return false }
        return building.footprint.tiles(anchor: building.anchor).contains { tile in
            [(1, 0), (-1, 0), (0, 1), (0, -1)].contains { paved.contains(TileCoordinate(x: tile.x + $0.0, y: tile.y + $0.1)) }
        }
    }

    private static func outlookLines(
        _ pop: HousePopulation, of building: Building, culture: Culture, in snapshot: WorldSnapshot
    ) -> [String] {
        nextTierLine(after: pop.tier, in: culture)
            + (building.owner == .player ? luxuryLine(pop, house: building.id, in: snapshot) : [])
    }

    private static func buildProgress(of building: Building) -> Double? {
        guard building.state == .planned || building.state == .constructing else { return nil }
        let ticks = max(1, building.buildDurationTicks)
        return min(1, Double(building.ticksSincePlacement) / Double(ticks))
    }

    /// Spec: `platform-shells` / Inspector names what stops a building, A hungry house names winter.
    static func problemText(_ issue: BuildingIssue, blamesWinter: @autoclosure () -> Bool = false) -> String {
        switch issue {
        case .noRoad: GameText.string("problem.noRoad")
        case .noRouteToStorage: GameText.string("problem.noRouteToStorage")
        case .noMarketInReach: GameText.string("problem.noMarketInReach")
        case .noRoadToMarket: GameText.string("problem.noRoadToMarket")
        case .noRoadToTown: GameText.string("problem.noRoadToTown")
        case .nothingToStock: GameText.string("problem.nothingToStock")
        case .noTreesInReach: GameText.string("problem.noTreesInReach", BuildingKind.lumberjackHut.catchmentRadius ?? 0)
        case .noRoomToPlant: GameText.string("problem.noRoomToPlant", BuildingKind.forester.catchmentRadius ?? 0)
        case let .missingInputs(goods):
            GameText.string("problem.waitingFor", goods.map(goodName).joined(separator: ", "))
        case let .outputStuck(good): GameText.string("problem.outputStuck", goodName(good))
        case let .runningShort(good, _, _):
            shortText(of: good, isDeclining: issue.isDeclining, blamesWinter: good == .food && blamesWinter())
        }
    }

    private static func shortText(of good: Good, isDeclining: Bool, blamesWinter: Bool) -> String {
        if blamesWinter {
            GameText.string("problem.shortWinter")
        } else if isDeclining {
            GameText.string("problem.shortLeaving", GameText.inSentence(good.dativeName))
        } else {
            GameText.string("problem.shortWillLeave", GameText.inSentence(good.dativeName))
        }
    }

    /// The time until a house short of a need loses residents, until it starts to. Spec:
    /// `platform-shells` / The inspector warns of a house about to decline.
    static func leavingLine(_ issue: BuildingIssue?, tick: UInt64) -> [String] {
        guard case let .runningShort(_, intervals, grace)? = issue, intervals < grace else { return [] }
        let interval = HousePopulation.consumptionIntervalTicks
        let left = UInt64(grace - intervals) * interval - tick % interval
        return [GameText.string("inspector.leavesIn", clock(ticks: UInt32(left)))]
    }

    /// What a building site's progress bar reads to VoiceOver.
    var buildProgressLabel: String? {
        buildProgress.map { GameText.string("a11y.beingBuilt", Int(($0 * 100).rounded())) }
    }

    /// Details holds a house's lines and a port's market and route.
    var hasDetails: Bool {
        !detailLines.isEmpty || routeStartPort != nil
    }
}

/// SwiftUI inspector panel. Hidden when there is no selection.
public struct InspectorView: View {
    public let viewModel: InspectorViewModel
    let onCommission: () -> Void
    let onPickExport: (Good?) -> Void
    let onOrderShip: (Bool) -> Void
    let onStartRoute: (EntityID) -> Void
    /// Controls always show; the detail lines, markets and route only with Details.
    let showsDetails: Bool
    let isFramed: Bool

    public init(
        viewModel: InspectorViewModel,
        showsDetails: Bool = true,
        isFramed: Bool = true,
        onCommission: @escaping () -> Void = {},
        onPickExport: @escaping (Good?) -> Void = { _ in },
        onOrderShip: @escaping (Bool) -> Void = { _ in },
        onStartRoute: @escaping (EntityID) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.showsDetails = showsDetails
        self.isFramed = isFramed
        self.onCommission = onCommission
        self.onPickExport = onPickExport
        self.onOrderShip = onOrderShip
        self.onStartRoute = onStartRoute
    }

    public var body: some View {
        if viewModel.title == nil {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 4) {
                if let rival = viewModel.rival {
                    Label {
                        Text(verbatim: rival.displayName).font(.caption.bold())
                    } icon: {
                        Circle().fill(Color(hex: rival.colour.hex)).frame(width: 10, height: 10)
                    }
                }
                if let commission = viewModel.commission {
                    Button(commission.title, action: onCommission)
                        .font(.caption)
                        .disabled(!commission.isEnabled)
                }
                if let picker = viewModel.exportPicker {
                    Picker(GameText.string("inspector.export"), selection: Binding(get: { picker.selected }, set: { onPickExport($0) })) {
                        ForEach(picker.options, id: \.self) { option in
                            Text(ExportPicker.title(of: option)).tag(option)
                        }
                    }
                    .font(.caption)
                    // A menu, not a button to fade: it keeps the system's style.
                    .buttonStyle(.automatic)
                }
                if let shipyard = viewModel.shipyard {
                    ShipyardButton(card: shipyard, onTap: onOrderShip)
                }
                if showsDetails {
                    details
                }
            }
            .padding(isFramed ? 12 : 0)
            .background(
                isFramed ? AnyShapeStyle(.thinMaterial) : AnyShapeStyle(.clear),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
    }

    @ViewBuilder
    private var details: some View {
        ForEach(viewModel.detailLines, id: \.self) { InspectorKeyLine(line: $0) }
        if let market = viewModel.market {
            RivalMarketView(market: market)
        }
        if let port = viewModel.routeStartPort {
            Button(GameText.string("inspector.routeFromHere"), systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
                onStartRoute(port)
            }
            .font(.caption)
            .buttonStyle(.bordered)
        }
    }
}

extension InspectorViewModel {
    /// What the next tier wants beyond this one's needs, below the top
    /// tier. Spec: `platform-shells` / Inspector callout.
    static func nextTierLine(after tier: HouseTier, in culture: Culture) -> [String] {
        guard let next = tier.next else { return [] }
        let current = Set(tier.needs(in: culture))
        let added = next.needs(in: culture).filter { !current.contains($0) }.map(goodName)
        guard !added.isEmpty else { return [] }
        return [GameText.string("inspector.next", next.displayName(in: culture), added.joined(separator: ", "))]
    }

    /// What the luxury brings a citizens' house of an island game. Spec:
    /// `platform-shells` / The house card says what the luxury brings.
    static func luxuryLine(_ population: HousePopulation, house: EntityID, in snapshot: WorldSnapshot) -> [String] {
        let luxury = snapshot.culture.luxury, tax = snapshot.citizensLuxuryTax
        guard tax > 0, population.tier == .citizens else { return [] }
        if population.stock(of: luxury) > 0 {
            return [GameText.string("inspector.luxury.has", goodName(luxury), tax)]
        }
        // A town too small to ask would only spend its first money on it, and
        // a market with merchants gives the citizens none.
        let isForMerchants = snapshot.marketServing[house].map { snapshot.marketsWithMerchants.contains($0.hub) } ?? false
        return snapshot.isLuxuryKnown && !isForMerchants ? [GameText.string("inspector.luxury.wants", luxury.displayName, tax)] : []
    }

    /// Trees in reach of a hut, or open grass in reach of a forester.
    /// Spec: `platform-shells` / Forestry in the inspector and while
    /// placing.
    static func inReachLine(for kind: BuildingKind, count: Int?) -> [String] {
        guard let count else { return [] }
        return switch kind {
        case .lumberjackHut: [GameText.string("inspector.inReach.trees", count)]
        case .forester: [GameText.string("inspector.inReach.grass", count)]
        default: []
        }
    }

    /// Up to three named residents with the house's wish. Spec:
    /// `platform-shells` / Inspector introduces residents.
    static func residentLines(house: EntityID, population: HousePopulation, culture: Culture) -> [String] {
        let wish = population.wish(in: culture)
            .map { GameText.string("inspector.wants", goodName($0)) }
            ?? GameText.string("inspector.content")
        let tier = population.tier.displayName(in: culture)
        let count = min(3, Int(population.population))
        return ResidentNames.names(for: house, culture: culture, count: count).map { "\($0) · \(tier) · \(wish)" }
    }
}
