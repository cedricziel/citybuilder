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

/// The whole row is the button, so that it takes Apple TV's focus under the open good's buttons.
struct RegularDeliveryRow: View {
    let delivery: TownMarketSection.Delivery
    /// At the largest text sizes the line takes the full width under the name.
    let isStacked: Bool
    let toggle: () -> Void

    @Environment(\.marketMetrics) private var metrics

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

    private var button: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.tradeRadius, style: .continuous)
        let button = Button(action: toggle) {
            content
                .padding(.horizontal, isStacked ? 8 : metrics.deliveryInset)
                .padding(.vertical, metrics.deliveryPadding)
                .frame(maxWidth: .infinity, minHeight: metrics.deliveryHeight)
                .contentShape(shape)
        }
        #if os(tvOS)
        return button.marketButtonStyle(radius: metrics.tradeRadius)
            .opacity(delivery.isEnabled ? 1 : CalloutButtonStyle.offOpacity)
        #else
        return button.buttonStyle(CalloutButtonStyle())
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
            .font(metrics.deliveryName)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Parchment.ink)
    }

    private var detail: some View {
        Text(delivery.detail)
            .font(metrics.deliveryDetail)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Parchment.ink)
    }

    /// A drawn switch: Apple TV has no system one.
    private var knob: some View {
        Capsule()
            .fill(Color(rgb: delivery.isOn ? 0x1F7A37 : 0xA8946B))
            .frame(width: 47 * metrics.knobScale, height: 29 * metrics.knobScale)
            .overlay(alignment: delivery.isOn ? .trailing : .leading) {
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
                    .padding(2 * metrics.knobScale)
            }
    }
}
