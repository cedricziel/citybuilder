import CityCore
import Testing
@testable import CityUI

// Haptic feedback for placement, refusal and event warnings. What the
// device feels cannot be checked here, only which feedback is asked for.

@MainActor
private final class RecordingHaptics: HapticPlaying {
    var played: [HapticFeedback] = []

    func play(_ feedback: HapticFeedback) {
        played.append(feedback)
    }
}

@MainActor
private func hapticSession() -> (GameSession, RecordingHaptics) {
    let session = GameSession(world: World.fixtureWithTerrain(width: 6, height: 6, fill: .grass, seed: 1))
    let haptics = RecordingHaptics()
    session.haptics = haptics
    session.confirmsBuildingPlacement = false
    return (session, haptics)
}

@MainActor
@Suite("Haptics")
struct HapticsTests {
    @Test("placing a road gives one light placement tap")
    func placing() {
        let (session, haptics) = hapticSession()
        session.selectTool(.place(.road))
        session.handleTap(at: TileCoordinate(x: 2, y: 2))
        #expect(haptics.played == [.placed])
    }

    @Test("a refused placement gives one refusal and no placement tap")
    func refusing() {
        let (session, haptics) = hapticSession()
        session.selectTool(.place(.road))
        session.handleTap(at: TileCoordinate(x: 99, y: 99))
        #expect(haptics.played == [.refused])
    }

    @Test("tapping one tile again before the tick queues and taps once")
    func repeatedTap() {
        let (session, haptics) = hapticSession()
        session.selectTool(.place(.road))
        session.handleTap(at: TileCoordinate(x: 2, y: 2))
        session.handleTap(at: TileCoordinate(x: 2, y: 2))
        #expect(haptics.played == [.placed])
        #expect(session.world.pendingCommands == [.place(.road, at: TileCoordinate(x: 2, y: 2))])
    }

    @Test("confirming a placement gives one placement tap")
    func confirming() {
        let (session, haptics) = hapticSession()
        session.confirmsBuildingPlacement = true
        session.selectTool(.place(.house))
        session.handleTap(at: TileCoordinate(x: 2, y: 2))
        #expect(haptics.played.isEmpty)
        session.confirmPendingPlacement()
        #expect(haptics.played == [.placed])
    }

    @Test("moving a ghost gives no haptic, even onto a refused tile")
    func movingAGhost() {
        let (session, haptics) = hapticSession()
        session.confirmsBuildingPlacement = true
        session.world.enqueue(.place(.road, at: TileCoordinate(x: 4, y: 4)))
        session.step()
        session.selectTool(.place(.house))
        session.handleTap(at: TileCoordinate(x: 2, y: 2))
        session.handleTap(at: TileCoordinate(x: 4, y: 4))
        #expect(session.pendingPlacement?.anchor == TileCoordinate(x: 4, y: 4))
        #expect(haptics.played.isEmpty)
        session.handleTap(at: TileCoordinate(x: 1, y: 1))
        session.confirmPendingPlacement()
        #expect(haptics.played == [.placed])
    }

    @Test("confirming the same placement again before the tick queues and taps once")
    func confirmingTwice() {
        let (session, haptics) = hapticSession()
        session.confirmsBuildingPlacement = true
        session.selectTool(.place(.house))
        for _ in 0 ..< 2 {
            session.handleTap(at: TileCoordinate(x: 2, y: 2))
            session.confirmPendingPlacement()
        }
        #expect(haptics.played == [.placed])
        #expect(session.world.pendingCommands == [.place(.house, at: TileCoordinate(x: 2, y: 2))])
        #expect(session.pendingPlacement == nil)
    }

    @Test("confirming a refused placement gives one refusal")
    func confirmingRefused() {
        let (session, haptics) = hapticSession()
        session.confirmsBuildingPlacement = true
        session.selectTool(.place(.house))
        session.handleTap(at: TileCoordinate(x: 99, y: 99))
        session.confirmPendingPlacement()
        #expect(haptics.played == [.refused])
    }

    @Test("painting a road by dragging gives no haptic")
    func dragging() {
        let (session, haptics) = hapticSession()
        session.selectTool(.place(.road))
        session.handleDrag(at: TileCoordinate(x: 1, y: 1))
        session.handleDrag(at: TileCoordinate(x: 2, y: 1))
        #expect(haptics.played.isEmpty)
    }

    @Test("a seasonal event warning gives one warning")
    func eventWarning() {
        let (session, haptics) = hapticSession()
        session.noteBannerEvents(in: [.seasonalEventWarned(event: .fire, onset: .summer)])
        #expect(haptics.played == [.warning])
    }

    @Test("a friendly festival request gives no warning")
    func festivalRequest() {
        let (session, haptics) = hapticSession()
        session.noteBannerEvents(in: [.seasonalEventWarned(event: .festival, onset: .summer)])
        #expect(haptics.played.isEmpty)
    }

    @Test("a won scenario gives a success")
    func scenarioWon() {
        let (session, haptics) = hapticSession()
        session.noteBannerEvents(in: [.scenarioWon])
        #expect(haptics.played == [.success])
    }

    @Test("a completed monument gives a success")
    func monument() {
        let (session, haptics) = hapticSession()
        session.noteBannerEvents(in: [.monumentCompleted(building: EntityID(raw: 2))])
        #expect(haptics.played == [.success])
    }

    @Test("other events stay silent")
    func quiet() {
        let (session, haptics) = hapticSession()
        session.noteBannerEvents(in: [.commissionEnded(building: EntityID(raw: 4))])
        #expect(haptics.played.isEmpty)
    }
}
