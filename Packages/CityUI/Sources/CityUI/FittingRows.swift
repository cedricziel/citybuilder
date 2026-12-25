import SwiftUI

/// Buttons, each at its own width: side by side where they fit, stacked where they don't, as at
/// the largest text sizes.
struct FittingButtonRow<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { buttons }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 6) { buttons }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
