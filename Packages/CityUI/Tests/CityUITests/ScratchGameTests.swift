import Foundation
import Testing
@testable import CityCore
@testable import CityUI

private struct NoSaves: SaveStoreFacade {
    func mostRecentSave() throws -> SaveSummary? {
        nil
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }
}

private final class Flags: FlagStoring {
    var set: Set<String> = []

    func flag(forKey key: String) -> Bool {
        set.contains(key)
    }

    func setFlag(_ value: Bool, forKey key: String) {
        if value { set.insert(key) } else { set.remove(key) }
    }
}

@MainActor
@Suite("Scratch game")
struct ScratchGameTests {
    private func title(offered: Bool) -> TitleScreenViewModel {
        let title = TitleScreenViewModel(saveStore: NoSaves(), sessionFactory: { GameSession(world: $0) })
        title.testTown = TestTownSource(isOffered: { offered }, load: { World.newGame(layout: .archipelago, seed: 0) })
        return title
    }

    @Test("the test town opens once the build is known to offer it, with Settings closed")
    func opens() async throws {
        let title = title(offered: true)
        #expect(!title.offersTestTown)
        title.openTestTown()
        #expect(title.committedSession == nil)

        await title.checkTestTown()
        #expect(title.offersTestTown)
        title.presentingSettings = true
        title.openTestTown()

        let session = try #require(title.committedSession)
        #expect(session.isScratch)
        #expect(session.campaignProgress == nil)
        #expect(!title.presentingSettings)
    }

    @Test("a build that does not offer the test town can't open it")
    func notOffered() async {
        let title = title(offered: false)
        await title.checkTestTown()
        title.openTestTown()
        #expect(!title.offersTestTown)
        #expect(title.committedSession == nil)
    }

    @Test("a scratch game reads which hints were seen and marks none")
    func hints() {
        let flags = Flags()
        flags.setFlag(true, forKey: CoachmarkStore.pinchZoomKey)
        let session = GameSession(world: World.newGame())
        session.isScratch = true

        let store = session.coachmarks(keptIn: flags)
        #expect(!store.shouldShowPinchZoomHint)
        #expect(store.shouldShowTouchPlacementHint)
        store.dismissTouchPlacementHint()
        #expect(flags.set == [CoachmarkStore.pinchZoomKey])

        session.isScratch = false
        session.coachmarks(keptIn: flags).dismissTouchPlacementHint()
        #expect(flags.set.contains(CoachmarkStore.touchPlacementKey))
    }
}
