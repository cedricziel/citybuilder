import CityCore
import Testing
@testable import CityAudio

// Spec `audio-playback`: "Workshops are heard by their place on screen": which loops have a place.

@MainActor
private final class Voice: LoopVoice {
    private(set) var gain: Float = -1
    private(set) var pan: Float = -2
    func start() {}
    func stop() {}
    func setGain(_ gain: Float) {
        self.gain = gain
    }

    func setPan(_ pan: Float) {
        self.pan = pan
    }
}

@MainActor
@Test("scenario: a loop without a place plays in the middle at its own level", arguments: [false, true])
func loopWithoutAPlacePlaysInTheMiddle(optedOut: Bool) {
    let voice = Voice()
    let mixer = EntityLoopMixer { _, _ in voice }
    mixer.setView(viewOn(TileCoordinate(x: 0, y: 0)))
    // Either it says it has none, or none is known yet. Both are far off screen or nowhere.
    let cue = Bindings.Cue(file: "loop/a.caf", bus: .loop, loop: true, spatialize: optedOut ? false : nil)
    let position = optedOut ? TileCoordinate(x: 90, y: 0) : nil
    mixer.want(DispatchedCue(cue: cue, position: position, entity: EntityID(raw: 1)))
    #expect(voice.gain == 1)
    #expect(voice.pan == 0)
}
