import CityCore

/// One playing building loop. Production voices wrap an
/// `AVAudioPlayerNode`; tests use recorders.
@MainActor
protocol LoopVoice: AnyObject {
    /// Starts looping, fading in from silence.
    func start()
    /// Fades out, then stops and releases the node.
    func stop()
    /// The share of its own volume the loop plays at, gliding there if it already plays.
    func setGain(_ gain: Float)
    /// Which side it comes from, -1 left to 1 right.
    func setPan(_ pan: Float)
}

/// Keeps one voice per building loop for the loops `LoopSelection` lets
/// play, and starts and stops voices as loops come and go, the view
/// moves, or the session ends. The voices share the level `LoopMix` gives.
/// Spec: `audio-playback` / Loop players follow their buildings.
@MainActor
final class EntityLoopMixer {
    /// Builds the voice for a cue, starting at `phase` (0 to 1) of its loop.
    typealias VoiceFactory = (_ dispatched: DispatchedCue, _ phase: Double) -> LoopVoice?

    private let makeVoice: VoiceFactory
    private var wanted: [EntityID: DispatchedCue] = [:]
    private(set) var voices: [EntityID: LoopVoice] = [:]
    /// Each voice's place among the voices of its sound, which sets its phase.
    private var places: [EntityID: Int] = [:]
    /// What is on screen; nil until the renderer says, and every loop is then heard alike.
    private var view: CameraView?

    private let perSound: Int?

    init(perSound: Int? = nil, makeVoice: @escaping VoiceFactory) {
        self.perSound = perSound
        self.makeVoice = makeVoice
    }

    func want(_ dispatched: DispatchedCue) {
        guard let entity = dispatched.entity, wanted[entity] == nil else { return }
        wanted[entity] = dispatched
        refresh()
    }

    func stop(_ entity: EntityID) {
        guard wanted.removeValue(forKey: entity) != nil else { return }
        refresh()
    }

    func setView(_ view: CameraView?) {
        guard view != self.view else { return }
        self.view = view
        refresh()
    }

    /// How loud the town's murmur is to be. Every working workshop counts, heard or not.
    var murmur: Double {
        guard let view else { return 0 }
        let zoom = view.camera.zoom
        let inView = wanted.values.reduce(0) { sum, dispatched in
            guard dispatched.isSpatialized, let tile = dispatched.position else { return sum }
            return sum + ScreenRule.presence(of: tile, in: view)
        }
        return ScreenRule.murmur(zoom: zoom, inView: inView)
    }

    /// Silences every building loop, for the end of a game session.
    func stopAll() {
        wanted.removeAll()
        refresh()
    }

    /// Chooses the loops again and sets each one's level and side.
    func refresh() {
        let heard = wanted.mapValues(hear)
        let audible = LoopSelection.audible(
            heard.mapValues { $0?.gain },
            playing: Set(voices.keys),
            sounds: wanted.mapValues(\.cue.file),
            perSound: perSound
        )
        for (entity, voice) in voices where !audible.contains(entity) {
            voices.removeValue(forKey: entity)
            places.removeValue(forKey: entity)
            voice.stop()
        }
        var joining: [LoopVoice] = []
        for entity in audible.sorted(by: { $0.raw < $1.raw }) where voices[entity] == nil {
            guard let dispatched = wanted[entity] else { continue }
            let place = freePlace(for: dispatched.cue.file)
            guard let voice = makeVoice(dispatched, LoopPhase.phase(place: place)) else { continue }
            voices[entity] = voice
            places[entity] = place
            joining.append(voice)
        }
        // Set before the new voices start, so they fade in to their share.
        let share = LoopMix.gain(arrivals: voices.keys.map { heard[$0]??.gain ?? 1 })
        for (entity, voice) in voices {
            let place = heard[entity] ?? nil
            voice.setGain(share * Float(place?.gain ?? 1))
            voice.setPan(place?.pan ?? 0)
        }
        joining.forEach { $0.start() }
    }

    /// How a loop's place is heard; nil when it has none.
    private func hear(_ dispatched: DispatchedCue) -> ScreenRule.Heard? {
        guard let view, dispatched.isSpatialized, let tile = dispatched.position else { return nil }
        return ScreenRule.hear(tile, in: view)
    }

    /// The lowest place no playing voice of `sound` holds.
    private func freePlace(for sound: String) -> Int {
        let taken = Set(places.compactMap { wanted[$0.key]?.cue.file == sound ? $0.value : nil })
        var place = 0
        while taken.contains(place) {
            place += 1
        }
        return place
    }
}
