import CityCore
import SwiftUI

/// A waiting site's lines under its progress bar, and the way to the market.
struct SiteWaitView: View {
    /// What a missing line takes beside its words: the icon, the gap and the padding.
    static let lineInset: CGFloat = iconSize + gap + 2 * padding
    private static let iconSize: CGFloat = 22
    private static let gap: CGFloat = 8
    private static let padding: CGFloat = 9

    let wait: SiteWait
    let openMarket: (EntityID, Good) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
            ForEach(wait.lines, id: \.good) { line in
                HStack(spacing: Self.gap) {
                    GoodIcon(good: line.good, size: Self.iconSize)
                    Text(line.text).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Parchment.onWaits)
                .padding(.horizontal, Self.padding)
                .padding(.vertical, 6)
                .background(Parchment.waits, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityElement(children: .combine)
            }
            if let help = wait.help {
                InspectorKeyLine(line: help)
            }
            if let market = wait.market, let good = wait.lines.first?.good {
                Button { openMarket(market, good) } label: {
                    Text(l10n: "site.toMarket").frame(maxWidth: .infinity)
                }
                .buttonStyle(PortButtonStyle(isPrimary: true))
            }
        }
    }
}
