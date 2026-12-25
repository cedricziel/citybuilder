import SwiftUI

// The iPhone's top bar: a 44-point row without controls, then the menus. Spec:
// `platform-shells` / Top row on iPhone, Menus that do not fit fold into More.

/// The row at the left, the menus at the right: More in portrait, buttons in landscape.
/// The row is offered what the menus leave, so its labels shrink and they stay on screen.
struct PhoneTopBar<Row: View, Menus: View>: View {
    let row: Row
    let menus: Menus

    var body: some View {
        HStack(alignment: .top, spacing: HUDMenuRow.spacing) {
            row.frame(maxWidth: .infinity, alignment: .leading)
            menus.environment(\.hudRoundButtonSide, HUDMenuRow.side)
        }
    }
}

/// The HUD's menus, in the order the row shows them and More lists them. A row
/// that runs out of room folds from the end.
enum HUDMenu: CaseIterable {
    case orders, goals, routes, research, standings, statistics, minimap, firstSteps, settings
}

/// The landscape row of menu buttons beside the top row.
enum HUDMenuRow {
    static let side = EventChipLayout.minimumTapSide
    static let spacing: CGFloat = 8
    /// The top row's width in landscape.
    static let statusWidth: CGFloat = 326

    static func freeWidth(barWidth: CGFloat) -> CGFloat {
        barWidth - statusWidth - spacing
    }

    /// The leading menus that fit `width`, and those More lists. Where not all fit,
    /// More takes the last place.
    static func split<Menu>(_ menus: [Menu], width: CGFloat) -> (row: [Menu], more: [Menu]) {
        let places = max(0, Int((width + spacing) / (side + spacing)))
        guard menus.count > places else { return (menus, []) }
        let kept = max(places - 1, 0)
        return (Array(menus.prefix(kept)), Array(menus.dropFirst(kept)))
    }
}

/// What the top row shows, left to right.
enum TopRowStat {
    case money, population, island, date

    /// Large text leaves no room for the date; VoiceOver still reads it.
    @MainActor
    static func shown(for hud: HUDViewModel, typeSize: DynamicTypeSize) -> [TopRowStat] {
        var stats: [TopRowStat] = [.money, .population]
        if hud.currentIslandName != nil { stats.append(.island) }
        if !typeSize.isAccessibilitySize, !hud.dateText.isEmpty { stats.append(.date) }
        return stats
    }

    @MainActor
    static func spokenLabel(for hud: HUDViewModel, namesIsland: Bool = true) -> String {
        var parts = [
            "\(GameText.string("hud.money")) \(hud.formattedMoney)",
            hud.formattedPopulation
        ]
        if namesIsland, let name = hud.currentIslandName { parts.append("\(GameText.string("hud.island")) \(name)") }
        if !hud.dateText.isEmpty { parts.append(GameText.string("a11y.date", hud.dateText)) }
        return parts.joined(separator: ", ")
    }
}

extension StatusPillView {
    /// Money never shortens; the island's name gives way first. On a narrow row the
    /// figures are a point smaller, so more of the name stays.
    var phoneRow: some View {
        let width = layout.placement == .leftRail ? HUDMenuRow.statusWidth : nil
        return ViewThatFits(in: .horizontal) {
            phoneStats(valueSize: 15, padding: 14)
            phoneStats(valueSize: 14, padding: 12)
        }
        .frame(minWidth: width, maxWidth: width ?? .infinity)
        .frame(height: layout.controlHeight)
        .background(.thinMaterial, in: Capsule())
        .modifier(SpokenTopRow(label: opensList ? nil : TopRowStat.spokenLabel(for: hud)))
    }

    /// Only in portrait: in landscape the list has a button of its own.
    private var opensList: Bool {
        layout.foldsMenus && session.islandNameOpensList
    }

    private func openList() {
        session.isRoutesPresented = true
    }

    /// The whole height of the row is the button's.
    private func listButton(valueSize: CGFloat) -> some View {
        Button(action: openList) {
            HStack(spacing: 4) {
                stat(GameText.string("hud.island"), Text(hud.currentIslandName ?? ""), valueSize: valueSize)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(height: layout.controlHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("ships.title"))
        .accessibilityValue(hud.currentIslandName ?? "")
    }

    /// Where the name is a button, the money's element reads the other figures, so
    /// that the button's element stays on the name.
    @ViewBuilder
    private func spokenStat(_ item: TopRowStat, valueSize: CGFloat) -> some View {
        let stat = phoneStat(item, valueSize: valueSize)
        if !opensList || item == .island {
            stat
        } else if item == .money {
            stat
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(TopRowStat.spokenLabel(for: hud, namesIsland: false))
        } else {
            stat.accessibilityHidden(true)
        }
    }

    /// The captions share a baseline, whatever a shrunk name's height.
    private func phoneStats(valueSize: CGFloat, padding: CGFloat) -> some View {
        let stats = TopRowStat.shown(for: hud, typeSize: typeSize)
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(stats, id: \.self) { item in
                if item != stats.first { Spacer(minLength: 8) }
                spokenStat(item, valueSize: valueSize).layoutPriority(item == .island ? 1 : 2)
            }
        }
        .padding(.horizontal, padding)
    }

    @ViewBuilder
    private func phoneStat(_ item: TopRowStat, valueSize: CGFloat) -> some View {
        switch item {
        case .money:
            stat(GameText.string("hud.money"), Text(hud.formattedMoney).monospaced(), valueSize: valueSize).fixedSize()
        case .population:
            stat(GameText.string("hud.population"), Text(verbatim: "\(hud.population)").monospaced(), valueSize: valueSize)
        case .island:
            if opensList {
                listButton(valueSize: valueSize)
            } else {
                stat(GameText.string("hud.island"), Text(hud.currentIslandName ?? ""), valueSize: valueSize)
            }
        case .date:
            stat(GameText.string("hud.date"), Text(hud.dateText), valueSize: valueSize)
        }
    }
}

/// One label for the whole row. Without one, the row's own elements are read.
private struct SpokenTopRow: ViewModifier {
    let label: String?

    func body(content: Content) -> some View {
        if let label {
            content.accessibilityRepresentation { Text(label) }
        } else {
            content
        }
    }
}
