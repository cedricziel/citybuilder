#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityUI

// A label too narrow to read is left out. Spec: `platform-shells` / Top bar on
// iPad and Mac.

@MainActor
struct LegibleOrHiddenTests {
    private func width(of text: String, offered: CGFloat) -> CGFloat {
        let view = LegibleOrHidden(minimumWidth: 40) { Text(verbatim: text).lineLimit(1) }
        return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: offered, height: 100)).width
    }

    @Test func aSliverIsHidden() {
        #expect(width(of: "Markgrund", offered: 12) == 0)
    }

    @Test func aReadableWidthTruncates() {
        let shown = width(of: "Neu-Schwarzenberg-Hinterland", offered: 60)
        #expect(shown > 0 && shown <= 60)
    }

    @Test func aShortNameStaysWhereItFits() {
        #expect(width(of: "Au", offered: 30) > 0)
    }
}
#endif
