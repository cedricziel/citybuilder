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

struct StandingsPanelView: View {
    let model: StandingsPanelModel
    let done: () -> Void

    var body: some View {
        NavigationStack {
            List(model.rows) { StandingsRowView(row: $0) }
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

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(hex: row.colourHex))
                .frame(width: 12, height: 12)
            // A long name shrinks: on a small phone it would otherwise break inside the word.
            Text(row.name).lineLimit(1).minimumScaleFactor(0.6)
            Spacer()
            Text(row.population).monospacedDigit().fixedSize()
            Text(row.age).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
            Text(row.wealth).monospacedDigit().fixedSize()
        }
        .fontWeight(row.isPlayer ? .bold : .regular)
        .accessibilityElement(children: .combine)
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
