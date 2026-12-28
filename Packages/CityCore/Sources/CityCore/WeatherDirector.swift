import Foundation

/// How strong each part of the weather is, 0 to 1.
public struct WeatherLevels: Hashable, Sendable {
    /// The softer, cooler light.
    public let light: Double
    /// How much of the rain or snow falls, or how thick the fog lies.
    public let fall: Double
    /// How wet the roads are.
    public let wet: Double

    public static let clear = WeatherLevels(light: 0, fall: 0, wet: 0)

    public init(light: Double, fall: Double, wet: Double) {
        self.light = light
        self.fall = fall
        self.wet = wet
    }
}

/// Runs the spell under way in real seconds: it starts the schedule's spells, lets the light lead
/// the fall in and out, holds while the game is paused and clears for a hazard or for a season that
/// cannot bring it. A renderer keeps one and calls `advance` once a frame. Spec: `weather`.
public struct WeatherDirector: Hashable, Sendable {
    /// The most time one frame may add, so a return from the background does not skip a spell.
    static let longestFrame = 0.1
    /// Ticks after a spell's start tick in which it may still begin.
    static let startWindow: UInt64 = 100
    /// A larger step of the clock is a jump, such as a loaded save.
    static let clockJump: UInt64 = 100
    static let lightFade = 4.0
    static let fallFade = 6.0
    static let dryingSeconds = 15.0
    static let hazardFade = 2.0
    static let seasonFade = 4.0
    static let forcedSeconds = 40.0

    /// The spell under way, or whose roads are still drying.
    public private(set) var spell: WeatherSpell?
    /// A kind that runs at once and again and again, whatever the season: the debug launch flag.
    public var forced: WeatherKind?
    private var age = 0.0
    /// What is left of a spell being cut short, 1 to 0.
    private var remaining = 1.0
    /// The seconds the cut takes, once one has begun; it then runs to its end.
    private var endingOver: Double?
    private var isForced = false
    private var lastTick: UInt64?
    private var spentSeason: UInt64?

    public init() {}

    /// - Parameters:
    ///   - hazard: a fire burns, or a blight or a fever is warned or under way.
    ///   - elapsed: real seconds since the last frame.
    ///   - running: false while the game is paused.
    public mutating func advance(tick: UInt64, seed: UInt64, hazard: Bool, elapsed: Double, running: Bool) {
        if let lastTick, tick < lastTick || tick - lastTick > Self.clockJump {
            spell = nil
            spentSeason = nil
        }
        lastTick = tick
        guard running else { return }
        let step = min(max(elapsed, 0), Self.longestFrame)
        if let current = spell {
            age += step
            let season = Season(rawValue: Int(tick / CalendarState.ticksPerSeason % 4)) ?? .spring
            if !isForced, !current.kind.falls(in: season) { cut(over: Self.seasonFade) }
            if hazard { cut(over: Self.hazardFade) }
            if let endingOver { remaining -= step / endingOver }
            if remaining <= 0 || age >= current.seconds + drying(current) {
                spell = nil
            }
        } else if !hazard {
            start(tick: tick, seed: seed)
        }
    }

    public var levels: WeatherLevels {
        guard let spell else { return .clear }
        let end = spell.seconds
        let light = ramp(0, Self.lightFade) * (1 - ramp(end - Self.lightFade, end))
        let fallIn = ramp(Self.lightFade, 2 * Self.lightFade)
        let fall = fallIn * (1 - ramp(end - Self.lightFade - Self.fallFade, end - Self.lightFade))
        let dried = ramp(end - Self.lightFade, end - Self.lightFade + Self.dryingSeconds)
        let wet = spell.kind == .rain ? fallIn * (1 - dried) : 0
        return WeatherLevels(light: light * remaining, fall: fall * remaining, wet: wet * remaining)
    }

    private mutating func start(tick: UInt64, seed: UInt64) {
        let season = tick / CalendarState.ticksPerSeason
        if let forced {
            begin(WeatherSpell(kind: forced, startTick: tick, seconds: Self.forcedSeconds))
            isForced = true
        } else if spentSeason != season, let next = due(season: season, tick: tick, seed: seed) {
            spentSeason = season
            begin(next)
        }
    }

    /// The season's spell, if `tick` is one it may start on.
    private func due(season: UInt64, tick: UInt64, seed: UInt64) -> WeatherSpell? {
        guard let spell = WeatherSchedule.spell(seed: seed, season: season), tick >= spell.startTick,
              tick - spell.startTick < Self.startWindow
        else { return nil }
        return spell
    }

    private mutating func begin(_ next: WeatherSpell) {
        spell = next
        age = 0
        remaining = 1
        endingOver = nil
        isForced = false
    }

    /// Ends the spell early, over `seconds` or over a shorter cut already under way.
    private mutating func cut(over seconds: Double) {
        endingOver = min(endingOver ?? seconds, seconds)
    }

    /// Seconds the spell stays after its light has returned, while the roads dry.
    private func drying(_ spell: WeatherSpell) -> Double {
        spell.kind == .rain ? Self.dryingSeconds - Self.lightFade : 0
    }

    private func ramp(_ from: Double, _ to: Double) -> Double {
        min(max((age - from) / (to - from), 0), 1)
    }
}
