import Testing
@testable import CityUI

// Spec `audio-playback`: "A paused game quietens its work".

@MainActor
@Test("scenario: the session reports when it stands still")
func sessionReportsStandingStill() {
    let session = GameSession()
    var reports: [Bool] = []
    session.audioPauseConsumer = { reports.append($0) }
    session.timerFired()
    session.isPaused = true
    session.timerFired()
    session.isPaused = false
    session.timerFired()
    #expect(reports == [false, true, false])
}
