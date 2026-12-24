import SwiftUI

/// Parchment-coloured card announcing a history event or a new age. With
/// `onResume` it holds the game and offers Resume (`deficit-hint` D1).
struct SessionBannerView: View {
    let banner: SessionBanner?
    var onResume: (() -> Void)?
    @FocusState private var resumeFocused: Bool
    #if os(macOS)
    @Environment(\.appearsActive) private var appearsActive
    #endif

    /// White on the leather fill, where the panel's own ink can't be read. The focused button
    /// on Apple TV, and any button of a Mac window in the background, has a light fill instead.
    private var resumeInk: Color {
        #if os(tvOS)
        Parchment.ink
        #elseif os(macOS)
        appearsActive ? .white : Parchment.ink
        #else
        .white
        #endif
    }

    var body: some View {
        if let banner {
            VStack(spacing: 2) {
                Text(banner.title)
                    .font(.headline)
                Text(banner.description)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                if let onResume {
                    Button(action: onResume) {
                        Text(GameText.string("pause.resume")).foregroundStyle(resumeInk)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Parchment.edge)
                    .padding(.top, 4)
                    .focused($resumeFocused)
                    .onAppear { resumeFocused = true }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .parchmentPanel()
            .hudChromeTypeSize()
            .measuringHUDPanel()
            .padding(.horizontal, 24)
            .panelTransition(.slide(.top))
            .accessibilityElement(children: onResume == nil ? .combine : .contain)
        }
    }
}
