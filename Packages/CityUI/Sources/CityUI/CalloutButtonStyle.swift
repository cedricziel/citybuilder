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

/// The callout's button for its footer, and for an order card's ship words. Its labels are small,
/// so the button is larger than its label while taking the label's place in the layout. A content shape reaching past the frame
/// would not do: iOS takes no tap for it.
struct CalloutFooterButtonStyle: PrimitiveButtonStyle {
    let reach: CalloutTouchReach

    func makeBody(configuration: Configuration) -> some View {
        Reaching(configuration: configuration, reach: reach)
    }

    private struct Reaching: View {
        let configuration: PrimitiveButtonStyle.Configuration
        let reach: CalloutTouchReach
        @Environment(\.calloutTouchMinimum) private var minimum
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            let area = CalloutTouchArea(minimum: minimum, reach: reach)
            CalloutTouchFootprint(area: area) {
                configuration.label.hidden()
                Button(role: configuration.role, action: configuration.trigger) {
                    CalloutTouchLabel(area: area) { configuration.label }
                        .contentShape(Rectangle())
                }
                .buttonStyle(CalloutButtonStyle())
                .anchorPreference(key: CalloutTouchFrames.self, value: .bounds) { [CalloutTouchFrame(target: $0, typeSize: typeSize)] }
            }
            .transformAnchorPreference(key: CalloutTouchFrames.self, value: .bounds) { frames, label in
                for index in frames.indices {
                    frames[index].label = label
                }
            }
        }
    }
}

/// The side a footer button grows to, how far it may reach to the other, and how far it may grow
/// on its own side.
struct CalloutTouchReach: Equatable {
    var grows: VerticalEdge
    var nearGap: CGFloat
    var limit = CGFloat.infinity
}

/// A footer button's frame, which is its touch area and VoiceOver frame: its label, grown to
/// `minimum` each way.
struct CalloutTouchArea {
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

    /// The label keeps a whole number of points from the frame's left edge: a 1x screen rounds the
    /// frame to whole points, and a half would draw the label off its place.
    func rect(around label: CGRect) -> CGRect {
        let width = max(label.width, minimum)
        let height = max(label.height, minimum)
        let leading = ((width - label.width) / 2).rounded(.down)
        let near = min(reach.nearGap, height - label.height)
        let far = min(height - label.height - near, reach.limit)
        let above = reach.grows == .bottom ? near : far
        return CGRect(x: label.minX - leading, y: label.minY - above, width: width, height: label.height + near + far)
    }
}

/// The button's content: the label where it was, with the rest of the touch area around it.
private struct CalloutTouchLabel: Layout {
    let area: CalloutTouchArea

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        area.rect(around: CGRect(origin: .zero, size: subviews[0].sizeThatFits(proposal))).size
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let proposal = ProposedViewSize(width: bounds.width, height: nil)
        let size = subviews[0].sizeThatFits(proposal)
        let frame = area.rect(around: CGRect(origin: .zero, size: size))
        subviews[0].place(at: CGPoint(x: bounds.minX - frame.minX, y: bounds.minY - frame.minY), proposal: proposal)
    }
}

/// Takes its first subview's place, a hidden copy of the label, and lays the second, the button,
/// over the larger touch area around it.
private struct CalloutTouchFootprint: Layout {
    let area: CalloutTouchArea

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        let target = area.rect(around: bounds)
        subviews[1].place(at: target.origin, proposal: ProposedViewSize(target.size))
    }
}

struct CalloutTouchFrame {
    var label: Anchor<CGRect>?
    let target: Anchor<CGRect>
    let typeSize: DynamicTypeSize
}

/// Where the callout's footer buttons are, for tests to read.
struct CalloutTouchFrames: PreferenceKey {
    static var defaultValue: [CalloutTouchFrame] {
        []
    }

    static func reduce(value: inout [CalloutTouchFrame], nextValue: () -> [CalloutTouchFrame]) {
        value += nextValue()
    }
}

extension EnvironmentValues {
    @Entry var calloutTouchMinimum: CGFloat = CalloutTouchArea.platformMinimum
}

extension View {
    /// Reports the card's frame, and how far its footer's touch targets reach below it.
    func reportingCard(overhang: Binding<CGFloat>) -> some View {
        anchorPreference(key: CalloutCardFrame.self, value: .bounds) { $0 }
            .backgroundPreferenceValue(CalloutTouchFrames.self) { frames in
                GeometryReader { card in
                    let below = frames.map { card[$0.target].maxY - card.size.height }.max() ?? 0
                    Color.clear.onChange(of: below, initial: true) { overhang.wrappedValue = max(0, below) }
                }
            }
    }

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
