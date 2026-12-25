import CityCore
import SwiftUI

// The regular delivery's switch under the luxury's market row. Spec: `platform-shells` /
// Switching the regular delivery (add-regular-delivery, design D6).

public extension TownMarketSection {
    struct Delivery: Equatable, Sendable {
        public let good: Good
        public let isOn: Bool
        /// The amount and price, or what came and why not more.
        public let detail: String
        public let isEnabled: Bool
    }
}

extension TownMarketSection.Delivery {
    /// `pending` is a switch that waits for the next tick, such as while the game is paused.
    init(_ delivery: RegularDelivery, pending: Bool?, isGameOver: Bool) {
        let isOn = pending ?? delivery.isOn
        let last = isOn ? delivery.last : nil
        self.init(
            good: delivery.good, isOn: isOn,
            detail: last.map { Self.line($0, good: delivery.good) }
                ?? GameText.string("delivery.offer", delivery.amount, delivery.price),
            isEnabled: !isGameOver
        )
    }

    private static func line(_ report: DeliveryReport, good: Good) -> String {
        let floor = RegularDelivery.treasuryFloor
        let bought = report.bought, amount = report.amount
        return switch (report.shortfall, bought) {
        case (nil, _):
            GameText.string("delivery.came", bought, GameText.inSentence(good.name(counting: bought)))
        case (.storesHadEnough, 0):
            GameText.string("delivery.none.stores")
        case (.storesHadEnough, _):
            GameText.string("delivery.part.stores", bought, amount)
        case (.treasury, 0):
            GameText.string("delivery.none.treasury", floor)
        case (.treasury, _):
            GameText.string("delivery.part.treasury", bought, amount, floor)
        case (.marketHadNoMore, 0):
            GameText.string("delivery.none.market")
        case (.marketHadNoMore, _):
            GameText.string("delivery.part.market", bought, amount)
        }
    }
}

/// The whole row is the button, so that it takes Apple TV's focus between the beer's buttons and Less.
struct RegularDeliveryRow: View {
    let delivery: TownMarketSection.Delivery
    /// The callout of iPad and Mac is narrow, so the line takes its full width under the name.
    let isStacked: Bool
    /// Inside the market sheet's open good it has no paper of its own.
    var isBare = false
    let toggle: () -> Void

    #if os(tvOS)
    private static let scale: CGFloat = 1.7
    private static let nameFont = Font.callout.weight(.semibold)
    private static let detailFont = Font.body
    #else
    private static let scale: CGFloat = 1
    private static let nameFont = Font.footnote.weight(.semibold)
    private static let detailFont = Font.caption
    #endif

    var body: some View {
        button
            .disabled(!delivery.isEnabled)
            .accessibilityRepresentation {
                Toggle(isOn: Binding(get: { delivery.isOn }, set: { _ in toggle() })) {
                    Text(l10n: "delivery.name")
                    Text(delivery.detail)
                }
                .disabled(!delivery.isEnabled)
            }
    }

    @ViewBuilder
    private var button: some View {
        #if os(tvOS)
        Button(action: toggle) { content }
            .buttonStyle(TVDeliveryButtonStyle())
        #else
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: toggle) {
            content
                .padding(.horizontal, isStacked ? 8 : 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(isBare ? .clear : Parchment.raised, in: shape)
                .overlay(shape.strokeBorder(Parchment.edge.opacity(isBare ? 0 : 0.55)))
                .contentShape(shape)
        }
        .buttonStyle(CalloutButtonStyle())
        #endif
    }

    @ViewBuilder
    private var content: some View {
        if isStacked {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    name
                    Spacer(minLength: 0)
                    knob
                }
                detail
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    name
                    detail
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                knob
            }
        }
    }

    private var name: some View {
        Text(l10n: "delivery.name")
            .font(Self.nameFont)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Parchment.ink)
    }

    private var detail: some View {
        Text(delivery.detail)
            .font(Self.detailFont)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Parchment.ink)
    }

    /// A drawn switch: Apple TV has no system one.
    private var knob: some View {
        Capsule()
            .fill(Color(rgb: delivery.isOn ? 0x1F7A37 : 0xA8946B))
            .frame(width: 47 * Self.scale, height: 29 * Self.scale)
            .overlay(alignment: delivery.isOn ? .trailing : .leading) {
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
                    .padding(2 * Self.scale)
            }
    }
}

#if os(tvOS)
/// The row's own paper, so that its ink stays readable with and without the remote's focus.
private struct TVDeliveryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TVDeliveryButtonBody(configuration: configuration)
    }
}

private struct TVDeliveryButtonBody: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(isFocused ? Color.white : Parchment.raised, in: shape)
            .overlay(shape.strokeBorder(
                isFocused ? PortButtonStyle.green : Parchment.edge.opacity(0.55),
                lineWidth: isFocused ? 4 : 1
            ))
            .opacity(isEnabled ? (configuration.isPressed ? 0.65 : 1) : CalloutButtonStyle.offOpacity)
            .scaleEffect(isFocused ? 1.05 : 1)
    }
}
#endif
