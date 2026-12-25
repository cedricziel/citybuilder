import SwiftUI

/// The first-run hint over the build controls. Spec: `rendering-2_5d` / First-run coach mark for
/// touch placement.
struct CoachmarkView: View {
    let idiom: HUDIdiom
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.tap")
            // A sentence, not a HUD label: it wraps, where German is too long for a narrow phone.
            Text(l10n: CoachmarkLayout.hintKey(idiom: idiom))
                .font(.callout)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .coachmarkPart(.text)
            Button(action: dismiss) {
                Text(l10n: "touch.gotIt").hudOneLine()
            }
            .buttonStyle(.borderedProminent)
            .coachmarkPart(.button)
        }
        .hudChromeTypeSize()
        .padding(12)
        .background(.thinMaterial, in: Capsule())
        .padding(.horizontal, 16)
    }
}

/// The hint's parts, for tests to measure.
enum CoachmarkPart: Hashable {
    case text, button
}

struct CoachmarkParts: PreferenceKey {
    static var defaultValue: [CoachmarkPart: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [CoachmarkPart: Anchor<CGRect>], nextValue: () -> [CoachmarkPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

private extension View {
    func coachmarkPart(_ part: CoachmarkPart) -> some View {
        anchorPreference(key: CoachmarkParts.self, value: .bounds) { [part: $0] }
    }
}
