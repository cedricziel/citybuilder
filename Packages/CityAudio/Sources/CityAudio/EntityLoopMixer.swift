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
}

/// Keeps one voice per building loop for the loops `LoopSelection` lets
/// play, and starts and stops voices as loops come and go, the listener
/// moves, or the session ends. The voices share the level `LoopMix` gives.
/// Spec: `audio-playback` / Loop players follow their buildings.
@MainActor
final class EntityLoopMixer {
    typealias VoiceFactory = (DispatchedCue) -> LoopVoice?

    private let makeVoice: VoiceFactory
    private var wanted: [EntityID: DispatchedCue] = [:]
    private(set) var voices: [EntityID: LoopVoice] = [:]
    private var listener: TileCoordinate?
    private var isHeld = false

    private let perSound: Int?
    /// How much of a loop that many tiles away reaches the listener, 0–1.
    private let arrival: (Double) -> Double

    init(perSound: Int? = nil, arrival: @escaping (Double) -> Double = { _ in 1 }, makeVoice: @escaping VoiceFactory) {
        self.perSound = perSound
        self.arrival = arrival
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

    func setListener(_ tile: TileCoordinate?) {
        guard tile != listener else { return }
        listener = tile
        refresh()
    }

    /// Silences the loops while the game stands still, and brings them back after.
    func setHeld(_ held: Bool) {
        guard held != isHeld else { return }
        isHeld = held
        refresh()
    }

    /// Silences every building loop, for the end of a game session.
    func stopAll() {
        wanted.removeAll()
        refresh()
    }

    private func refresh() {
        let audible = isHeld ? [] : LoopSelection.audible(
            wanted.mapValues(\.position),
            listener: listener,
            playing: Set(voices.keys),
            sounds: wanted.mapValues(\.cue.file),
            perSound: perSound
        )
        for (entity, voice) in voices where !audible.contains(entity) {
            voices.removeValue(forKey: entity)
            voice.stop()
        }
        var joining: [LoopVoice] = []
        for entity in audible.sorted(by: { $0.raw < $1.raw }) where voices[entity] == nil {
            guard let dispatched = wanted[entity], let voice = makeVoice(dispatched) else { continue }
            voices[entity] = voice
            joining.append(voice)
        }
        // Set before the new voices start, so they fade in to their share.
        let gain = LoopMix.gain(arrivals: voices.keys.map(reaching))
        for voice in voices.values {
            voice.setGain(gain)
        }
        joining.forEach { $0.start() }
    }

    /// How much of `entity`'s loop reaches the listener; all of it when it has no place to be heard from.
    private func reaching(_ entity: EntityID) -> Double {
        guard let listener, let dispatched = wanted[entity], dispatched.isSpatialized,
              let tile = dispatched.position
        else { return 1 }
        return arrival(LoopSelection.distance(listener, tile))
    }
}
