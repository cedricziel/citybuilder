import CityCore
import SwiftUI

/// The port's "Bring home" lines and buttons. It knows nothing about the
/// callout around it, so a docked callout can hold it unchanged.
struct PortHomeSectionView: View {
    let section: PortHomeSection
    let onBring: (Good) -> Void
    let onStop: (RouteID) -> Void
    let onShow: (PortHomeSection.ShowMe) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let voyage = section.voyage {
                sailing(voyage)
            }
            if let heading = section.heading {
                Text(heading).font(.caption.weight(.semibold))
            }
            if let message = section.message {
                Text(message).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            if let showMe = section.showMe {
                Button { onShow(showMe) } label: {
                    Text(showMe.title).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                .buttonStyle(PortButtonStyle(isPrimary: true))
            }
            if let main = section.main {
                // "Other goods" stands beside the main button where both fit on one line.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { choices(main, isOneLine: true) }
                    VStack(spacing: 8) { choices(main, isOneLine: false) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sailing(_ voyage: PortHomeSection.Voyage) -> some View {
        // Beside the text, "Stop" squeezes it until words break at the larger sizes.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            HStack(spacing: 8) {
                GoodIcon(good: voyage.good, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(voyage.title).font(.subheadline.weight(.semibold))
                    Text(voyage.detail).font(.caption)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            Button(GameText.string("home.stop")) { onStop(voyage.route) }
                .buttonStyle(PortButtonStyle(isPrimary: false))
                .accessibilityLabel(voyage.stopSpoken)
                .disabled(voyage.isStopping)
        }
        .padding(.leading, 8)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(Parchment.raised.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private func choices(_ main: PortHomeSection.Choice, isOneLine: Bool) -> some View {
        Button { onBring(main.good) } label: {
            HStack(spacing: 8) {
                GoodIcon(good: main.good, size: 24)
                if isOneLine {
                    Text(main.title).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(main.waiting).font(.caption).lineLimit(1)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(main.title)
                        Text(main.waiting).font(.caption)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PortButtonStyle(isPrimary: true))
        .accessibilityLabel(main.spoken)
        if !section.others.isEmpty {
            Menu {
                ForEach(section.others) { choice in
                    Button(choice.menuTitle) { onBring(choice.good) }
                }
            } label: {
                Text(l10n: "home.otherGoods").lineLimit(1).frame(maxWidth: isOneLine ? nil : .infinity)
            }
            .menuStyle(.button)
            .buttonStyle(PortButtonStyle(isPrimary: false))
        }
    }
}

/// Green for the next step, paper for the rest; both at least 44 points tall.
struct PortButtonStyle: ButtonStyle {
    static let green = Color(rgb: 0x1F7A37)
    static let minHeight: CGFloat = 44

    let isPrimary: Bool
    /// Off, its label says why: it turns grey in dark ink, where a faded label can't be read.
    var saysWhyOff = false

    func makeBody(configuration: Configuration) -> some View {
        PortButtonBody(configuration: configuration, isPrimary: isPrimary, saysWhyOff: saysWhyOff)
    }
}

private struct PortButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let isPrimary: Bool
    let saysWhyOff: Bool
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    private var isGrey: Bool {
        saysWhyOff && !isEnabled
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minWidth: PortButtonStyle.minHeight, minHeight: PortButtonStyle.minHeight)
            .foregroundStyle(isGrey ? Parchment.soft : isPrimary ? Color.white : Parchment.ink)
            .background(isGrey ? Parchment.sunk : isPrimary ? PortButtonStyle.green : Parchment.raised, in: shape)
            .overlay(shape.strokeBorder(Parchment.edge.opacity(isPrimary ? 0 : 0.55), lineWidth: 1))
            .contentShape(shape)
            .opacity(configuration.isPressed || !isEnabled && !isGrey ? 0.65 : 1)
            // The remote's focus has to show on Apple TV.
            .scaleEffect(isFocused ? 1.06 : 1)
    }
}

/// The parts of a banner a layout test measures.
enum BannerPart: Hashable {
    case card, title, text, cross
}

struct BannerParts: PreferenceKey {
    static var defaultValue: [BannerPart: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [BannerPart: Anchor<CGRect>], nextValue: () -> [BannerPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

private extension View {
    func bannerPart(_ part: BannerPart) -> some View {
        anchorPreference(key: BannerParts.self, value: .bounds) { [part: $0] }
    }
}

/// A banner on parchment above the bottom controls, with its buttons. It
/// takes no focus and is read out as it appears.
struct ParchmentBannerView<Buttons: View>: View {
    let title: String
    let text: String
    let identifier: String
    var icon: Image?
    /// Shows a cross that closes the banner.
    var onClose: (() -> Void)?
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    icon?.resizable().scaledToFit().frame(width: 34, height: 32).accessibilityHidden(true)
                    Text(title).font(Parchment.title()).bannerPart(.title)
                }
                // Only the title makes room for the cross; the text below runs the full width.
                .padding(.trailing, onClose == nil ? 0 : 36)
                Text(text).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading).bannerPart(.text)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            // The cross hangs on the card's corner, however short the words are.
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topTrailing) {
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark").font(.subheadline.weight(.bold)).frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(GameText.string("common.close"))
                    .bannerPart(.cross)
                    .offset(x: 8, y: -8)
                }
            }
            buttons
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .frame(maxWidth: RouteBannerView.maxWidth)
        .parchmentPanel()
        .transformAnchorPreference(key: BannerParts.self, value: .bounds) { $0[.card] = $1 }
        .hudChromeTypeSize()
        .measuringHUDPanel()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
        .onAppear { AccessibilityNotification.Announcement("\(title). \(text)").post() }
    }
}

/// The banner of a new home route.
struct RouteBannerView: View {
    static let maxWidth: CGFloat = 420

    let banner: RouteBanner
    let onFollow: () -> Void
    let onUndo: () -> Void

    var body: some View {
        ParchmentBannerView(title: banner.title, text: banner.text, identifier: "route.banner") {
            if banner.undo != nil {
                HStack(spacing: 8) {
                    Button(action: onFollow) {
                        Text(l10n: "routeBanner.follow").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PortButtonStyle(isPrimary: true))
                    Button(GameText.string("routeBanner.undo"), action: onUndo)
                        .buttonStyle(PortButtonStyle(isPrimary: false))
                }
            }
        }
    }
}

/// The question, the thanks, the idle ship, the family that fell back, the winter ahead
/// or the settlers' landing.
struct SailingNoteView: View {
    let note: SailingNote
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        ParchmentBannerView(
            title: note.title, text: note.text, identifier: "sailing.note", icon: icon, onClose: note.hasCross ? onDismiss : nil
        ) {
            HStack(spacing: 8) {
                if let action = note.action {
                    Button(action: onAccept) {
                        Text(action).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PortButtonStyle(isPrimary: note.isActionPrimary))
                }
                if let dismiss = note.dismiss {
                    Button(dismiss, action: onDismiss)
                        .buttonStyle(PortButtonStyle(isPrimary: false))
                }
            }
        }
        // A note with other words is another banner, and is read out again.
        .id(note.text)
    }

    private var icon: Image {
        switch note.kind {
        case .question, .thanks, .lostLuxury, .lostGood, .hunger: BuildingIconLoader.image(for: .house)
        case .idleShip, .routeNeedsShip: Image(systemName: "ferry.fill")
        case .winter: BuildingIconLoader.image(for: .farm)
        case let .idleBuilding(_, kind): BuildingIconLoader.image(for: kind)
        case .landed: BuildingIconLoader.ship
        case .yours: BuildingIconLoader.image(for: .townCenter)
        }
    }
}
