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
    /// Whether the loop's distance and side are the mixer's to set, as nothing else places it.
    var placesItself: Bool { get }
    /// Which side a loop that places itself comes from, -1 left to 1 right.
    func setPan(_ pan: Float)
}

extension LoopVoice {
    var placesItself: Bool {
        false
    }

    func setPan(_: Float) {}
}

/// Keeps one voice per building loop for the loops `LoopSelection` lets
/// play, and starts and stops voices as loops come and go, the listener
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
    private var listener: TileCoordinate?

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

    /// Silences every building loop, for the end of a game session.
    func stopAll() {
        wanted.removeAll()
        refresh()
    }

    private func refresh() {
        let audible = LoopSelection.audible(
            wanted.mapValues(\.position),
            listener: listener,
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
        let gain = LoopMix.gain(arrivals: voices.keys.map(reaching))
        for (entity, voice) in voices {
            if voice.placesItself {
                voice.setGain(gain * Float(reaching(entity)))
                voice.setPan(pan(entity))
            } else {
                voice.setGain(gain)
            }
        }
        joining.forEach { $0.start() }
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

    private func pan(_ entity: EntityID) -> Float {
        guard let listener, let dispatched = wanted[entity], dispatched.isSpatialized,
              let tile = dispatched.position
        else { return 0 }
        return LoopMix.pan(from: listener, to: tile)
    }

    /// How much of `entity`'s loop reaches the listener; all of it when it has no place to be heard from.
    private func reaching(_ entity: EntityID) -> Double {
        guard let listener, let dispatched = wanted[entity], dispatched.isSpatialized,
              let tile = dispatched.position
        else { return 1 }
        return arrival(LoopSelection.distance(listener, tile))
    }
}
