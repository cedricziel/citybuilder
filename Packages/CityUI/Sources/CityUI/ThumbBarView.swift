import CityCore
import SwiftUI

/// Build, Demolish, Road, Stocks, Pause and Speed under the thumb; Done and the categories while the
/// tray is open. A bar along the bottom in portrait, the left rail in landscape. Spec:
/// `platform-shells` / Thumb bar on iPhone.
struct ThumbBarView: View {
    let session: GameSession
    let layout: HUDLayout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private static let cornerRadius: CGFloat = 14

    private var isVertical: Bool {
        layout.placement == .leftRail
    }

    var body: some View {
        let resting = isVertical
            ? AnyLayout(VStackLayout(spacing: ThumbBarRow.spacing))
            : AnyLayout(HStackLayout(spacing: ThumbBarRow.spacing))
        let stack = session.buildRail.openDrawer == nil ? resting : AnyLayout(ThumbBarRow(isVertical: isVertical))
        stack {
            ForEach(session.swappingThumbBarItems, id: \.self) { button($0) }
            button(.pause)
                .overlay(alignment: isVertical ? .top : .leading) { separator }
                .pauseHotkeys()
            button(.speed)
        }
        .padding(4)
        .frame(width: isVertical ? layout.railWidth : nil)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .hudChromeTypeSize()
    }

    private func button(_ item: ThumbBarItem) -> some View {
        Button { tap(item) } label: {
            VStack(spacing: 2) {
                icon(item).frame(height: 30)
                if !isVertical {
                    Text(label(item))
                        .font(.system(size: 11, weight: .medium))
                        .tracking(-0.2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: isVertical ? 44 : 54)
            .background(highlight(isOn(item)))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(session.isThumbBarItemDisabled(item))
        .opacity(session.isThumbBarItemDisabled(item) ? 0.4 : 1)
        .accessibilityLabel(spokenLabel(item))
        .accessibilityAddTraits(isOn(item) ? .isSelected : [])
        .anchorPreference(key: ThumbButtonFrames.self, value: .bounds) { [item: $0] }
    }

    private func tap(_ item: ThumbBarItem) {
        // Animated, so an open tray glides to the category.
        withAnimation(PanelMotion.animation(reduceMotion: reduceMotion)) {
            session.tapThumbBar(item, holdsEarlyTaps: !voiceOver)
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(.separator)
            .frame(width: isVertical ? nil : 1, height: isVertical ? 1 : nil)
            .padding(isVertical ? .horizontal : .vertical, isVertical ? 6 : 8)
            .offset(x: isVertical ? 0 : -4.5, y: isVertical ? -4.5 : 0)
    }

    @ViewBuilder
    private func icon(_ item: ThumbBarItem) -> some View {
        switch item {
        case .build: art(BuildCategory.town.representative)
        case let .category(category): art(category.representative)
        case .road: art(.building(.road))
        case .stocks: art(.building(.warehouse))
        case .demolish: symbol("xmark").foregroundStyle(.red)
        case .done: symbol("chevron.down")
        case .pause: symbol(pauseButtonSymbolName(isPaused: session.isPaused))
        case .speed: Text(session.speed.label).font(.system(size: 17, weight: .semibold, design: .monospaced))
        }
    }

    private func art(_ item: BuildItem) -> some View {
        BuildingIconLoader.image(for: item, in: session.world.culture)
            .resizable()
            .interpolation(BuildingIconLoader.interpolation(for: item))
            .scaledToFit()
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 20, weight: .semibold))
    }

    private func label(_ item: ThumbBarItem) -> String {
        switch item {
        case .build: GameText.string("thumbBar.build")
        case .road: GameText.string("build.road")
        case .demolish: GameText.string("tool.demolish")
        case .stocks: GameText.string("thumbBar.stocks")
        case .done: GameText.string("common.done")
        case let .category(category): category.label
        case .pause: GameText.string(session.isPaused ? "pause.resume" : "commands.pause")
        case .speed: GameText.string("thumbBar.speed")
        }
    }

    private func spokenLabel(_ item: ThumbBarItem) -> String {
        item == .speed ? GameText.string("a11y.speed", session.speed.label) : label(item)
    }

    private func isOn(_ item: ThumbBarItem) -> Bool {
        switch item {
        case let .category(category): session.buildRail.highlightedCategory(armed: session.selectedTool) == category
        case .road: session.selectedTool == .place(.road)
        case .demolish: session.selectedTool == .demolish
        case .stocks: session.hud.isStocksTrayOpen
        // Filled while the game stands still.
        case .pause: session.isPaused
        case .build, .done, .speed: false
        }
    }

    @ViewBuilder
    private func highlight(_ isOn: Bool) -> some View {
        if isOn {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.18))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 1.5))
        }
    }
}

/// Where each button of the thumb bar is, for the tests of its room.
struct ThumbButtonFrames: PreferenceKey {
    static var defaultValue: [ThumbBarItem: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [ThumbBarItem: Anchor<CGRect>], nextValue: () -> [ThumbBarItem: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}
