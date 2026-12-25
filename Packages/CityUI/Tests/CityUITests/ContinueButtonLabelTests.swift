#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityUI

@MainActor
struct ContinueButtonLabelTests {
    private final class Probe {
        var size = CGSize.zero

        func record(_ proxy: GeometryProxy) -> Color {
            size = proxy.size
            return .clear
        }
    }

    /// The size the label takes when offered `width`.
    private func size(offered width: CGFloat, keepsWidth: Bool) -> CGSize {
        let probe = Probe()
        let host = NSHostingView(rootView: ContinueButtonLabel(town: "Ely", keepsWidth: keepsWidth)
            .background(GeometryReader { probe.record($0) })
            .frame(width: width, height: 300))
        host.frame = CGRect(x: 0, y: 0, width: width, height: 300)
        host.layoutSubtreeIfNeeded()
        return probe.size
    }

    @Test("on Apple TV Continue is whole, however little width it is offered", arguments: Language.shipped)
    func wholeOnAppleTV(language: Language) {
        Language.$scoped.withValue(language) {
            let roomy = size(offered: 1000, keepsWidth: true)
            #expect(size(offered: 40, keepsWidth: true) == roomy)
        }
    }

    @Test("elsewhere Continue shrinks to stay on one line", arguments: Language.shipped)
    func oneLineElsewhere(language: Language) {
        Language.$scoped.withValue(language) {
            let roomy = size(offered: 1000, keepsWidth: false)
            let narrow = size(offered: roomy.width * 0.8, keepsWidth: false)
            #expect(narrow.width <= roomy.width * 0.8)
            #expect(narrow.height <= roomy.height)
        }
    }
}
#endif
