import CityCore
import SwiftUI

/// Rows for the research panel. Spec: `platform-shells` / Research
/// panel.
public struct ResearchPanelModel: Equatable {
    public enum State: Equatable {
        case researched
        case inProgress
        case available
        case locked
    }

    public struct Row: Equatable, Identifiable {
        public let tech: Tech
        public let state: State
        public let cost: Int
        public let progress: Int
        public let prerequisites: String
        public let unlocks: String
        /// "(you have 8)", on the technology that opens the next age.
        public let count: String?

        public var id: Tech {
            tech
        }

        /// The requirements line, its count in bold.
        public var requiresLine: AttributedString {
            var line = AttributedString(GameText.string("research.requires", prerequisites))
            if let count, let range = line.range(of: count) {
                line[range].inlinePresentationIntent = .stronglyEmphasized
            }
            return line
        }

        /// A disabled button fades its label, so a row that shows the count is one only while it can be chosen.
        public var isButton: Bool {
            count == nil || state == .available
        }
    }

    public let rows: [Row]
    /// Knowledge waiting for a tech to be chosen.
    public let unspent: Int
    /// What the town has, counting what went into the tech under way.
    let knowledgeTitle: String
    let knowledgeSource: String

    public init(world: World) {
        let research = world.research
        unspent = research.knowledge
        knowledgeTitle = GameText.string("research.knowledge", research.knowledge + research.progress)
        knowledgeSource = GameText.string(
            "research.knowledge.source", GameText.inSentence(HouseTier.citizens.displayName(in: world.culture))
        )
        rows = Tech.allCases.map { tech in
            let state: State = if research.isResearched(tech) {
                .researched
            } else if research.current == tech {
                .inProgress
            } else if world.canChooseResearch(tech) {
                .available
            } else {
                .locked
            }
            return Row(
                tech: tech,
                state: state,
                cost: world.researchCost(of: tech),
                progress: research.current == tech ? research.progress : 0,
                prerequisites: Self.requirements(of: tech, in: world),
                unlocks: tech.era.map { GameText.string("research.unlocksAge", $0.displayName) }
                    ?? tech.unlocks.filter { $0.isBuildable(in: world.culture) }
                    .map { BuildTool.place($0).displayName }.joined(separator: ", "),
                count: Self.count(toward: tech, in: world)
            )
        }
    }

    /// Prerequisite techs, the residents an era tech needs, or the age a
    /// later regular tech waits for.
    static func requirements(of tech: Tech, in world: World) -> String {
        var parts = tech.prerequisites.map(\.displayName)
        if let gate = tech.eraGate {
            let need = "\(gate.residents) \(GameText.inSentence(gate.tier.displayName(in: world.culture)))"
            parts.append([need, count(toward: tech, in: world)].compactMap(\.self).joined(separator: " "))
        } else if tech.age > world.age {
            parts.append(GameText.string("research.waitsForAge", tech.age.displayName))
        }
        return parts.joined(separator: ", ")
    }

    /// How far the town still is, only for the technology that opens the next age.
    private static func count(toward tech: Tech, in world: World) -> String? {
        guard let gate = tech.eraGate, tech.era == world.age.next else { return nil }
        return GameText.string("research.youHave", world.residents(atLeast: gate.tier))
    }
}

struct ResearchPanelView: View {
    let model: ResearchPanelModel
    /// The row to show first.
    var focus: Tech?
    let choose: (Tech) -> Void
    let dismiss: () -> Void
    @Environment(\.hudSheetIdiom) private var idiom

    var body: some View {
        let onPaper = (idiom ?? HUDMetrics.idiom) == .phone
        return NavigationStack {
            ScrollViewReader { proxy in
                List {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.knowledgeTitle).font(.headline)
                        Text(model.knowledgeSource).font(.caption)
                    }
                    .accessibilityElement(children: .combine)
                    .listRowBackground(onPaper ? Parchment.raised : nil)
                    ForEach(model.rows) { row in
                        if row.isButton {
                            Button {
                                choose(row.tech)
                            } label: {
                                content(row)
                            }
                            .disabled(row.state != .available)
                        } else {
                            content(row).accessibilityElement(children: .combine)
                        }
                    }
                    .listRowBackground(onPaper ? Parchment.raised : nil)
                }
                .onAppear {
                    if let focus { proxy.scrollTo(focus, anchor: .center) }
                }
            }
            .sheetPaperGround()
            .navigationTitle(GameText.string("research.title"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(GameText.string("common.done"), action: dismiss)
                        .cancelActionHotkey()
                }
            }
        }
        .sheetPaper()
    }

    private func content(_ row: ResearchPanelModel.Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(row.tech.displayName).font(.headline)
                Spacer()
                Text(stateLabel(row)).font(.caption).foregroundStyle(SecondLine())
            }
            Text(l10n: "research.unlocks", row.unlocks).font(.caption)
            if !row.prerequisites.isEmpty {
                Text(row.requiresLine).font(.caption2)
                    .foregroundStyle(row.count == nil ? AnyShapeStyle(SecondLine()) : AnyShapeStyle(.primary))
            }
            if row.state == .inProgress {
                ProgressView(value: Double(row.progress), total: Double(row.cost))
            }
        }
    }

    private func stateLabel(_ row: ResearchPanelModel.Row) -> String {
        switch row.state {
        case .researched: GameText.string("research.researched")
        case .inProgress: "\(row.progress)/\(row.cost)"
        case .available: GameText.string("research.cost", row.cost)
        case .locked: GameText.string("research.locked")
        }
    }
}

public extension GameSession {
    /// True while `kind` waits on research or the chapter closes it.
    /// Spec: `platform-shells` / Locked palette entries.
    func isLocked(_ kind: BuildingKind) -> Bool {
        !world.research.isAvailable(kind) || world.chapterRules.closedBuildings.contains(kind)
    }

    /// The tech `kind` waits on; nil once it is unlocked, or when the chapter closes it.
    func lockingTech(for kind: BuildingKind) -> Tech? {
        guard isLocked(kind), !world.chapterRules.closedBuildings.contains(kind) else { return nil }
        return Tech.unlocking(kind)
    }

    /// The island a garden grows on, when it cannot grow on the one in view.
    /// Spec: `platform-shells` / A garden names the island it grows on.
    func islandElsewhere(for kind: BuildingKind) -> String? {
        guard world.isIslandGame, let climate = kind.climate, !isLocked(kind) else { return nil }
        let map = world.tileToIslandMap()
        guard let view = world.islandID(for: kind, at: viewedTile, tileToIsland: map),
              let island = world.islands.first(where: { $0.id == view }), island.climate != climate,
              let elsewhere = world.island(toGrow: kind, from: view)
        else { return nil }
        return GameText.townName(elsewhere.name)
    }

    /// A drawer tile's caption: its cost, why it is locked, or where its
    /// garden grows. Spec: `platform-shells` / Locked palette entries.
    func drawerCaption(for kind: BuildingKind) -> String {
        if world.chapterRules.closedBuildings.contains(kind) {
            return PlacementRejectionText.message(for: .closed)
        }
        if let tech = lockingTech(for: kind) {
            return GameText.string("placement.needsMore", tech.displayName)
        }
        if let island = islandElsewhere(for: kind) {
            return GameText.string("placement.onIsland", island)
        }
        return "$\(BuildingCatalog.spec(for: kind).cost)"
    }

    /// True when a later tech replaced `kind`. Spec: `platform-shells` /
    /// Palette hides obsolete buildings.
    func isObsolete(_ kind: BuildingKind) -> Bool {
        kind.obsoletedBy.map(world.research.isResearched) ?? false
    }

    /// Palette entries to leave out. Spec: `platform-shells` / Palette
    /// hides obsolete buildings, Palette hides other cultures' buildings.
    func isHidden(_ kind: BuildingKind) -> Bool {
        isObsolete(kind) || !kind.isBuildable(in: world.culture)
    }

    var isResearchAvailable: Bool {
        !isGameOver
    }

    func chooseResearch(_ tech: Tech) {
        enqueue(.chooseResearch(tech))
    }
}

extension View {
    func researchSheet(isPresented: Binding<Bool>, session: GameSession) -> some View {
        sheet(isPresented: isPresented, onDismiss: { session.hud.researchFocus = nil }, content: {
            ResearchPanelView(
                model: ResearchPanelModel(world: session.world),
                focus: session.hud.researchFocus,
                choose: { session.chooseResearch($0) },
                dismiss: { isPresented.wrappedValue = false }
            )
            .hudSheetDetents()
        })
        .onChange(of: session.hud.researchFocus) { _, tech in
            if tech != nil { isPresented.wrappedValue = true }
        }
    }
}
