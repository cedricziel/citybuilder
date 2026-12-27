import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "Workshops are heard by their place on screen".

/// An upright phone looking at the middle of tile (20, 20).
private func view(zoom: Double = 1, at centre: Double = 20.5) -> CameraView {
    CameraView(camera: Camera(centerX: centre, centerY: centre, zoom: zoom), width: 393, height: 852)
}

/// The tile `steps` to the screen's right of the one looked at: a step is one column on and one row back.
private func right(_ steps: Int) -> TileCoordinate {
    TileCoordinate(x: 20 + steps, y: 20 - steps)
}

private func decibels(_ gain: Double) -> Double {
    20 * log10(gain)
}

@Test("scenario: level falls from the middle of the view to silence beyond it")
func levelFallsFromTheMiddle() {
    #expect(ScreenRule.gain(reach: 0) == 1)
    #expect(ScreenRule.gain(reach: 0.25) == 1)
    #expect(abs(decibels(ScreenRule.gain(reach: 0.625)) + 6) < 0.01)
    #expect(abs(decibels(ScreenRule.gain(reach: 1)) + 12) < 0.01)
    #expect(abs(ScreenRule.gain(reach: 1.3) - ScreenRule.gain(reach: 1) / 2) < 1e-9)
    #expect(ScreenRule.gain(reach: 1.6) == 0)
    #expect(ScreenRule.gain(reach: 9) == 0)
}

@Test("scenario: a workshop's side and level follow its place on screen")
func sideAndLevelFollowTheScreen() {
    let middle = ScreenRule.hear(right(0), in: view())
    #expect(middle == ScreenRule.Heard(gain: 1, pan: 0))
    // Half the screen's width is 196 points, a step to the right 64.
    let east = ScreenRule.hear(right(3), in: view())
    let west = ScreenRule.hear(right(-3), in: view())
    #expect(east.pan > 0.6 && east.pan <= 0.8)
    #expect(west.pan < -0.6 && west.pan >= -0.8)
    #expect(east.gain < 1 && east.gain > 0.2)
    #expect(ScreenRule.hear(right(6), in: view()).gain == 0)
    // Down the screen is centred, and the taller side of an upright phone hears further.
    let down = ScreenRule.hear(TileCoordinate(x: 25, y: 25), in: view())
    #expect(down.pan == 0)
    #expect(down.gain > 0.5)
}

@Test("scenario: zooming in hears what you look at")
func zoomingInNarrowsWhatIsHeard() {
    #expect(ScreenRule.hear(right(3), in: view()).gain > 0)
    #expect(ScreenRule.hear(right(4), in: view(zoom: 4)).gain == 0)
    // However close, the view counts as four tiles wide at least.
    #expect(ScreenRule.hear(right(1), in: view(zoom: 4)).gain > 0.2)
}

@Test("scenario: zooming out leaves single workshops behind and keeps nature")
func zoomingOutLeavesNature() {
    #expect(ScreenRule.hear(right(0), in: view(zoom: 0.9)).gain == 1)
    let between = ScreenRule.hear(right(0), in: view(zoom: 0.56)).gain
    #expect(between > 0.3 && between < 0.7)
    #expect(ScreenRule.hear(right(0), in: view(zoom: 0.35)).gain == 0)
    #expect(ScreenRule.natureShare(zoom: 0.25) == 1)
    #expect(ScreenRule.natureShare(zoom: 1) == 1)
    #expect(abs(decibels(ScreenRule.natureShare(zoom: 4)) + 3) < 0.01)
}
