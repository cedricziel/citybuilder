#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityUI

/// New Game keeps Start on screen: the buttons follow the form while both
/// fit and hold the bottom edge once they don't.
@MainActor
struct PinnedFooterLayoutTests {
    private final class Probe {
        var footer = CGRect.zero

        func record(_ proxy: GeometryProxy) -> Color {
            footer = proxy.frame(in: .named("sheet"))
            return .clear
        }
    }

    private func sheet(form: CGFloat, probe: Probe) -> some View {
        PinnedFooterLayout {
            ScrollView {
                Color.clear.frame(height: form)
            }
            Color.clear
                .frame(height: 80)
                .background(GeometryReader(content: probe.record))
        }
        .coordinateSpace(.named("sheet"))
    }

    private func footerFrame(form: CGFloat, height: CGFloat) -> CGRect {
        let probe = Probe()
        let host = NSHostingView(rootView: sheet(form: form, probe: probe))
        host.frame = CGRect(x: 0, y: 0, width: 375, height: height)
        host.layoutSubtreeIfNeeded()
        return probe.footer
    }

    @Test("scenario: short screen keeps the buttons at the bottom")
    func longFormPinsTheFooter() {
        let footer = footerFrame(form: 900, height: 600)
        #expect(footer.height == 80)
        #expect(footer.maxY == 600)
    }

    @Test("scenario: tall screen keeps the buttons below the form")
    func shortFormKeepsTheFooterInPlace() {
        #expect(footerFrame(form: 300, height: 600).minY == 300)
    }

    @Test("asked for its own size, the sheet is as tall as form and buttons")
    func idealHeightIsFormPlusFooter() {
        let size = NSHostingController(rootView: sheet(form: 300, probe: Probe()).fixedSize(horizontal: false, vertical: true))
            .sizeThatFits(in: CGSize(width: 440, height: 2000))
        #expect(size.height == 380)
    }
}
#endif
