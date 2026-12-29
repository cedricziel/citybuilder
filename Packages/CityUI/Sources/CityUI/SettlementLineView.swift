import SwiftUI

/// The foot of the next goal card: the whole line is one button, with a bar
/// while money is missing and green once the town can pay.
struct SettlementLineView: View {
    let line: SettlementLine
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 9) {
                    BuildingIconLoader.ship.resizable().scaledToFit().frame(width: 30, height: 30)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(line.title).font(.subheadline.weight(.semibold))
                        Text(line.detail).font(.caption)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                }
                if let fill = line.fill {
                    bar(fill)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .foregroundStyle(line.isReady ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            // Square, so that the foot meets the rows in a straight edge; the card rounds its own corners.
            .background(
                line.isReady ? AnyShapeStyle(PortButtonStyle.green) : AnyShapeStyle(.quaternary.opacity(0.5)),
                in: Rectangle()
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .calloutPart(.line("foot"))
    }

    /// Said by the line above it.
    private func bar(_ fill: Double) -> some View {
        Capsule()
            .fill(.quaternary)
            .frame(height: 7)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(Color(rgb: 0x8A5A1C)).frame(width: proxy.size.width * fill)
                }
            }
            .accessibilityHidden(true)
    }
}
