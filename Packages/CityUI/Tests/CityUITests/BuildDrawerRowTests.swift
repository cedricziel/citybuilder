import AppKit
import CityCore
import SwiftUI
import Testing
@testable import CityUI

@MainActor
private final class TileFrames {
    var frames: [BuildItem: CGRect] = [:]
}

@MainActor
private func tileFrames(of category: BuildCategory, in session: GameSession, layout: HUDLayout) -> [BuildItem: CGRect] {
    var rail = BuildRailModel()
    rail.toggle(category)
    let measured = TileFrames()
    let drawer = BuildDrawerView(session: session, rail: .constant(rail), layout: layout)
    let host = NSHostingView(rootView: drawer
        .onPreferenceChange(BuildDrawerTileFramesKey.self) { frames in
            MainActor.assumeIsolated { measured.frames = frames }
        })
    host.frame = CGRect(origin: .zero, size: host.fittingSize)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    return measured.frames
}

/// "Needs Mining" takes two lines and a price takes one.
@MainActor
@Test("the drawer tiles of a row share their top and their height", arguments: BuildCategory.allCases)
func drawerRowTilesShareTopAndHeight(_ category: BuildCategory) throws {
    let session = GameSession()
    let layout = HUDLayout.make(size: CGSize(width: 1180, height: 820), idiom: .pad)
    let frames = tileFrames(of: category, in: session, layout: layout)
    let kinds = BuildCategory.items(in: category, isHidden: session.isHidden)
    let first = try #require(kinds.first.flatMap { frames[$0] }, "no tile was measured")
    // As tall as its content, not stretched over the drawer.
    #expect((60 ... 130).contains(first.height))
    let columns = BuildDrawerView.columns(for: category, layout: layout)
    for start in stride(from: 0, to: kinds.count, by: columns) {
        let row = kinds[start ..< min(start + columns, kinds.count)].compactMap { frames[$0] }
        #expect(Set(row.map { $0.minY.rounded() }).count <= 1, "tops differ: \(row.map(\.minY))")
        #expect(Set(row.map { $0.height.rounded() }).count <= 1, "heights differ: \(row.map(\.height))")
    }
}

@MainActor
@Test("the Decor drawer shows its eight pieces in two rows of four")
func theDecorDrawerHasTwoRows() {
    let layout = HUDLayout.make(size: CGSize(width: 1180, height: 820), idiom: .pad)
    let frames = tileFrames(of: .decor, in: GameSession(), layout: layout)

    #expect(frames.count == 8)
    #expect(Set(frames.values.map { $0.minY.rounded() }).count == 2)
}
