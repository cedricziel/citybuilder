import CityCore
import SwiftUI

/// Town, Gather and Craft, then Road and Demolish: a rail on the left edge
/// in landscape, a dock along the bottom in portrait. Spec:
/// `platform-shells` / Build categories, rail and drawers. The iPhone has its `ThumbBarView`.
struct BuildRailView: View {
    let session: GameSession
    @Binding var rail: BuildRailModel
    let layout: HUDLayout

    private var isVertical: Bool {
        layout.placement == .leftRail
    }

    var body: some View {
        let stack = isVertical
            ? AnyLayout(VStackLayout(spacing: 2))
            : AnyLayout(HStackLayout(spacing: 2))
        stack {
            ForEach(BuildCategory.allCases, id: \.self) { category in
                item(
                    label: category.label,
                    art: .building(category.representative),
                    hotkey: category.hotkey,
                    isOn: rail.highlightedCategory(armed: session.selectedTool) == category
                        && session.selectedTool != .place(.road)
                ) { rail.toggle(category) }
            }
            separator
            item(
                label: GameText.string("build.road"),
                art: .building(.road),
                hotkey: BuildRailModel.roadHotkey,
                isOn: session.selectedTool == .place(.road)
            ) { rail.armPathTool(.place(.road), in: session) }
            item(
                label: GameText.string("tool.demolish"),
                art: .symbol("xmark", .red),
                hotkey: BuildRailModel.demolishHotkey,
                isOn: session.selectedTool == .demolish
            ) { rail.armPathTool(.demolish, in: session) }
        }
        .padding(4)
        .disabled(session.isGameOver)
        .opacity(session.isGameOver ? 0.4 : 1)
        .frame(width: isVertical ? layout.railWidth : nil)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous))
        .hudChromeTypeSize()
    }

    @ViewBuilder
    private var separator: some View {
        if isVertical {
            Divider().padding(.horizontal, 6).padding(.vertical, 4)
        } else {
            Divider().frame(height: 40).padding(.horizontal, 2)
        }
    }

    enum Art {
        case building(BuildingKind)
        case symbol(String, Color)
    }

    private func item(
        label: String,
        art: Art,
        hotkey: Character,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                artView(art).frame(height: 30)
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            // A dock entry narrows with a window too narrow for five.
            .frame(maxWidth: isVertical ? .infinity : 76)
            .frame(height: layout.focusableHeight(58))
            .overlay(alignment: .topTrailing) {
                if layout.showsHotkeys {
                    Text(String(hotkey).uppercased())
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 3)
                        .padding(.trailing, 4)
                }
            }
            .background(highlight(isOn))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .hotkey(KeyEquivalent(hotkey))
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder
    private func artView(_ art: Art) -> some View {
        switch art {
        case let .building(kind):
            BuildingIconLoader.image(for: kind)
                .resizable()
                .interpolation(BuildingIconLoader.interpolation(for: kind))
                .scaledToFit()
        case let .symbol(name, color):
            Image(systemName: name)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color)
        }
    }

    @ViewBuilder
    private func highlight(_ isOn: Bool) -> some View {
        if isOn {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.accentColor.opacity(0.18))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.accentColor, lineWidth: 1.5))
        }
    }
}

/// The open category's buildings with sprite, name, cost and lock.
struct BuildDrawerView: View {
    let session: GameSession
    @Binding var rail: BuildRailModel
    let layout: HUDLayout
    /// The height the drawer may take, header and padding included: the tiles scroll in what is left.
    var availableHeight: CGFloat = .infinity
    /// The width the drawer may take, padding included.
    var availableWidth: CGFloat = .infinity

    /// The header, its spacing and the card's padding around the scrolling tiles.
    private static let chromeHeight: CGFloat = 64
    private static let maxTilesHeight: CGFloat = 280
    private static let minTilesHeight: CGFloat = 96
    private static let padding: CGFloat = 10
    private static let tileSpacing: CGFloat = 6

    /// 92 points (78 on a phone), less where `columns` of them do not fit `availableWidth`.
    static func tileWidth(availableWidth: CGFloat, columns: Int, isPhone: Bool) -> CGFloat {
        let fitting = (availableWidth - 2 * padding - CGFloat(columns - 1) * tileSpacing) / CGFloat(columns)
        return min(isPhone ? 78 : 92, fitting.rounded(.down))
    }

    static func tilesHeight(availableHeight: CGFloat) -> CGFloat {
        max(minTilesHeight, min(maxTilesHeight, availableHeight - chromeHeight))
    }

    var body: some View {
        if let category = rail.openDrawer, !session.isGameOver {
            let kinds = BuildCategory.kinds(in: category, isHidden: session.isHidden)
            let columnCount = layout.drawerColumns
            let tileWidth = Self.tileWidth(availableWidth: availableWidth, columns: columnCount, isPhone: layout.isPhone)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(category.label).font(Parchment.title())
                    Spacer()
                    Button { rail.close() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 32, height: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(GameText.string("common.close"))
                }
                .padding(.horizontal, 4)
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(tileWidth), spacing: Self.tileSpacing), count: columnCount),
                        spacing: Self.tileSpacing
                    ) {
                        ForEach(kinds, id: \.self) { kind in
                            tile(kind)
                        }
                    }
                    // A long name's ideal width must not widen a narrowed column.
                    .frame(width: CGFloat(columnCount) * tileWidth + CGFloat(columnCount - 1) * Self.tileSpacing)
                }
                .frame(maxHeight: Self.tilesHeight(availableHeight: availableHeight))
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Self.padding)
            .fixedSize(horizontal: true, vertical: false)
            .parchmentPanel(cornerRadius: HUDMetrics.cornerRadius)
            .hudChromeTypeSize()
            .panelTransition(PanelMotion.drawerStyle(for: layout.placement))
        }
    }

    private func tile(_ kind: BuildingKind) -> some View {
        let locked = session.isLocked(kind)
        let isArmed = session.selectedTool == .place(kind)
        let name = BuildTool.place(kind).displayName
        let accessibility = Self.tileAccessibility(for: kind, in: session)
        return Button {
            rail.arm(kind, in: session)
        } label: {
            VStack(spacing: 2) {
                BuildingIconLoader.image(for: kind)
                    .resizable()
                    .interpolation(BuildingIconLoader.interpolation(for: kind))
                    .scaledToFit()
                    .frame(height: 46, alignment: .bottom)
                HStack(spacing: 3) {
                    if locked {
                        Image(systemName: "lock.fill").font(.system(size: 9))
                    }
                    Text(name).lineLimit(1).minimumScaleFactor(0.7)
                }
                .font(.system(size: 11, weight: .semibold))
                // Two lines at most and a word never breaks: "Needs Cultivation" wraps at its space
                // and shrinks until the longer word fits the tile.
                Text(session.drawerCaption(for: kind))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(locked ? Parchment.ink : Parchment.paper)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 5)
                    .background(locked ? Color.clear : Parchment.ink, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .parchmentTile(isArmed: isArmed)
            .overlay(alignment: .topTrailing) {
                if let good = Self.badge(for: kind) {
                    GoodIcon(good: good, size: 14).modifier(TileBadgeDisc())
                }
            }
            .opacity(locked ? 0.5 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityLabel(accessibility.label)
        .accessibilityValue(accessibility.value)
    }

    /// The good a building makes, shown in its tile's corner; nil without
    /// a recipe. Spec: `platform-shells` / Drawer tiles show what they make.
    static func badge(for kind: BuildingKind) -> Good? {
        RecipeSummary(kind: kind)?.outputs.first?.good
    }

    /// What VoiceOver reads for a drawer tile: its name, marked when
    /// locked, and the caption the tile shows. Spec: `platform-shells` /
    /// Locked palette entries.
    @MainActor
    static func tileAccessibility(for kind: BuildingKind, in session: GameSession) -> (label: String, value: String) {
        let name = BuildTool.place(kind).displayName
        return (session.isLocked(kind) ? "\(name), locked" : name, session.drawerCaption(for: kind))
    }
}
