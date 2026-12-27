import CityCore

/// Mixes the ambient beds by context: the current season's bed, softened
/// near the sea, the coastal bed swelling with the share of water
/// around the middle of the view, and the harbour bed over it where a port
/// or shipyard is seen, and the town's murmur when it is seen from above. Gains glide toward their targets by wall-clock
/// time, so beds crossfade at the same pace at any game speed and while
/// paused. Spec: `audio-playback` / Ambient beds follow season
/// and shore.
@MainActor
public final class AmbientScene {
    static let radius = 6
    /// Gain change per second: a full crossfade takes 4 seconds.
    static let ratePerSecond: Float = 0.25
    /// The harbour and the murmur keep up with the camera: they come and go in 2 seconds at most.
    static let viewRatePerSecond: Float = 0.5
    /// The murmur's gain at its loudest: under the nature beds.
    static let murmurLevel: Float = 0.7

    private let seasons: [Season: String]
    private let coast: String?
    private let harbour: String?
    private let murmur: String?
    /// How loud the murmur is to be, 0 to 1, by the work in view.
    private let work: () -> Double
    private let start: (String) -> Void
    private let setGain: (String, Float) -> Void
    private let stop: (String) -> Void

    private var season: Season?
    private var seaShare = 0.0
    private var view: CameraView?
    private var snapshot: WorldSnapshot?
    private(set) var gains: [String: Float] = [:]

    init(
        seasons: [Season: String],
        coast: String?,
        harbour: String? = nil,
        murmur: String? = nil,
        work: @escaping () -> Double = { 0 },
        start: @escaping (String) -> Void,
        setGain: @escaping (String, Float) -> Void,
        stop: @escaping (String) -> Void
    ) {
        self.seasons = seasons
        self.coast = coast
        self.harbour = harbour
        self.murmur = murmur
        self.work = work
        self.start = start
        self.setGain = setGain
        self.stop = stop
    }

    /// The scene for a bindings section that names seasonal beds, playing
    /// through `player`; nil for a section without them.
    convenience init?(section: Bindings.AmbientSection?, player: EngineCuePlayer) {
        let seasons = section?.seasonFiles ?? [:]
        guard !seasons.isEmpty else { return nil }
        let harbour = section?.harbour
        let murmur = section?.murmur
        self.init(
            seasons: seasons,
            coast: section?.coast,
            harbour: harbour,
            murmur: murmur,
            work: { [weak player] in player?.murmurGain ?? 0 },
            start: { [weak player] path in
                // The murmur is the workshops heard together, so it plays on their bus.
                let bus: AudioBus = path == murmur ? .loop : .ambient
                let cue = Bindings.Cue(file: path, bus: bus, volume: 0, loop: true, spatialize: false)
                var bed = DispatchedCue(cue: cue)
                bed.isWork = path == harbour
                player?.play(bed)
            },
            setGain: { [weak player] path, gain in player?.setLoopVolume(path: path, volume: gain) },
            stop: { [weak player] path in player?.stopLoop(path: path) }
        )
    }

    /// The gain each bed is gliding toward; empty until a snapshot arrives.
    var targets: [String: Float] {
        guard let season else { return [:] }
        // Close in, nature steps back a little behind the workshops.
        let nature = view.map { ScreenRule.natureShare(zoom: $0.camera.zoom) } ?? 1
        var targets: [String: Float] = [:]
        for (each, path) in seasons {
            targets[path] = each == season ? Float((1 - seaShare / 2) * nature) : 0
        }
        if let coast {
            targets[coast] = Float(Self.surf(seaShare) * nature)
        }
        if let harbour {
            targets[harbour] = Float(harbourLevel(playing: gains[harbour] != nil))
        }
        if let murmur {
            let level = work()
            let least = gains[murmur] == nil ? LoopSelection.joinGain : LoopSelection.leaveGain
            targets[murmur] = level >= least ? Float(level) * Self.murmurLevel : 0
        }
        return targets
    }

    public func consumeSnapshot(_ snapshot: WorldSnapshot) {
        let first = self.snapshot == nil
        self.snapshot = snapshot
        season = snapshot.date.season
        if first { updateSeaShare() }
    }

    /// Follows what is on screen.
    public func setView(_ view: CameraView?) {
        let before = self.view?.camera.centerTile()
        self.view = view
        if view == nil { seaShare = 0 }
        if view?.camera.centerTile() != before { updateSeaShare() }
    }

    /// Stops every bed and forgets the game, for the end of a session.
    public func endSession() {
        for path in gains.keys.sorted() {
            stop(path)
        }
        gains.removeAll()
        snapshot = nil
        season = nil
        view = nil
        seaShare = 0
    }

    /// Moves every gain toward its target by `dt` seconds' worth,
    /// starting and stopping beds.
    public func tick(dt: Double) {
        for (path, target) in targets {
            let followsView = path == harbour || path == murmur
            let step = (followsView ? Self.viewRatePerSecond : Self.ratePerSecond) * Float(dt)
            let current = gains[path]
            if current == nil {
                guard target > 0 else { continue }
                start(path)
            }
            let from = current ?? 0
            // Snap within a step (plus rounding slack) so 40 steps of 0.025 land on 1.
            let next = abs(target - from) <= step * 1.001 ? target
                : from + (target > from ? step : -step)
            if next <= 0, target <= 0 {
                gains[path] = nil
                stop(path)
            } else if next != current {
                gains[path] = next
                setGain(path, next)
            }
        }
    }

    private func updateSeaShare() {
        guard let snapshot, let view else { return }
        seaShare = Self.seaShare(in: snapshot, around: view.camera.centerTile())
    }

    /// The shore bed's gain where `seaShare` of the tiles around are water.
    private static func surf(_ seaShare: Double) -> Double {
        min(1, seaShare * 1.5)
    }

    /// The shore bed's own gain at the best seen harbour, so the two keep the balance they were made
    /// with, turned down as the screen rule turns that place down. A bed takes more to start than to
    /// keep, so a harbour at the edge of silence doesn't start and stop it.
    private func harbourLevel(playing: Bool) -> Double {
        guard let snapshot, let view, let seen = Self.seenHarbour(in: snapshot, view: view),
              seen.gain >= (playing ? LoopSelection.leaveGain : LoopSelection.joinGain)
        else { return 0 }
        return seen.gain * Self.surf(Self.seaShare(in: snapshot, around: seen.tile))
    }

    /// The tile of the player's working ports and shipyards that is heard best in `view`. Building
    /// sites, burning buildings, ruins and rival towns are silent.
    static func seenHarbour(in snapshot: WorldSnapshot, view: CameraView) -> (tile: TileCoordinate, gain: Double)? {
        snapshot.buildings.values
            .filter { building in
                (building.kind == .port || building.kind == .shipyard)
                    && building.state == .operational && building.owner == .player
            }
            .flatMap { $0.footprint.tiles(anchor: $0.anchor) }
            .map { (tile: $0, gain: ScreenRule.hear($0, in: view).gain) }
            .max { ($0.gain, $1.tile.y, $1.tile.x) < ($1.gain, $0.tile.y, $0.tile.x) }
    }

    /// The share of on-map tiles within `radius` of `tile` that are water.
    static func seaShare(in snapshot: WorldSnapshot, around tile: TileCoordinate, radius: Int = radius) -> Double {
        var water = 0
        var total = 0
        for y in (tile.y - radius) ... (tile.y + radius) {
            for x in (tile.x - radius) ... (tile.x + radius) {
                guard let terrain = snapshot.terrain(at: TileCoordinate(x: x, y: y)) else { continue }
                total += 1
                if terrain == .water { water += 1 }
            }
        }
        return total == 0 ? 0 : Double(water) / Double(total)
    }
}
