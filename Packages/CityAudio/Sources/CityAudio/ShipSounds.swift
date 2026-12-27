import CityCore
import Foundation

/// A ship sound on a voice of its own, so it can be faded.
@MainActor
protocol ShipVoice: AnyObject {
    func start(fade: Double)
    func stop(fade: Double)
}

/// Sounds the player's ships: one-shots for what they do, and one water loop for those under way
/// near the camera. Spec: `audio-playback` / Ship sounds.
@MainActor
final class ShipSounds {
    /// How the sounds reach the engine; tests record instead.
    struct Output {
        /// Plays a one-shot at `volume` and returns its voice and length in seconds.
        let play: (Bindings.Cue, Float) -> (voice: ShipVoice, seconds: Double)?
        let startWater: (Bindings.Cue) -> Void
        let setWaterGain: (String, Float) -> Void
        let stopWater: (String) -> Void
    }

    /// Full volume this many tiles from the camera's centre, silent from the second.
    static let fullWithin = 8.0
    static let silentBeyond = 24.0
    private static let alarmFadeSeconds = 0.25

    private struct Playing {
        let file: String
        let voice: ShipVoice
        let endsAt: TimeInterval
    }

    private let cues: [ShipSound: Bindings.Cue]
    private let output: Output
    private let now: () -> TimeInterval

    private var watch = ShipWatch()
    private var gate = ShipSoundGate()
    private var listener: TileCoordinate?
    /// Seconds the game has run, for how long a ship waits in port.
    private var played: TimeInterval = 0
    private var alarmUntil: TimeInterval = 0
    private var playing: [Playing] = []
    /// A sail that waits for its ship's cargo to end.
    private var follow: (moment: ShipMoment, at: TimeInterval)?
    private var underWay: [ShipPoint] = []
    private var waterGain: Float?

    init(cues bindings: [String: [Bindings.Cue]], output: Output, now: @escaping () -> TimeInterval) {
        cues = ShipSound.allCases.reduce(into: [:]) { cues, sound in
            cues[sound] = bindings[sound.key]?.first
        }
        self.output = output
        self.now = now
    }

    /// The files of the one-shots that play.
    var sounding: [String] {
        playing.map(\.file)
    }

    func setListener(_ tile: TileCoordinate?) {
        listener = tile
    }

    /// Sounds what the ships did since the last snapshot. Call it after the tick's events, so an
    /// alarm of the same tick is already known.
    func consume(_ snapshot: WorldSnapshot) {
        underWay = snapshot.ships.filter { ship in
            ship.owner == .player && (ship.state == .sailing || ship.state == .returning)
                && ship.routeID.flatMap { snapshot.routes[$0]?.state } != .paused
        }.map { ShipPoint($0.position) }

        var loading: Set<EntityID> = []
        for moment in watch.moments(in: snapshot, played: played) {
            if moment.sound == .sail, loading.contains(moment.ship), let last = playing.last {
                follow = (moment, last.endsAt)
            } else if start(moment), moment.sound == .cargo {
                loading.insert(moment.ship)
            }
        }
    }

    /// An alarm plays for `seconds`: ship sounds fade and none starts.
    func alarm(lasting seconds: TimeInterval) {
        alarmUntil = max(alarmUntil, now() + seconds)
        silenceOneShots()
    }

    /// Moves on by `dt` seconds of the audio clock; `still` while the game does not advance.
    func tick(dt: Double, still: Bool) {
        let time = now()
        if still {
            follow = nil
        } else {
            // The first firing after the app was away carries the whole gap.
            played += min(dt, SimulationPulse.longestStep)
        }
        for sound in playing where sound.endsAt <= time {
            sound.voice.stop(fade: 0)
        }
        playing.removeAll { $0.endsAt <= time }
        if let due = follow, due.at <= time {
            follow = nil
            start(due.moment, followingCargo: true)
        }
        glideWater(dt: dt, still: still)
    }

    /// Stops every ship sound and forgets the ships, for the end of a game.
    func endSession() {
        silenceOneShots()
        stopWater()
        watch = ShipWatch()
        gate = ShipSoundGate()
        listener = nil
        underWay = []
        played = 0
        alarmUntil = 0
    }

    /// Plays `moment`'s sound, unless an alarm, the distance or a limit holds it back.
    @discardableResult
    private func start(_ moment: ShipMoment, followingCargo: Bool = false) -> Bool {
        let time = now()
        let loudness = loudness(at: moment.point)
        guard loudness > 0, time >= alarmUntil, let cue = cues[moment.sound],
              gate.admits(moment.sound, port: moment.port, at: time, followingCargo: followingCargo),
              let (voice, seconds) = output.play(cue, loudness * (cue.volume ?? 1))
        else { return false }
        voice.start(fade: 0)
        playing.append(Playing(file: cue.file, voice: voice, endsAt: time + seconds))
        return true
    }

    private func silenceOneShots() {
        follow = nil
        for sound in playing {
            sound.voice.stop(fade: Self.alarmFadeSeconds)
        }
        playing = []
    }

    private func glideWater(dt: Double, still: Bool) {
        guard let cue = cues[.water] else { return }
        let loudest = still ? 0 : underWay.map(loudness(at:)).max() ?? 0
        let target = loudest * (cue.volume ?? 1)
        if waterGain == nil {
            guard target > 0 else { return }
            output.startWater(cue)
        }
        let next = AmbientScene.glide(waterGain ?? 0, toward: target, by: AmbientScene.ratePerSecond * Float(dt))
        if next <= 0, target <= 0 {
            stopWater()
        } else if next != waterGain {
            waterGain = next
            output.setWaterGain(cue.file, next)
        }
    }

    private func stopWater() {
        guard waterGain != nil, let cue = cues[.water] else { return }
        waterGain = nil
        output.stopWater(cue.file)
    }

    private func loudness(at point: ShipPoint) -> Float {
        guard let listener else { return 0 }
        let distance = point.distance(to: ShipPoint(listener))
        return Float(min(1, max(0, (Self.silentBeyond - distance) / (Self.silentBeyond - Self.fullWithin))))
    }
}
