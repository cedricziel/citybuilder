import CityCore
import CityRender2D
import Foundation
import SwiftUI
import Testing
@testable import CityUI

// The title's picture and the game's map run at once while a game opens, and only the game's
// may move what its sound hears. Spec: `rendering-2_5d` / Camera view callback.

#if os(macOS)
private final class NoSaves: SaveStoreFacade, @unchecked Sendable {
    func mostRecentSave() throws -> SaveSummary? {
        nil
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame(layout: .singleIsland, seed: 0)
    }
}

/// Stands in for the map: it tells whether the real one would report its camera.
private struct ReportStub: View {
    @Environment(\.reportsMapCamera) private var reports
    let mounted: (Bool) -> Void

    var body: some View {
        Color.clear.onAppear { mounted(reports) }
    }
}

@MainActor
private func wait(seconds: Double, until done: @MainActor () -> Bool) async throws {
    let end = Date(timeIntervalSinceNow: seconds)
    while !done(), Date() < end {
        try await Task.sleep(for: .milliseconds(10))
    }
}

/// In the suite of the hosted title tests: they swap the one renderer registry in turn.
extension HostedTitleRevealTests {
    @Test("scenario: only the game's map reports its camera")
    func onlyTheGameReportsItsCamera() async throws {
        let registry = SnapshotRendererRegistry.shared
        let previous = registry.factory
        defer { registry.factory = previous }
        var reports: [Bool] = []
        registry.factory = { _, _, _, _, _, _, _, _, _, _, _, _ in
            AnyView(ReportStub { reports.append($0) })
        }
        let viewModel = TitleScreenViewModel(saveStore: NoSaves(), sessionFactory: { GameSession(world: $0) })
        viewModel.holdsGameUnderTitle = true
        viewModel.revealTimeout = .seconds(60)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 800, height: 600), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: TitleScreenHost(viewModel: viewModel))
        defer { window.contentView = nil }

        // The title's town is built off the main thread first.
        try await wait(seconds: 30) { !reports.isEmpty }
        #expect(reports == [false])

        viewModel.commit(world: World.newGame())
        try await wait(seconds: 5) { reports.count > 1 }
        #expect(reports == [false, true])
    }
}
#endif
