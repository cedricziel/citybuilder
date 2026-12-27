import CityCore
import Foundation
@testable import CityAudio

/// A harbour of two ports and one route between them, told as snapshots.
enum Harbour {
    static let here = EntityID(raw: 10)
    static let there = EntityID(raw: 11)
    static let route = EntityID(raw: 1)
    /// Where `here` moors its ships; `there` lies 40 tiles east.
    static let mooring = TileCoordinate(x: 20, y: 20)

    static func ship(
        _ state: ShipState, id: UInt32 = 100, x: Int = mooring.x, waypoint: Int = 0,
        cargo: [Good: Int] = [:], owner: Owner = .player
    ) -> Ship {
        Ship(
            id: EntityID(raw: id), position: Fixed2D(x: Fixed(Int32(x)), y: Fixed(Int32(mooring.y))),
            heading: .zero, routeID: state == .idle ? nil : route, waypointIdx: waypoint, cargo: cargo,
            state: state, shipClass: .default, owner: owner
        )
    }

    static func snapshot(_ ships: [Ship], routeState: RouteState = .active, ports: [TileCoordinate]? = nil) -> WorldSnapshot {
        let tiles = ports ?? [mooring, TileCoordinate(x: mooring.x + 40, y: mooring.y)]
        let buildings = zip([here, there], tiles).map { id, tile in
            (id, Building(id: id, kind: .port, anchor: tile, state: .operational, shipAnchor: tile))
        }
        let line = Route(
            id: route, waypoints: [.port(id: here), .port(id: there)], manifest: [:],
            speed: Fixed(raw: 2048), state: routeState
        )
        return WorldSnapshot(
            tickCount: 0, simulatedTime: .zero, mapWidth: 0, mapHeight: 0, terrainGrid: [], occupiedTiles: [:],
            buildings: Dictionary(uniqueKeysWithValues: buildings), carriers: [], ships: ships, routes: [route: line],
            economy: Economy(), totalPopulation: 0, camera: Camera()
        )
    }
}

/// Ship sounds with a hand-turned clock, recording what they play.
@MainActor
final class ShipRig {
    final class Voice: ShipVoice {
        let file: String
        let volume: Float
        private(set) var isStopped = false

        init(file: String, volume: Float) {
            self.file = file
            self.volume = volume
        }

        func start(fade _: Double) {}
        func stop(fade _: Double) {
            isStopped = true
        }
    }

    static let cargoSeconds = 1.4

    private(set) var voices: [Voice] = []
    private(set) var waterGain: Float?
    private var time: TimeInterval = 1000

    private(set) lazy var sounds = ShipSounds(
        cues: [
            "ship.bell": [Bindings.Cue(file: "bell", volume: 0.4)],
            "ship.cargo": [Bindings.Cue(file: "cargo", volume: 0.45)],
            "ship.sail": [Bindings.Cue(file: "sail", volume: 0.35)],
            "ship.water": [Bindings.Cue(file: "water", bus: .ambient, volume: 0.5, loop: true)]
        ],
        output: ShipSounds.Output(
            play: { [unowned self] cue, volume in
                let voice = Voice(file: cue.file, volume: volume)
                voices.append(voice)
                return (voice, Self.cargoSeconds)
            },
            startWater: { [unowned self] _ in waterGain = 0 },
            setWaterGain: { [unowned self] _, gain in waterGain = gain },
            stopWater: { [unowned self] _ in waterGain = nil }
        ),
        now: { [unowned self] in time }
    )

    var played: [String] {
        voices.map(\.file)
    }

    /// A rig listening at `here`'s mooring, or `tiles` west of it.
    init(tilesAway tiles: Int = 0) {
        sounds.setListener(TileCoordinate(x: Harbour.mooring.x - tiles, y: Harbour.mooring.y))
    }

    func see(_ ships: Ship..., routeState: RouteState = .active) {
        sounds.consume(Harbour.snapshot(ships, routeState: routeState))
    }

    /// The app is suspended for `seconds`: the audio clock's next firing carries them all.
    func away(_ seconds: Double) {
        time += seconds
        sounds.tick(dt: seconds, still: false)
    }

    /// Lets `seconds` pass in the clock's 0.1 s steps.
    func wait(_ seconds: Double, still: Bool = false) {
        for _ in 0 ..< Int((seconds * 10).rounded()) {
            time += 0.1
            sounds.tick(dt: 0.1, still: still)
        }
    }
}
