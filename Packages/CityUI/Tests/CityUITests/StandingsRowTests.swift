#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityUI

/// The width of a Standings row on a 375 point phone.
private let smallPhoneRow: CGFloat = 311

@MainActor
private func height(name: String, age: String) -> CGFloat {
    let row = StandingsPanelModel.Row(
        id: 0, name: name, colourHex: "#000000", population: "480", age: age, wealth: "$30,775", isPlayer: true
    )
    // A phone's body and caption sizes; a Mac's are smaller.
    let view = StandingsRowView(row: row).font(.system(size: 17)).environment(\.standingsCaption, .system(size: 12))
    return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: smallPhoneRow, height: 1000)).height
}

@MainActor
@Test("no island or age name breaks over two lines on a small phone", arguments: [
    ("Tidemoor", "Renaissance"),
    ("Ravenshore", "Industriezeitalter")
])
func standingsNamesStayWhole(name: String, age: String) {
    #expect(height(name: name, age: age) == height(name: "A", age: "B"))
}
#endif
