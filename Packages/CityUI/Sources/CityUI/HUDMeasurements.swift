import SwiftUI

/// The height of the controls along the bottom edge, which a full-width
/// session banner sits above.
struct BottomControlsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The opened guide card's bounds, which a test measures.
struct GuideCardBounds: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// The HUD's focus sections that a test measures.
enum HUDFocusSection {
    case buildRail, leftColumn
}

/// Their frames.
struct HUDFocusSectionFramesKey: PreferenceKey {
    static let defaultValue: [HUDFocusSection: CGRect] = [:]

    static func reduce(value: inout [HUDFocusSection: CGRect], nextValue: () -> [HUDFocusSection: CGRect]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

extension View {
    /// A focus section, measured so a test can keep it out of the way of what lies around it.
    func hudFocusSection(_ section: HUDFocusSection) -> some View {
        tvFocusSection().background(GeometryReader { proxy in
            Color.clear.preference(key: HUDFocusSectionFramesKey.self, value: [section: proxy.frame(in: .global)])
        })
    }

    func measuringBottomControls() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: BottomControlsHeightKey.self, value: proxy.size.height)
        })
    }
}

/// The controls under the map that the placement buttons stay above.
struct PlacementControlsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The frames of the panels that the inspector callout stays clear of.
struct HUDPanelFramesKey: PreferenceKey {
    static let defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value += nextValue()
    }
}

/// The frame of the First steps or next goal card, which a building's card may stand under.
struct GuideCardFrameKey: PreferenceKey {
    static let defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = value ?? nextValue()
    }
}

extension View {
    func measuringGuideCard() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: GuideCardFrameKey.self, value: proxy.frame(in: .global))
        })
    }

    /// Keeps what the HUD layer measured, for the views drawn over the map.
    func recordingHUDMeasurements(in hud: HUDViewModel) -> some View {
        onPreferenceChange(PlacementControlsHeightKey.self) { height in
            MainActor.assumeIsolated { hud.placementControlsHeight = height }
        }
        .onPreferenceChange(BottomControlsHeightKey.self) { height in
            MainActor.assumeIsolated { hud.bottomControlsHeight = height }
        }
        .onPreferenceChange(GuideCardFrameKey.self) { frame in
            MainActor.assumeIsolated { hud.guideCardFrame = frame }
        }
        .onPreferenceChange(HUDPanelFramesKey.self) { frames in
            MainActor.assumeIsolated { hud.panelFrames = frames }
        }
        .onPreferenceChange(SessionBannerFrameKey.self) { banner in
            MainActor.assumeIsolated { hud.messageBanner = banner }
        }
    }

    func measuringPlacementControls() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: PlacementControlsHeightKey.self, value: proxy.size.height)
        })
    }

    func measuringHUDPanel() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: HUDPanelFramesKey.self, value: [proxy.frame(in: .global)])
        })
    }
}
