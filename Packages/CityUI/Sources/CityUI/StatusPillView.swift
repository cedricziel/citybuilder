import CityCore
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// The running device's idiom, for `HUDLayout`.
@MainActor
enum HUDMetrics {
    static var idiom: HUDIdiom {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .phone ? .phone : .pad
        #elseif os(tvOS)
        .tv
        #else
        .mac
        #endif
    }

    static func layout(for size: CGSize) -> HUDLayout {
        HUDLayout.make(size: size, idiom: idiom)
    }

    static let cornerRadius: CGFloat = 12
    /// The handoff's `fill` token: rgba(120,120,128,.2) light, .36 dark.
    static let fill = Color(red: 120 / 255, green: 120 / 255, blue: 128 / 255).opacity(0.28)
}

extension View {
    func settingsSheet(isPresented: Binding<Bool>, content: (() -> AnyView)?) -> some View {
        sheet(isPresented: isPresented) {
            if let content {
                content().tapSafeSwitches().hudSheetDetents()
            }
        }
    }

    /// Phone sheets open at 62% height. Spec: the HUD handoff, Sheets.
    /// Apple TV sheets get the TV width.
    func hudSheetDetents() -> some View {
        #if os(iOS)
        modifier(PhoneSheetDetents())
        #elseif os(tvOS)
        tvSheetWidth()
        #else
        macSheetFloor()
        #endif
    }

    /// Mac sheets size to their content, and a `List` has none, so they get
    /// a floor.
    func macSheetFloor() -> some View {
        #if os(macOS)
        frame(minWidth: 420, idealWidth: 480, minHeight: 360, idealHeight: 520)
        #else
        self
        #endif
    }
}

extension EnvironmentValues {
    /// The idiom that the HUD under a sheet lays out as. Nil outside a game, where the device's counts.
    @Entry var hudSheetIdiom: HUDIdiom?
}

#if os(iOS)
private struct PhoneSheetDetents: ViewModifier {
    @Environment(\.hudSheetIdiom) private var idiom

    func body(content: Content) -> some View {
        content.presentationDetents((idiom ?? HUDMetrics.idiom) == .phone ? [.fraction(0.62), .large] : [.large])
    }
}
#endif

/// Date, money, population, island and speed in one capsule; on iPhone a row without
/// controls. Spec: `platform-shells` / Status pill and stocks tray, Top row on iPhone.
struct StatusPillView: View {
    let hud: HUDViewModel
    let session: GameSession
    let layout: HUDLayout
    let onTogglePause: () -> Void
    @Environment(\.dynamicTypeSize) var typeSize
    private let labels = LayoutDecisions.decisions(for: .compact).labels

    var body: some View {
        if layout.isPhone {
            phoneRow
        } else if layout.idiom == .pad {
            // A tight bar keeps the island's name readable: the date gives up its words first.
            ViewThatFits(in: .horizontal) {
                capsule(showsDateText: true)
                capsule(showsDateText: false)
            }
        } else if layout.idiom == .mac {
            // A tight bar closes up to the iPad's spacing before anything else gives way.
            ViewThatFits(in: .horizontal) {
                capsule(showsDateText: true)
                capsule(showsDateText: true, spacing: 14)
            }
        } else {
            capsule(showsDateText: true)
        }
    }

    private func capsule(showsDateText: Bool, spacing tight: CGFloat? = nil) -> some View {
        HStack(spacing: tight ?? spacing) {
            if !hud.dateText.isEmpty {
                date(showsText: showsDateText)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityLabel(GameText.string("a11y.date", hud.dateText))
            }
            // Money never shrinks. On a tight bar an iPad's island name gives way first, a Mac's population caption.
            stat(GameText.string("hud.money"), Text(hud.formattedMoney).monospaced())
                .fixedSize()
            populationStat
                .layoutPriority(1)
            if let name = hud.currentIslandName {
                islandButton(name)
                    .layoutPriority(layout.idiom == .mac ? 2 : 0)
            }
            SpeedControlView(session: session, layout: layout, onTogglePause: onTogglePause)
        }
        .padding(.leading, 16)
        .padding([.trailing, .vertical], 3)
        .frame(height: layout.controlHeight)
        .background(.thinMaterial, in: Capsule())
    }

    @ViewBuilder
    private func date(showsText: Bool) -> some View {
        let label = Label {
            Text(hud.dateText).font(.system(size: 12, weight: .semibold))
        } icon: {
            // One width on iPad, or a full bar changes rows at nightfall: sunrise and sunset are 22 pt wide.
            Image(systemName: hud.timeOfDaySymbol).font(.system(size: 14))
                .frame(width: layout.idiom == .pad ? 22 : nil)
        }
        if showsText {
            // Offered an equal share beside a longer island name, the words would truncate with room to spare.
            label.fixedSize(horizontal: shrinksInOrder, vertical: false)
        } else {
            label.labelStyle(.iconOnly)
        }
    }

    /// An iPad's and a Mac's bar choose what gives way: never the date's words or a figure half shown.
    private var shrinksInOrder: Bool {
        layout.idiom == .pad || layout.idiom == .mac
    }

    /// The iPad's is a little tighter than the Mac's, so that the bar fits an iPad mini.
    private var spacing: CGFloat {
        layout.idiom == .pad ? 14 : 18
    }

    /// On a full iPad or Mac bar the caption gives way to a symbol; the figure never does.
    @ViewBuilder
    private var populationStat: some View {
        let name = GameText.string("hud.population")
        let value = Text(verbatim: "\(hud.population)").monospaced()
        if shrinksInOrder {
            stat(value.fixedSize()) {
                ViewThatFits(in: .horizontal) {
                    Self.caption(name).fixedSize()
                    Image(systemName: "person.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(name)
                }
                .frame(height: 12)
            }
        } else {
            stat(name, value)
        }
    }

    private static func caption(_ text: String) -> some View {
        Text(text.uppercased(with: Language.current.locale))
            .font(.system(size: 10))
            .tracking(0.3)
            .foregroundStyle(.secondary)
    }

    func stat(_ label: String, _ value: Text, valueSize: CGFloat = 15) -> some View {
        stat(value, valueSize: valueSize) { Self.caption(label) }
    }

    private func stat(_ value: some View, valueSize: CGFloat = 15, @ViewBuilder caption: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            caption()
            value.font(.system(size: valueSize, weight: .semibold))
        }
        .lineLimit(labels.statValueLineLimit)
        .minimumScaleFactor(labels.minimumScaleFactor)
        .accessibilityElement(children: .combine)
    }

    /// Room for a few letters of the island's name. With less, the name is left out.
    static let islandNameFloor: CGFloat = 40

    /// What a Mac's bar keeps for the island's name before More takes another
    /// menu: most names whole.
    static let islandNameRoom: CGFloat = 90

    /// On a full bar only the chevron is left, which still opens the tray.
    @ViewBuilder
    private func islandName(_ name: String) -> some View {
        let label = stat(GameText.string("hud.island"), Text(name))
            .foregroundStyle(.primary)
        if shrinksInOrder {
            LegibleOrHidden(minimumWidth: Self.islandNameFloor) { label }
        } else {
            label
        }
    }

    private func islandButton(_ name: String) -> some View {
        Button(action: session.toggleStocks) {
            HStack(spacing: 6) {
                islandName(name)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(hud.isStocksTrayOpen ? 180 : 0))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .accessibilityLabel(GameText.string("a11y.islandStocks", name))
        .accessibilityValue(hud.isStocksTrayOpen ? GameText.string("a11y.shown") : GameText.string("a11y.hidden"))
    }
}

/// Pause plus 1×, 2× and 3×. Choosing a speed resumes. The iPhone has its own on the thumb bar.
/// Spec: `platform-shells` / Game speed.
struct SpeedControlView: View {
    let session: GameSession
    let layout: HUDLayout
    let onTogglePause: () -> Void

    private var height: CGFloat {
        layout.controlHeight - 6
    }

    private var buttonSize: CGFloat {
        height - 6
    }

    var body: some View {
        HStack(spacing: 2) {
            Button(action: onTogglePause) {
                Image(systemName: pauseButtonSymbolName(isPaused: session.isPaused))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(session.isPaused ? Color.white : Color.primary)
                    .frame(minWidth: buttonSize, minHeight: buttonSize)
                    .background(session.isPaused ? Color.accentColor : Color.clear, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(session.isPaused ? GameText.string("pause.resume") : GameText.string("commands.pause"))
            .pauseHotkeys()
            ForEach(GameSpeed.allCases, id: \.self) { speed in
                segment(speed.label, isOn: !session.isPaused && session.speed == speed) {
                    session.choose(speed: speed)
                }
                .accessibilityLabel(GameText.string("a11y.speed", speed.label))
                .accessibilityAddTraits(session.speed == speed ? .isSelected : [])
            }
        }
        .padding(3)
        .frame(height: height)
        .fixedSize(horizontal: true, vertical: false)
        .background(.thinMaterial, in: Capsule())
    }

    private func segment(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: isOn ? .bold : .semibold, design: .monospaced))
                .foregroundStyle(isOn ? Color.primary : Color.secondary)
                .padding(.horizontal, 8)
                .frame(minWidth: buttonSize, minHeight: buttonSize)
                .background(isOn ? HUDMetrics.fill : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// How many columns of good chips the stocks tray shows, and how wide it
/// is, so it fits beside the minimap. Spec: `platform-shells` / Minimap
/// layout.
enum StocksTrayLayout {
    static let columnWidth: CGFloat = 96
    static let spacing: CGFloat = 14
    static let padding: CGFloat = 14

    static func columns(fitting width: CGFloat, isPhone: Bool, chips: Int) -> Int {
        let fit = Int((width - padding * 2 + spacing) / (columnWidth + spacing))
        return max(1, min(isPhone ? 3 : 6, chips, fit))
    }

    static func width(columns: Int) -> CGFloat {
        CGFloat(columns) * columnWidth + CGFloat(max(columns - 1, 0)) * spacing + padding * 2
    }
}

/// The current island's stocks under the pill. Spec: `platform-shells` /
/// Status pill and stocks tray.
struct StocksTrayView: View {
    let hud: HUDViewModel
    let layout: HUDLayout
    /// The width the tray may take; it drops columns to fit.
    let maxWidth: CGFloat

    var body: some View {
        let chips = hud.stocksTray
        if !chips.isEmpty {
            let count = StocksTrayLayout.columns(fitting: maxWidth, isPhone: layout.isPhone, chips: chips.count)
            let columns = Array(
                repeating: GridItem(
                    .fixed(StocksTrayLayout.columnWidth), spacing: StocksTrayLayout.spacing, alignment: .leading
                ),
                count: count
            )
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: GameText.string(
                    "hud.stocksHeader",
                    hud.currentIslandName ?? GameText.string("hud.island"),
                    GameText.string("count.good", chips.count)
                ).uppercased(with: Language.current.locale))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                    ForEach(chips, id: \.good) { chip in
                        let name = chip.good.displayName
                        HStack(spacing: 6) {
                            GoodChipView(good: chip.good, text: "\(chip.count)")
                            Text(name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(String("\(name) \(chip.count)"))
                    }
                }
            }
            .padding(.horizontal, StocksTrayLayout.padding)
            .padding(.vertical, 10)
            .frame(width: StocksTrayLayout.width(columns: count), alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous))
            .measuringHUDPanel()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(GameText.string("a11y.islandStocksTitle"))
        }
    }
}

/// A good's icon and a count, such as wood 42 or planks 18/4.
struct GoodChipView: View {
    let good: Good
    let text: String
    var color: Color = .primary
    /// Hover text; the good's name when nil.
    var help: String?

    nonisolated static let iconWidth: CGFloat = 16
    nonisolated static let iconGap: CGFloat = 4

    var body: some View {
        HStack(spacing: Self.iconGap) {
            GoodIconLoader.image(for: good)
                .resizable()
                .interpolation(GoodIconLoader.interpolation)
                .frame(width: Self.iconWidth, height: Self.iconWidth)
            Text(text)
                .font(.system(.caption, design: .monospaced))
                .fontWeight(.semibold)
                .foregroundStyle(color)
        }
        .fixedSize()
        .help(help ?? good.displayName)
        .accessibilityElement(children: .combine)
    }
}
