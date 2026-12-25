import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / Tool strip, the material chips on their own row
// (#534). Heights are compared between renders, so the Mac's smaller text
// does not matter; widths at iOS sizes are checked in `TightLabelBudgetTests`.
#if canImport(AppKit)
@MainActor
private func armed(_ kind: BuildingKind) -> GameSession {
    let session = GameSession()
    session.selectTool(.place(kind))
    return session
}

@MainActor
private func stripHeight(_ session: GameSession, stock: Int = 99, width: CGFloat) -> Int {
    // The credits add to the few goods a new game holds.
    session.world.testMaterialCredits = [.wood: stock, .planks: stock, .iron: stock]
    let renderer = ImageRenderer(content: ToolStripView(session: session, idiom: .phone).frame(width: width))
    return renderer.cgImage?.height ?? 0
}

@Test("two materials that do not fit beside the name take a second row")
@MainActor
func twoMaterialsTakeASecondRow() {
    let granary = armed(.granary)
    #expect(stripHeight(granary, width: 300) > stripHeight(granary, width: 700))
}

@Test("one material beside a short name keeps one row on a phone")
@MainActor
func oneMaterialKeepsOneRow() {
    #expect(stripHeight(armed(.house), width: 343) < stripHeight(armed(.granary), width: 343))
}

@Test(
    "the strip keeps its height when the stock gains digits",
    arguments: [BuildingKind.house, .granary, .sawmill, .steamEngine]
)
@MainActor
func stockDigitsDoNotChangeTheRows(kind: BuildingKind) {
    let session = armed(kind)
    for width in stride(from: CGFloat(260), through: 480, by: 10) {
        let heights = [0, 990, 1000, 999_000].map { stripHeight(session, stock: $0, width: width) }
        #expect(Set(heights).count == 1, "\(width) points wide: \(heights)")
    }
}
#endif
