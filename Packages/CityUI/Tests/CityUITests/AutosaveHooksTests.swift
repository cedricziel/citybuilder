import CityCore
import Foundation
import Testing
@testable import CityUI

@MainActor
@Suite("Autosave hooks")
struct AutosaveHooksTests {
    @Test("each step that ran calls the play-step hook, a paused one does not")
    func playStepHook() {
        let session = GameSession()
        var steps = 0
        session.onPlayStep = { steps += 1 }
        session.step()
        session.step()
        session.isPaused = true
        session.step()
        #expect(steps == 2)
    }

    @Test("crossing into a new season calls the season hook once")
    func seasonHook() {
        let session = GameSession()
        var seasons = 0
        session.onSeasonChange = { seasons += 1 }
        while session.world.tickCount < CalendarState.ticksPerSeason + 5 {
            session.step()
        }
        #expect(seasons == 1)
    }

    @Test("a failed autosave shows a banner")
    func failureBanner() {
        let session = GameSession()
        session.noteAutosaveFailed(townIsSaved: true)
        session.noteAutosaveFailed(townIsSaved: true)
        session.step()
        #expect(session.banner?.title == GameText.string("banner.autosaveFailed.title"))
    }

    private func shown(_ session: GameSession, steps: Int) -> Set<String> {
        var titles: Set<String> = []
        for _ in 0 ..< steps {
            session.step()
            if let banner = session.banner { titles.insert(banner.title) }
        }
        return titles
    }

    @Test("failures in a row are announced once, and again after three minutes or a save")
    func failureBannerRepeats() {
        let session = GameSession()
        let start = Date(timeIntervalSince1970: 1_000_000)
        let title = GameText.string("banner.autosaveFailed.title")
        // Long enough for a banner to show and hide again.
        func announced(at seconds: TimeInterval) -> Bool {
            session.noteAutosaveFailed(townIsSaved: true, now: start.addingTimeInterval(seconds))
            return shown(session, steps: 200).contains(title)
        }
        #expect(announced(at: 0))
        #expect(!announced(at: 120))
        #expect(announced(at: 180))
        #expect(!announced(at: 300))
        session.noteSaveSucceeded()
        #expect(announced(at: 301))
        // A clock set back doesn't silence it.
        #expect(announced(at: 100))
    }

    @Test("a save that works drops a failure that hasn't shown yet")
    func successDropsAWaitingFailure() {
        let session = GameSession()
        session.noteSaveFailure(CocoaError(.fileWriteOutOfSpace))
        session.noteAutosaveFailed(townIsSaved: false)
        session.noteSaveSucceeded()
        #expect(!shown(session, steps: 600).contains(GameText.string("banner.autosaveFailed.title")))
    }

    @Test("the pause menu says how long ago the last autosave was")
    func autosaveLine() {
        let session = GameSession()
        let now = Date(timeIntervalSince1970: 2_000_000)
        #expect(session.autosaveLine(now: now) == nil)
        session.lastAutosave = now.addingTimeInterval(-20)
        #expect(session.autosaveLine(now: now) == GameText.string("pause.autosaved", "now"))
        session.lastAutosave = now.addingTimeInterval(-300)
        #expect(session.autosaveLine(now: now)?.contains("5") == true)
    }
}
