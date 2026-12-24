import Testing
@testable import CityCore
@testable import CityUI

/// Frames at `lengths` seconds apart, the first one starting at `start`.
private func frames(_ lengths: [Double], from start: Double = 0) -> FrameTimes {
    var times = FrameTimes()
    var now = start
    times.note(frameAt: now)
    for length in lengths {
        now += length
        times.note(frameAt: now)
    }
    return times
}

private func isClose(_ value: Double?, _ expected: Double) -> Bool {
    value.map { abs($0 - expected) < 0.000_001 } ?? false
}

@Test("Average, worst and slow frames come from the time between frames")
func frameReading() {
    let times = frames([0.016, 0.050, 0.018, 0.034])
    #expect(isClose(times.average, 0.0295))
    #expect(isClose(times.worst, 0.050))
    // 34 ms is not over 34 ms.
    #expect(times.slowCount == 1)
}

@Test("One frame alone has no length yet")
func noReadingBeforeTwoFrames() {
    let times = frames([])
    #expect(times.average == nil && times.worst == nil && times.slowCount == 0)
}

@Test("scenario: The reading covers the last ten seconds")
func oldFramesDrop() {
    var times = frames([0.5])
    var now = 0.5
    for _ in 0 ..< 1100 {
        now += 0.01
        times.note(frameAt: now)
    }
    #expect(isClose(times.worst, 0.01))
    #expect(times.slowCount == 0)
}

@Test("The gap while the app was away is not a frame")
func restartSkipsTheGap() {
    var times = frames([0.016])
    times.restart()
    times.note(frameAt: 100)
    times.note(frameAt: 100.016)
    #expect(isClose(times.worst, 0.016))
    #expect(times.slowCount == 0)
}

@Test("The reading is two short lines, in English and German")
func readingText() {
    let times = frames([0.016, 0.050])
    #expect(times.lines(tickNanos: 8_240_000) == ["avg 33 · worst 50 ms", "1 over 34 ms · tick 8.2 ms"])
    Language.$scoped.withValue(.de) {
        #expect(times.lines(tickNanos: 8_240_000) == ["Ø 33 · max. 50 ms", "1 über 34 ms · Takt 8,2 ms"])
    }
    #expect(FrameTimes().lines(tickNanos: nil) == ["avg – · worst – ms", "0 over 34 ms · tick – ms"])
}

@MainActor
@Test("The session keeps the last tick's time")
func sessionKeepsTheLastTickTime() {
    let session = GameSession(world: World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1))
    #expect(session.lastTickNanos == nil)
    session.step()
    #expect((session.lastTickNanos ?? 0) > 0)
}
