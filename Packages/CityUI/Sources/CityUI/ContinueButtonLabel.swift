import SwiftUI

/// The two lines of the title's Continue button: the word, and the town.
struct ContinueButtonLabel: View {
    let town: String
    /// Takes the width the word needs, not what it is offered. The tvOS button
    /// offers too little for "Weiterspielen", and broke it in two.
    var keepsWidth = ContinueButtonLabel.isTV

    static var isTV: Bool {
        #if os(tvOS)
        true
        #else
        false
        #endif
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(l10n: "title.continue")
                .font(.title3.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: keepsWidth, vertical: false)
            Text(town)
                .font(.caption)
                .multilineTextAlignment(.center)
                .opacity(0.8)
        }
    }
}
