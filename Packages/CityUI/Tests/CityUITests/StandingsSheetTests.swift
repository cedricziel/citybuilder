#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// A Mac sheet takes the size its content asks for, and a `List` asks for none (#794).
@MainActor
@Test("the Standings sheet asks a Mac for room for its list")
func standingsSheetHasRoomForItsList() {
    let world = World.newGame(layout: .archipelago, seed: 0, culture: .northernEuropean, difficulty: .hard)
    let panel = StandingsPanelView(model: StandingsPanelModel(world: world), done: {})

    let size = NSHostingView(rootView: panel).fittingSize

    #expect(size.width >= 420)
    #expect(size.height >= 360)
}
#endif
