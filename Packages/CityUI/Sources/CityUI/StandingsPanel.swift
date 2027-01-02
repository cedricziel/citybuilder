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
    case population, wealth

    /// Between the cells of a row, and no more than a small phone can spare.
    static let spacing: CGFloat = 8

    /// Whether a panel `width` wide names each value rather than head columns: at an accessibility
    /// size, and on a phone held upright above `.xxLarge`, where the columns leave too little for a name.
    static func stacks(width: CGFloat, typeSize: DynamicTypeSize) -> Bool {
        typeSize.isAccessibilitySize || (typeSize > .xxLarge && width < 500)
    }

    var heading: String {
        switch self {
        case .population: GameText.string("goalsPanel.residents")
        case .wealth: GameText.string("hud.money")
        }
    }

    func value(of row: StandingsPanelModel.Row) -> String {
        switch self {
        case .population: row.population
        case .wealth: row.wealth
        }
    }
}

extension EnvironmentValues {
    /// The font of the headings and the ages. Tests set a phone's size: a Mac's caption is smaller.
    @Entry var standingsCaption: Font = .caption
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

/// `shown`, as wide as its column's heading and widest value: every row lays out the same, so the columns line up.
private struct SizedCell<Shown: View>: View {
    let column: StandingsColumn
    let rows: [StandingsPanelModel.Row]
    @ViewBuilder let shown: Shown
    @Environment(\.standingsCaption) private var caption

    var body: some View {
        ZStack(alignment: .trailing) {
            // Bold, as the player's row is.
            Text(column.heading).font(caption).bold().hidden()
            ForEach(rows) { Text(column.value(of: $0)).bold().hidden() }
            shown
        }
        .lineLimit(1)
        .monospacedDigit()
        .fixedSize()
        .anchorPreference(key: StandingsCellFrames.self, value: .bounds) { [StandingsCellFrames.Cell(column: column, bounds: $0)] }
    }
}

/// What the columns hold.
struct StandingsHeadingRow: View {
    let rows: [StandingsPanelModel.Row]
    @Environment(\.standingsCaption) private var caption

    var body: some View {
        HStack(spacing: StandingsColumn.spacing) {
            Color.clear.frame(height: 1).frame(maxWidth: .infinity)
            ForEach(StandingsColumn.allCases, id: \.self) { column in
                SizedCell(column: column, rows: rows) {
                    Text(column.heading).font(caption).foregroundStyle(.secondary)
                }
            }
        }
        // Each value says to VoiceOver what it is.
        .accessibilityHidden(true)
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
    @Environment(\.standingsCaption) private var caption

    var body: some View {
        Group {
            if stacks { stacked } else { columns }
        }
        .fontWeight(row.isPlayer ? .bold : .regular)
        .accessibilityElement(children: .combine)
    }

    private static let dotWidth: CGFloat = 12

    private var dot: some View {
        Circle()
            .fill(Color(hex: row.colourHex))
            .frame(width: Self.dotWidth, height: Self.dotWidth)
    }

    /// A very long name shrinks, to 11 points at the least: on a small phone it would otherwise be cut.
    private var name: some View {
        Text(row.name).lineLimit(1).minimumScaleFactor(0.65)
    }

    private var age: some View {
        Text(row.age).font(caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.65)
    }

    private var columns: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: StandingsColumn.spacing) {
                dot
                name.frame(maxWidth: .infinity, alignment: .leading)
                ForEach(StandingsColumn.allCases, id: \.self) { column in
                    SizedCell(column: column, rows: rows) {
                        Text(column.value(of: row)).accessibilityLabel(named(column))
                    }
                }
            }
            // Under the name, and as wide as the row: an age is never cut.
            age.padding(.leading, Self.dotWidth + StandingsColumn.spacing)
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                dot
                name
            }
            age
            ForEach(StandingsColumn.allCases, id: \.self) { Text(verbatim: named($0)) }
        }
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func named(_ column: StandingsColumn) -> String {
        "\(column.heading): \(column.value(of: row))"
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
