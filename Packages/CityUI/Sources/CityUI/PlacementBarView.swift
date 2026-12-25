import CityCore
import SwiftUI

/// The iPhone's placement bar: picture, name, price and materials, then
/// cancel and check. A refusal reason sits on top and grows upwards, so the
/// buttons never move. Spec: `platform-shells` / Placement bar on iPhone.
struct PlacementBarView: View, Equatable {
    let content: PlacementBarContent
    let confirm: () -> Void
    let cancel: () -> Void
    let chooseAnother: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private static let cancelTint = Color(rgb: 0xC9281E)
    private static let confirmFill = Color(rgb: 0x1F7A37)

    /// The closures only reach the session, so equal content draws alike and the
    /// icons are not looked up again on every HUD refresh.
    nonisolated static func == (lhs: PlacementBarView, rhs: PlacementBarView) -> Bool {
        lhs.content == rhs.content
    }

    var body: some View {
        VStack(spacing: 0) {
            if let reason = content.reason {
                reasonStrip(reason)
                    .transition(.opacity.animation(.easeIn(duration: 0.15)))
            } else if let line = content.waitLine {
                waitStrip(line)
                    .transition(.opacity.animation(.easeIn(duration: 0.15)))
            }
            HStack(spacing: PlacementBarLayout.gap) {
                details
                cancelButton
                confirmButton
            }
            .padding(PlacementBarLayout.gap)
            .frame(height: PlacementBarLayout.rowHeight)
        }
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: PlacementBarLayout.cornerRadius, style: .continuous))
        // A near miss on a button must not move the ghost under the bar.
        .contentShape(Rectangle())
        .onTapGesture {}
        .hudChromeTypeSize()
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, cancel)
    }

    private func reasonStrip(_ reason: String) -> some View {
        strip(reason, icon: "exclamationmark.triangle.fill", ink: Parchment.onAlert, fill: Parchment.alert)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(GameText.string("a11y.cantPlace", reason))
    }

    private func waitStrip(_ line: String) -> some View {
        strip(line, icon: "clock", ink: Parchment.onWaits, fill: Parchment.waits)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(line)
    }

    /// A line on top of the bar.
    private func strip(_ text: String, icon: String, ink: Color, fill: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: PlacementBarLayout.reasonHeight)
        .background(fill)
    }

    /// The picture and the text, read by VoiceOver as one element that also places, cancels and
    /// changes the building. A tap on the picture opens the tray.
    private var details: some View {
        HStack(spacing: PlacementBarLayout.gap) {
            pictureButton
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(content.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(content.price)
                        .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                if !content.materials.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        materials(compact: false)
                        materials(compact: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(content.spokenSummary)
        .accessibilityAction(named: Text(l10n: "touch.place"), confirm)
        .accessibilityAction(named: Text(l10n: "common.cancel"), cancel)
        .accessibilityAction(named: Text(l10n: "touch.chooseBuilding"), chooseAnother)
    }

    private var pictureButton: some View {
        Button(action: chooseAnother) {
            BuildingIconLoader.image(for: content.kind)
                .resizable()
                .interpolation(BuildingIconLoader.interpolation(for: content.kind))
                .scaledToFit()
                .frame(width: 42, height: 34)
                .frame(width: PlacementBarLayout.pictureSize.width, height: PlacementBarLayout.pictureSize.height)
                .background(Color.gray.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                // The only sign that the picture opens the tray.
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .padding(4)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func materials(compact: Bool) -> some View {
        HStack(spacing: compact ? 6 : 10) {
            ForEach(content.materials) { material in
                HStack(spacing: compact ? 2 : 4) {
                    GoodIconLoader.image(for: material.good)
                        .resizable()
                        .interpolation(GoodIconLoader.interpolation)
                        .frame(width: compact ? 14 : 18, height: compact ? 14 : 18)
                    Text(compact ? material.compactText : material.text)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(color(of: material))
                }
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// Red only when the placement is refused.
    private func color(of material: PlacementBarContent.Material) -> Color {
        if material.isWaited {
            return colorScheme == .dark ? Parchment.waits : Parchment.waitsInk
        }
        return material.isShort ? .red : .primary
    }

    private var cancelButton: some View {
        Button(action: cancel) {
            Image(systemName: "xmark")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Self.cancelTint)
                .frame(width: PlacementBarLayout.cancelSize.width, height: PlacementBarLayout.cancelSize.height)
                .background(Color.white.opacity(0.5), in: buttonShape)
                .overlay(buttonShape.strokeBorder(Self.cancelTint, lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("common.cancel"))
    }

    /// Looks disabled on a refused site but stays tappable, to say why.
    private var confirmButton: some View {
        let valid = content.reason == nil
        return Button(action: confirm) {
            Image(systemName: "checkmark")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(valid ? Color.white : Color.secondary)
                .frame(width: PlacementBarLayout.confirmSize.width, height: PlacementBarLayout.confirmSize.height)
                .background(valid ? Self.confirmFill : Color.gray.opacity(0.2), in: buttonShape)
                .overlay(buttonShape.strokeBorder(valid ? Self.confirmFill : Color.secondary.opacity(0.6), lineWidth: 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("touch.place"))
        .accessibilityHint(content.reason.map { GameText.string("a11y.cantPlace", $0) } ?? "")
    }

    private var buttonShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
    }
}
