import SwiftUI

/// The message banner as laid out. The inspector callout treats it apart from the other panels.
struct SessionBannerFrame: Equatable, Sendable {
    /// In full-screen coordinates.
    var frame: CGRect
    /// It stands over the bottom controls, not under the top bar.
    var isAlongBottom = false
}

struct SessionBannerFrameKey: PreferenceKey {
    static let defaultValue: SessionBannerFrame? = nil

    static func reduce(value: inout SessionBannerFrame?, nextValue: () -> SessionBannerFrame?) {
        value = value ?? nextValue()
    }
}

extension View {
    func measuringSessionBanner() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: SessionBannerFrameKey.self, value: SessionBannerFrame(frame: proxy.frame(in: .global)))
        })
    }

    /// Says that the message banner in this view stands along the bottom.
    func bannerStandsAlongBottom() -> some View {
        transformPreference(SessionBannerFrameKey.self) { $0?.isAlongBottom = true }
    }
}
