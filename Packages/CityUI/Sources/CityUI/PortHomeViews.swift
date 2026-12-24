import CityCore
import SwiftUI

/// The port's "Bring home" lines and buttons. It knows nothing about the
/// callout around it, so a docked callout can hold it unchanged.
struct PortHomeSectionView: View {
    let section: PortHomeSection
    let onBring: (Good) -> Void
    let onStop: (RouteID) -> Void
    let onShow: (PortHomeSection.ShowMe) -> Void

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
        HStack(spacing: 8) {
            GoodIcon(good: voyage.good, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(voyage.title).font(.subheadline.weight(.semibold))
                Text(voyage.detail).font(.caption)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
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

    func makeBody(configuration: Configuration) -> some View {
        PortButtonBody(configuration: configuration, isPrimary: isPrimary)
    }
}

private struct PortButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let isPrimary: Bool
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minWidth: PortButtonStyle.minHeight, minHeight: PortButtonStyle.minHeight)
            .foregroundStyle(isPrimary ? Color.white : Parchment.ink)
            .background(isPrimary ? PortButtonStyle.green : Parchment.raised, in: shape)
            .overlay(shape.strokeBorder(Parchment.edge.opacity(isPrimary ? 0 : 0.55), lineWidth: 1))
            .contentShape(shape)
            .opacity(configuration.isPressed || !isEnabled ? 0.65 : 1)
            // The remote's focus has to show on Apple TV.
            .scaleEffect(isFocused ? 1.06 : 1)
    }
}

/// The banner of a new home route, above the bottom controls.
struct RouteBannerView: View {
    static let maxWidth: CGFloat = 420

    let banner: RouteBanner
    let onFollow: () -> Void
    let onUndo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(banner.title).font(Parchment.title())
                Text(banner.text).font(.subheadline)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .frame(maxWidth: Self.maxWidth)
        .parchmentPanel()
        .hudChromeTypeSize()
        .measuringHUDPanel()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("route.banner")
        .onAppear { AccessibilityNotification.Announcement("\(banner.title). \(banner.text)").post() }
    }
}
