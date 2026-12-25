#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityUI

// The order board's favour chips name their issuer whole, at any text size. macOS does not grow
// its fonts with the text size, so long names and a narrow board stand in for large text.

@MainActor
private func height(_ names: [String], width: CGFloat) -> CGFloat {
    let rows = names.enumerated().map { index, name in
        OrdersBoardModel.FavourRow(id: "\(index)", name: name, colourHex: "#AA0000", value: 12, step: 0, perk: "")
    }
    return NSHostingView(
        rootView: FavourPillsView(rows: rows).frame(width: width).fixedSize(horizontal: false, vertical: true)
    ).fittingSize.height
}

private let long = "Die Gezeitenfahrer von Sturmklippenhafen"

@MainActor
@Suite("The order board's favour chips")
struct FavourPillsTests {
    @Test("short names share a line")
    func shortNamesShareALine() {
        #expect(height(["Kron", "Fen", "Oak"], width: 320) == height(["Kron"], width: 320))
    }

    @Test("a chip takes the next line before its name is cut")
    func aChipTakesTheNextLine() {
        #expect(height([long, long], width: 300) > height([long], width: 300) * 1.8)
    }

    @Test("a name wider than the board wraps instead of being cut")
    func aLongNameWraps() {
        #expect(height([long], width: 120) > height([long], width: 600) * 1.3)
    }
}
#endif
