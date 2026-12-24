#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityUI

// The tester's findings on the town names in openspec/changes/safe-town-saves:
// the row beside its menu, and the name field's limit.

/// The width an iPhone SE leaves a row beside its ··· button.
private let narrowRow: CGFloat = 271

@MainActor
private func height(of content: SavedTownRowContent, width: CGFloat) -> CGFloat {
    NSHostingController(rootView: SavedTownRow(content: content) { Color.clear })
        .sizeThatFits(in: CGSize(width: width, height: 2000))
        .height
}

private func chapter(won: Bool) -> SavedTownRowContent {
    SavedTownRowContent(
        title: "Die erste Ernte",
        subtitle: GameText.string("towns.scenario", in: .de),
        result: won ? (GameText.string("towns.won", in: .de), true) : nil,
        detail: SavedTownsModel.unbroken("500 v. Chr. · 0 Einwohner"),
        played: "Gespielt: vor 6 Tagen"
    )
}

/// The Mac's type is smaller than an iPhone's, so narrower widths stand in
/// for a phone's too.
@MainActor
@Test("a won town's row stays a normal height at iPhone SE width", arguments: [narrowRow, 190, 150])
func wonRowKeepsANormalHeight(width: CGFloat) {
    let badgeLine: CGFloat = 24

    #expect(height(of: chapter(won: true), width: width) <= height(of: chapter(won: false), width: width) + badgeLine)
}

@Test("a town's details wrap only between whole items")
func detailsWrapBetweenItems() {
    let line = SavedTownsModel.unbroken("Mittelalter · 1205 · 25 Einwohner")

    #expect(line == "Mittelalter\u{A0}· 1205\u{A0}· 25\u{A0}Einwohner")
}

@Test("the name limit counts characters as the player sees them")
func limitCountsSeenCharacters() {
    let family = "👨‍👩‍👧‍👦"
    let umlaut = "a\u{308}"

    let limited = TownName.limited(String(repeating: umlaut, count: 23) + family + "x")

    #expect(limited == String(repeating: umlaut, count: 23) + family)
}

@MainActor
@Test("the rename field itself stops at the limit", arguments: [
    String(repeating: "a", count: 30),
    "Oberschwarzbach-am-Stein und mehr"
])
func fieldStopsAtTheLimit(typed: String) {
    let field = NSTextField()
    field.stringValue = typed

    NameFieldLimit.apply(to: field)

    #expect(field.stringValue == String(typed.prefix(TownName.limit)))
}
#endif
