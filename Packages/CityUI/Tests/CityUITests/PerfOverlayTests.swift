#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityUI

@Test("scenario: A narrow column wraps the reading")
@MainActor
func aNarrowColumnWrapsTheReading() {
    let reading = NSHostingController(rootView: PerfReadingText(lines: ["Ø 215 · max. 4000 ms", "123 über 34 ms · Takt 12,3 ms"]))
    // Beside an open First steps card on an iPhone SE, the left column is this narrow.
    let layout = HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone)
    let column = 375 - 2 * layout.margin - FirstStepsCardView.width - 8
    let wide = reading.sizeThatFits(in: CGSize(width: 400, height: 400))
    let narrow = reading.sizeThatFits(in: CGSize(width: column, height: 400))
    #expect(narrow.width <= column)
    #expect(narrow.height > wide.height, "\(narrow) in a \(column) pt column: the lines must wrap, not truncate")
}
#endif
