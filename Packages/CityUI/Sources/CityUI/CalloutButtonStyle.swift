import SwiftUI

/// The system's borderless button, faded when off. The callout sets its own text colour, which
/// replaces the fade the system would give. Spec: `platform-shells` / Inspector callout.
struct CalloutButtonStyle: PrimitiveButtonStyle {
    static let offOpacity = 0.5

    func makeBody(configuration: Configuration) -> some View {
        Faded(configuration: configuration)
    }

    private struct Faded: View {
        let configuration: PrimitiveButtonStyle.Configuration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Button(configuration)
                .buttonStyle(.borderless)
                .opacity(isEnabled ? 1 : CalloutButtonStyle.offOpacity)
        }
    }
}

extension View {
    /// Gives buttons without a style of their own the callout's on iOS, where their default is
    /// borderless. The Mac and Apple TV draw a push button by default, which fades itself.
    func fadingUnstyledButtons() -> some View {
        #if os(iOS)
        buttonStyle(CalloutButtonStyle())
        #else
        self
        #endif
    }
}
