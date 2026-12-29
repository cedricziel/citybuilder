import CityCore
import SwiftUI

/// Town, Gather, Craft and Decor, then Road and Demolish: a rail on the left edge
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
                    art: .item(category.representative),
                    hotkey: category.hotkey,
                    isOn: rail.highlightedCategory(armed: session.selectedTool) == category
                        && session.selectedTool != .place(.road)
                ) { session.pressRailItem(.category(category)) }
            }
            separator
            item(
                label: GameText.string("build.road"),
                art: .item(.building(.road)),
                hotkey: BuildRailModel.roadHotkey,
                isOn: session.selectedTool == .place(.road)
            ) { session.pressRailItem(.road) }
            item(
                label: GameText.string("tool.demolish"),
                art: .symbol("xmark", .red),
                hotkey: BuildRailModel.demolishHotkey,
                isOn: session.selectedTool == .demolish
            ) { session.pressRailItem(.demolish) }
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
        case item(BuildItem)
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
            .frame(maxWidth: isVertical ? .infinity : nil)
            .frame(width: isVertical ? nil : 76, height: layout.focusableHeight(58))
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
        case let .item(item):
            BuildingIconLoader.image(for: item, in: session.world.culture)
                .resizable()
                .interpolation(BuildingIconLoader.interpolation(for: item))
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

/// The open category's buildings or decorations with sprite, name, cost and lock.
struct BuildDrawerView: View {
    let session: GameSession
    @Binding var rail: BuildRailModel
    let layout: HUDLayout
    /// The height the drawer may take, header and padding included: the tiles scroll in what is left.
    var availableHeight: CGFloat = .infinity

    /// The header, its spacing and the card's padding around the scrolling tiles.
    private static let chromeHeight: CGFloat = 64
    private static let maxTilesHeight: CGFloat = 280
    private static let minTilesHeight: CGFloat = 96

    /// The eight decorations stand in two rows of four, as the canvas draws them.
    static func columns(for category: BuildCategory, layout: HUDLayout) -> Int {
        category == .decor ? 4 : layout.drawerColumns
    }

    static func tilesHeight(availableHeight: CGFloat) -> CGFloat {
        max(minTilesHeight, min(maxTilesHeight, availableHeight - chromeHeight))
    }

    var body: some View {
        if let category = rail.openDrawer, !session.isGameOver {
            let items = BuildCategory.items(in: category, isHidden: session.isHidden)
            let tileWidth: CGFloat = layout.isPhone ? 78 : 92
            let columnCount = Self.columns(for: category, layout: layout)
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
                        columns: Array(repeating: GridItem(.fixed(tileWidth), spacing: 6), count: columnCount),
                        spacing: 6
                    ) {
                        ForEach(items, id: \.self) { item in
                            switch item {
                            case let .building(kind): tile(kind)
                            case let .decoration(kind): tile(kind)
                            }
                        }
                    }
                }
                .frame(maxHeight: Self.tilesHeight(availableHeight: availableHeight))
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .fixedSize(horizontal: true, vertical: false)
            .parchmentPanel(cornerRadius: HUDMetrics.cornerRadius)
            .hudChromeTypeSize()
            .panelTransition(PanelMotion.drawerStyle(for: layout.placement))
        }
    }

    private func tile(_ kind: BuildingKind) -> some View {
        let locked = session.isLocked(kind)
        let showsPrice = !locked && session.islandElsewhere(for: kind) == nil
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
                    .foregroundStyle(showsPrice ? Parchment.paper : Parchment.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 5)
                    .background(showsPrice ? Parchment.ink : Color.clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            // A two-line caption makes its whole row that tall.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
        .background(GeometryReader { proxy in
            Color.clear.preference(key: BuildDrawerTileFramesKey.self, value: [.building(kind): proxy.frame(in: .global)])
        })
    }

    private func tile(_ kind: DecorationKind) -> some View {
        let isArmed = session.selectedTool == .decorate(kind)
        let price = HUDViewModel.formatMoney(kind.price)
        return Button {
            rail.arm(.decoration(kind), in: session)
        } label: {
            VStack(spacing: 2) {
                BuildingIconLoader.image(for: kind, in: session.world.culture)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 46, alignment: .bottom)
                Text(kind.displayName)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(price)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Parchment.paper)
                    .padding(.horizontal, 5)
                    .background(Parchment.ink, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .parchmentTile(isArmed: isArmed)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.displayName)
        .accessibilityValue(price)
        .background(GeometryReader { proxy in
            Color.clear.preference(key: BuildDrawerTileFramesKey.self, value: [.decoration(kind): proxy.frame(in: .global)])
        })
    }

    /// The good a building makes, shown in its tile's corner; nil without
    /// a recipe. Spec: `platform-shells` / Drawer tiles show what they make.
    static func badge(for kind: BuildingKind) -> Good? {
        RecipeSummary(kind: kind)?.outputs.first?.good
    }

    /// What VoiceOver reads for a drawer tile: its name, marked when
    /// locked, and the caption the tile shows, inside a sentence. Spec: `platform-shells` /
    /// Locked palette entries.
    @MainActor
    static func tileAccessibility(for kind: BuildingKind, in session: GameSession) -> (label: String, value: String) {
        let name = BuildTool.place(kind).displayName
        let value = session.islandElsewhere(for: kind).map { GameText.string("placement.onIsland.spoken", $0) }
        return (session.isLocked(kind) ? "\(name), locked" : name, value ?? session.drawerCaption(for: kind))
    }
}

/// Where the drawer's tiles lie, for its layout test.
struct BuildDrawerTileFramesKey: PreferenceKey {
    static let defaultValue: [BuildItem: CGRect] = [:]

    static func reduce(value: inout [BuildItem: CGRect], nextValue: () -> [BuildItem: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension GameSession {
    /// What the rail's button and its key do: as the thumb bar, but a category also closes on
    /// its second press. The Mac's key monitor hears the keys while the route bar stands in the
    /// rail's place.
    func pressRailItem(_ item: ThumbBarItem) {
        guard !isThumbBarItemDisabled(item), routeAuthoring == nil else { return }
        if case let .category(category) = item {
            withBuildRail { $0.toggle(category) }
        } else {
            tapThumbBar(item, holdsEarlyTaps: false)
        }
    }
}
