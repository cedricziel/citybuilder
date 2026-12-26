import SwiftUI

// The system's segmented control and switch lose taps in a sheet over the
// running game (#785). SwiftUI writes the segmented control's old selection
// back into it on every tick, also between the control switching and sending
// its action, and the switch ignores some touches while the game ticks. These
// are the same controls made of plain buttons, which lose none.

/// Segments to pick one of. Outside iOS it is the system's segmented picker.
struct SegmentRow<Value: Hashable>: View {
    let label: String
    let values: [Value]
    let title: (Value) -> String
    @Binding var selection: Value
    #if os(iOS)
    @Environment(\.colorScheme) private var scheme
    #endif

    var body: some View {
        #if os(iOS)
        HStack(spacing: 0) {
            ForEach(values, id: \.self, content: segment)
        }
        .padding(2)
        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
        // The system's control doesn't grow with the largest text sizes either.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        // A form would start its separator at the first segment's title.
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        #else
        Picker(label, selection: $selection) {
            ForEach(values, id: \.self) { value in
                Text(title(value)).tag(value)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        #endif
    }

    #if os(iOS)
    private func segment(_ value: Value) -> some View {
        let isSelected = value == selection
        return Button {
            selection = value
        } label: {
            Text(title(value))
                .font(.footnote.weight(isSelected ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 28)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(scheme == .dark ? Color(white: 0.39) : .white)
                            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    #endif
}

#if os(iOS)
/// A switch that is a plain button, drawn like the system's.
struct ButtonSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 12)
            Button {
                withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
            } label: {
                Capsule()
                    .fill(configuration.isOn ? Color.green : Color(uiColor: .systemGray4))
                    .frame(width: 63, height: 28)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Capsule().fill(.white).frame(width: 39, height: 24).padding(2)
                    }
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(.plain)
        }
        // VoiceOver reads one switch with its label and state.
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}
#endif

extension View {
    /// Every switch inside is a `ButtonSwitchStyle` one on iOS.
    @ViewBuilder
    func tapSafeSwitches() -> some View {
        #if os(iOS)
        toggleStyle(ButtonSwitchStyle())
        #else
        self
        #endif
    }
}
