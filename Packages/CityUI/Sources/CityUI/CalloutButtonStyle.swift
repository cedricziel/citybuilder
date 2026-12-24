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

/// The callout's button for its footer, whose small labels take taps beyond their frames.
struct CalloutFooterButtonStyle: PrimitiveButtonStyle {
    let reach: CalloutTouchReach

    func makeBody(configuration: Configuration) -> some View {
        Reaching(configuration: configuration, reach: reach)
    }

    private struct Reaching: View {
        let configuration: PrimitiveButtonStyle.Configuration
        let reach: CalloutTouchReach
        @Environment(\.calloutTouchMinimum) private var minimum

        var body: some View {
            let shape = CalloutTouchShape(minimum: minimum, reach: reach)
            Button(role: configuration.role, action: configuration.trigger) {
                configuration.label.contentShape(shape)
            }
            .buttonStyle(CalloutButtonStyle())
            .contentShape(.accessibility, shape)
            .anchorPreference(key: CalloutTouchAreas.self, value: .bounds) { [CalloutTouchArea(label: $0, shape: shape)] }
        }
    }
}

/// The side a footer button's touch area grows to, how far it may reach to the other, and how far
/// it may grow on its own side.
struct CalloutTouchReach: Equatable {
    var grows: VerticalEdge
    var nearGap: CGFloat
    var limit = CGFloat.infinity
}

/// A footer button's touch area and VoiceOver frame: its label, grown to `minimum` each way. It
/// changes no layout.
struct CalloutTouchShape: Shape {
    /// The Mac's pointer and the TV's focus need no more than the label.
    static var platformMinimum: CGFloat {
        #if os(iOS)
        EventChipLayout.minimumTapSide
        #else
        0
        #endif
    }

    var minimum: CGFloat
    var reach: CalloutTouchReach

    func path(in rect: CGRect) -> Path {
        let width = max(rect.width, minimum)
        let height = max(rect.height, minimum)
        let near = min(reach.nearGap, height - rect.height)
        let far = min(height - rect.height - near, reach.limit)
        let above = reach.grows == .bottom ? near : far
        return Path(CGRect(x: rect.midX - width / 2, y: rect.minY - above, width: width, height: rect.height + near + far))
    }
}

struct CalloutTouchArea {
    let label: Anchor<CGRect>
    let shape: CalloutTouchShape
}

/// Where the callout's footer buttons take taps, for tests to read.
struct CalloutTouchAreas: PreferenceKey {
    static var defaultValue: [CalloutTouchArea] {
        []
    }

    static func reduce(value: inout [CalloutTouchArea], nextValue: () -> [CalloutTouchArea]) {
        value += nextValue()
    }
}

extension EnvironmentValues {
    @Entry var calloutTouchMinimum: CGFloat = CalloutTouchShape.platformMinimum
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
