import SwiftUI

/// How the HUD chrome (the buttons, pills, build bar and hints that sit over
/// the map) answers Dynamic Type. A chrome control that grows with the text
/// covers the map and breaks words, so it stops at `accessibility1` and its
/// text shrinks or truncates instead of wrapping. Sheets and panels are not
/// chrome and keep scaling fully.
extension View {
    /// Caps the text size inside HUD chrome.
    func hudChromeTypeSize() -> some View {
        dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// An icon button's glyph. On iOS it is fixed at the body size of the default text setting, so the
    /// circle behind it does not grow with Dynamic Type, and the Large Content Viewer shows it large
    /// instead. Other platforms keep their own symbol size: the Mac's 13 pt and Apple TV's focus-sized
    /// glyphs are not Dynamic Type's to change.
    @ViewBuilder
    func hudIconFont() -> some View {
        #if os(iOS)
        font(.system(size: 17)).imageScale(.large).accessibilityShowsLargeContentViewer()
        #else
        imageScale(.large)
        #endif
    }

    /// One line whose words never break: it shrinks to `minimumScale`, then truncates.
    func hudOneLine(minimumScale: CGFloat = 0.7) -> some View {
        lineLimit(1).minimumScaleFactor(minimumScale)
    }

    /// The map's shade behind the status line, on the devices that have one.
    func statusLineShade() -> some View {
        #if os(iOS)
        overlay(alignment: .top) { StatusLineShadeView() }
        #else
        self
        #endif
    }

    /// The bar's text, as `HUDBarText` says. `dimmed` is for a choice not taken.
    func hudBarText(dimmed: Bool = false) -> some View {
        modifier(HUDBarTextColour(dimmed: dimmed))
    }

    /// The glass capsule behind the HUD's bar and pills, shaded as `HUDBarShade` says.
    func hudBarGlass() -> some View {
        modifier(HUDBarGlass())
    }

    /// A round glass HUD button's face, at least `hudRoundButtonSide` across.
    func hudRoundButtonFace() -> some View {
        modifier(HUDRoundButtonFace())
    }
}

/// What is laid into the glass of the HUD's bar and pills, so that their text still reads where the map
/// behind them is pale or dark: black under the dark appearance's white text, white under the light one's.
struct HUDBarShade: Equatable {
    let white: Double
    let opacity: Double

    /// The light appearance's glass is pale enough as it is, until Increase Contrast asks for more.
    static func of(_ scheme: ColorScheme, _ contrast: ColorSchemeContrast) -> HUDBarShade {
        let increased = contrast == .increased
        if scheme == .dark { return HUDBarShade(white: 0, opacity: increased ? 0.4 : 0.12) }
        return HUDBarShade(white: 1, opacity: increased ? 0.6 : 0)
    }
}

/// The colour of the bar's text: full strength, because the system's blended greys are lost over snow.
/// Size and weight set the figures apart from their captions; only an unselected speed is let through.
enum HUDBarText {
    static func white(in scheme: ColorScheme) -> Double {
        scheme == .dark ? 1 : 0
    }

    static func unselectedOpacity(in scheme: ColorScheme) -> Double {
        scheme == .dark ? 0.8 : 0.65
    }
}

/// The soft black behind an iPhone's or iPad's status line, whose white clock is lost over snow.
enum StatusLineShade {
    static func opacity(in scheme: ColorScheme) -> Double {
        scheme == .dark ? 0.55 : 0
    }
}

extension EnvironmentValues {
    /// The smallest side of a round HUD button: 44 points on iPhone's top bar.
    @Entry var hudRoundButtonSide: CGFloat = 0
}

private struct HUDBarGlass: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shade = HUDBarShade.of(scheme, contrast)
        return content
            .background(Color(white: shade.white).opacity(shade.opacity), in: Capsule())
            .background(.thinMaterial, in: Capsule())
    }
}

private struct HUDBarTextColour: ViewModifier {
    let dimmed: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.foregroundStyle(
            Color(white: HUDBarText.white(in: scheme)).opacity(dimmed ? HUDBarText.unselectedOpacity(in: scheme) : 1)
        )
    }
}

#if os(iOS)
/// Laid along the top of the safe area: it covers the status line's strip, and nothing where there is none.
struct StatusLineShadeView: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shade = Color.black.opacity(StatusLineShade.opacity(in: scheme))
        let fade = LinearGradient(
            stops: [.init(color: shade, location: 0), .init(color: shade, location: 0.65), .init(color: .clear, location: 1)],
            startPoint: .top, endPoint: .bottom
        )
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 0)
            .background(fade, ignoresSafeAreaEdges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
#endif

private struct HUDRoundButtonFace: ViewModifier {
    @Environment(\.hudRoundButtonSide) private var side

    func body(content: Content) -> some View {
        content
            .padding(8)
            .frame(minWidth: side, minHeight: side)
            .background(.thinMaterial, in: Circle())
    }
}
