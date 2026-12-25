import SwiftUI

/// The left column beside the trailing one, under the top bar.
struct HUDTopRow<Left: View, Right: View>: View {
    /// The folded First steps line is served before the left column, so its net doesn't drop out
    /// while the row has room for it. Spec: `platform-shells` / First-hour guide.
    let isGuideFolded: Bool
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            left
            right.layoutPriority(isGuideFolded ? 1 : 0)
        }
    }
}
