import SwiftUI

/// The first-run hint over the build controls. Spec: `rendering-2_5d` / First-run coach mark for
/// touch placement.
struct CoachmarkView: View {
    let idiom: HUDIdiom
    let dismiss: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Beside large text the button leaves the sentence too narrow a column.
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            HStack(spacing: 12) {
                Image(systemName: "hand.tap")
                // A sentence, not a HUD label: it takes as many lines as it needs, upward from the controls.
                Text(l10n: CoachmarkLayout.hintKey(idiom: idiom))
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .coachmarkPart(.text)
            }
            .frame(maxWidth: isStacked ? .infinity : nil, alignment: .leading)
            Button(action: dismiss) {
                Text(l10n: "touch.gotIt")
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(.white)
                    .background(.tint, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            // The sentence wraps; the answer to it is never squeezed.
            .fixedSize()
            .coachmarkPart(.button)
        }
        .hudChromeTypeSize()
        .padding(12)
        .background(
            .thinMaterial,
            in: isStacked ? AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous)) : AnyShape(Capsule())
        )
        .padding(.horizontal, 16)
    }
}

extension View {
    /// The first-run hint above the build controls, unless its place is taken.
    func touchHint(session: GameSession, isUnanswered: Bool, inset: CGFloat, dismiss: @escaping () -> Void) -> some View {
        overlay(alignment: .bottom) {
            if CoachmarkLayout.showsHint(
                isUnanswered: isUnanswered, isHidden: session.hidesTouchHint,
                isPhone: session.showsPhonePanels, isCardOpen: session.isBuildingCardOpen
            ) {
                CoachmarkView(idiom: session.panelIdiom, dismiss: dismiss)
                    .padding(.bottom, inset)
            }
        }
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
