import SwiftUI

/// Red capsule naming why the last placement was rejected, or in neutral ink what a removal paid back. Polls the
/// HUD's expiry so the message disappears on its own. Spec:
/// `platform-shells` / Placement rejection feedback.
struct PlacementRejectionBanner: View {
    let hud: HUDViewModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            if let message = hud.rejectionMessage(at: context.date) {
                let isNote = hud.rejectionIsNote
                Text(message)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isNote ? Parchment.paper : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(isNote ? Parchment.ink.opacity(0.9) : Color.red.opacity(0.85), in: Capsule())
                    .accessibilityLabel(isNote ? message : GameText.string("a11y.cantPlace", message))
            }
        }
    }
}
