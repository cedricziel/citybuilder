import SwiftUI

/// Swallows taps where something stood that has just left.
struct SpotShield: View {
    @Binding var shield: BarSpotShield
    @State private var isUp = false

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            if isUp {
                ForEach(shield.spots.indices, id: \.self) { index in
                    let spot = shield.spots[index]
                    Color.clear
                        .frame(width: spot.width, height: spot.height)
                        .contentShape(Rectangle())
                        .onTapGesture { shield.tap(at: Date()) }
                        .accessibilityHidden(true)
                        .position(x: spot.midX - origin.x, y: spot.midY - origin.y)
                }
            }
        }
        .ignoresSafeArea()
        .task(id: shield.until) {
            let left = shield.until.timeIntervalSinceNow
            isUp = left > 0
            guard isUp else { return }
            try? await Task.sleep(for: .seconds(left))
            if !Task.isCancelled { isUp = false }
        }
    }
}

extension View {
    /// Keeps the First steps card's place dead for a moment after a notice takes
    /// the card off, so a tap meant for the card does not reach the map. The dead
    /// place stands behind this view: the notice and whatever lies above keep
    /// their taps. VoiceOver taps no places, so it gets none. Spec:
    /// `platform-shells` / A card taken off by a banner leaves its place dead.
    /// `isDue`: a notice shows and the card would be open without it.
    func shieldingGuideCard(_ shield: Binding<BarSpotShield>, isDue: Bool) -> some View {
        modifier(GuideCardShield(shield: shield, isDue: isDue))
    }
}

private struct GuideCardShield: ViewModifier {
    @Binding var shield: BarSpotShield
    let isDue: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    func body(content: Content) -> some View {
        content
            .backgroundPreferenceValue(GuideCardBounds.self) { card in
                GeometryReader { proxy in
                    let origin = proxy.frame(in: .global).origin
                    Color.clear.onChange(of: card.map { proxy[$0].offsetBy(dx: origin.x, dy: origin.y) }) { old, new in
                        if isDue, new == nil, let old { shield.cover([old], at: Date()) }
                    }
                }
            }
            .background {
                if !voiceOver { SpotShield(shield: $shield) }
            }
    }
}
