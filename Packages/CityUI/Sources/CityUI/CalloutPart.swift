import SwiftUI

/// The parts of the inspector callout whose order and size a test measures.
enum CalloutPart: Hashable {
    case notice, showMe, shortage, shortageButton, wait, needs
    case line(String)
    /// The main button of an island's card.
    case action
}

/// Their places in the card.
struct CalloutPartsKey: PreferenceKey {
    static let defaultValue: [CalloutPart: Anchor<CGRect>] = [:]

    static func reduce(value: inout [CalloutPart: Anchor<CGRect>], nextValue: () -> [CalloutPart: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

extension View {
    func calloutPart(_ part: CalloutPart) -> some View {
        // Adds to the parts inside, where `anchorPreference` would replace them.
        transformAnchorPreference(key: CalloutPartsKey.self, value: .bounds) { $0[part] = $1 }
    }
}
