import CityCore
import SwiftUI

/// Headless model of the standings panel. Spec: `platform-shells` /
/// Standings panel.
public struct StandingsPanelModel: Equatable {
    public struct Row: Equatable, Identifiable {
        public let id: Int
        public let name: String
        public let colourHex: String
        public let population: String
        public let age: String
        public let wealth: String
        public let isPlayer: Bool
    }

    public let rows: [Row]

    public init(world: World, locale: Locale = Language.current.locale) {
        rows = world.standings().enumerated().map { index, standing in
            Row(
                id: index,
                name: standing.owner == .player ? GameText.string("stats.you") : GameText.townName(standing.name),
                colourHex: standing.colourHex,
                population: "\(standing.population)",
                age: standing.age.displayName,
                wealth: HUDViewModel.formatMoney(standing.wealth, locale: locale),
                isPlayer: standing.owner == .player
            )
        }
    }

    /// The HUD offers the panel only when the world has rivals.
    public static func isAvailable(in world: World) -> Bool {
        !world.rivals.isEmpty
    }
}

/// The columns that have a heading.
enum StandingsColumn: CaseIterable {
    case population, age, wealth

    /// Between the cells of a row, and no more than a small phone can spare.
    static let spacing: CGFloat = 8

    /// Whether a panel `width` wide names each value rather than head columns: at an accessibility
    /// size, and on a phone held upright above the default size, where the columns cut names off.
    static func stacks(width: CGFloat, typeSize: DynamicTypeSize) -> Bool {
        typeSize.isAccessibilitySize || (typeSize > .large && width < 500)
    }

    var heading: String {
        switch self {
        case .population: GameText.string("goalsPanel.residents")
        case .age: GameText.string("standings.age")
        case .wealth: GameText.string("hud.money")
        }
    }

    /// What the column holds, by which it is sized. The residents' heading is wider than its
    /// numbers and reaches into the empty place of the name instead.
    func contents(of rows: [StandingsPanelModel.Row]) -> [String] {
        switch self {
        case .population: rows.map(\.population)
        case .age: [heading] + rows.map(\.age)
        case .wealth: [heading] + rows.map(\.wealth)
        }
    }
}

/// Where the cells are, for tests to read.
struct StandingsCellFrames: PreferenceKey {
    struct Cell {
        let column: StandingsColumn
        let bounds: Anchor<CGRect>
    }

    static var defaultValue: [Cell] {
        []
    }

    static func reduce(value: inout [Cell], nextValue: () -> [Cell]) {
        value += nextValue()
    }
}

/// `shown`, as wide as the widest of `contents`: every row lays out the same, so the columns line up.
private struct SizedCell<Shown: View>: View {
    let contents: [String]
    var alignment: Alignment = .trailing
    @ViewBuilder let shown: Shown

    var body: some View {
        ZStack(alignment: alignment) {
            // Bold, as the player's row is.
            ForEach(Array(contents.enumerated()), id: \.offset) { Text($0.element).bold().hidden() }
            shown
        }
        .lineLimit(1)
        .monospacedDigit()
    }
}

private extension View {
    func standingsCell(_ column: StandingsColumn) -> some View {
        anchorPreference(key: StandingsCellFrames.self, value: .bounds) { [StandingsCellFrames.Cell(column: column, bounds: $0)] }
    }
}

/// What the columns hold.
struct StandingsHeadingRow: View {
    let rows: [StandingsPanelModel.Row]

    var body: some View {
        HStack(spacing: StandingsColumn.spacing) {
            Color.clear.frame(width: 12, height: 1)
            SizedCell(contents: rows.map(\.name), alignment: .leading) { EmptyView() }
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            SizedCell(contents: StandingsColumn.population.contents(of: rows)) { Color.clear.frame(width: 0, height: 0) }
                .overlay(alignment: .trailing) { heading(.population).fixedSize() }
                .standingsCell(.population)
            SizedCell(contents: StandingsColumn.age.contents(of: rows), alignment: .leading) { heading(.age) }
                .minimumScaleFactor(0.5)
                .standingsCell(.age)
            SizedCell(contents: StandingsColumn.wealth.contents(of: rows)) { heading(.wealth) }
                .fixedSize()
                .standingsCell(.wealth)
        }
        // Each value says to VoiceOver what it is.
        .accessibilityHidden(true)
    }

    private func heading(_ column: StandingsColumn) -> some View {
        Text(column.heading).font(.caption).foregroundStyle(.secondary).lineLimit(1)
    }
}

struct StandingsPanelView: View {
    let model: StandingsPanelModel
    let done: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0

    var body: some View {
        let stacks = StandingsColumn.stacks(width: width, typeSize: typeSize)
        return NavigationStack {
            List {
                // A stacked row names its own values.
                if !stacks { StandingsHeadingRow(rows: model.rows) }
                ForEach(model.rows) { StandingsRowView(row: $0, rows: model.rows, stacks: stacks) }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .navigationTitle(GameText.string("standings.title"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(GameText.string("common.done"), action: done).cancelActionHotkey()
                }
            }
        }
        // A `List` gives a Mac sheet no height of its own.
        .macSheetFloor()
    }
}

struct StandingsRowView: View {
    let row: StandingsPanelModel.Row
    /// Every row, so that each column is as wide as its widest.
    var rows: [StandingsPanelModel.Row] = []
    var stacks = false

    var body: some View {
        Group {
            if stacks { stacked } else { columns }
        }
        .fontWeight(row.isPlayer ? .bold : .regular)
        .accessibilityElement(children: .combine)
    }

    private var dot: some View {
        Circle()
            .fill(Color(hex: row.colourHex))
            .frame(width: 12, height: 12)
    }

    private var columns: some View {
        HStack(spacing: StandingsColumn.spacing) {
            dot
            // A long name shrinks: on a small phone it would otherwise break inside the word.
            SizedCell(contents: rows.map(\.name), alignment: .leading) { Text(row.name) }
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            SizedCell(contents: StandingsColumn.population.contents(of: rows)) {
                Text(row.population).accessibilityLabel(named(.population, row.population))
            }
            .fixedSize()
            .standingsCell(.population)
            SizedCell(contents: StandingsColumn.age.contents(of: rows), alignment: .leading) {
                Text(row.age).foregroundStyle(.secondary)
            }
            .minimumScaleFactor(0.5)
            .standingsCell(.age)
            SizedCell(contents: StandingsColumn.wealth.contents(of: rows)) {
                Text(row.wealth).accessibilityLabel(named(.wealth, row.wealth))
            }
            .fixedSize()
            .standingsCell(.wealth)
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                dot
                Text(row.name).lineLimit(1).minimumScaleFactor(0.6)
            }
            Text(verbatim: named(.population, row.population))
            // One long word at these sizes: it shrinks rather than break.
            Text(row.age).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.5)
            Text(verbatim: named(.wealth, row.wealth))
        }
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func named(_ column: StandingsColumn, _ value: String) -> String {
        "\(column.heading): \(value)"
    }
}

extension CityRootView {
    var standingsButton: some View {
        Button {
            standingsPresented = true
        } label: {
            Image(systemName: "trophy.fill")
                .hudIconFont()
                .hudRoundButtonFace()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("standings.title"))
    }
}

extension View {
    func standingsSheet(session: GameSession, isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            StandingsPanelView(model: StandingsPanelModel(world: session.world)) { isPresented.wrappedValue = false }
                .tvSheetWidth()
        }
    }
}

extension Color {
    /// A colour from "#RRGGBB".
    init(hex: String) {
        self.init(MinimapRGBA(hex: hex))
    }
}
