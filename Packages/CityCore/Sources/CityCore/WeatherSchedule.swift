import Foundation

/// What a spell of weather brings. Spec: `weather`.
public enum WeatherKind: Hashable, Sendable, CaseIterable {
    case snow, rain, coastFog

    /// Whether `season` can bring it.
    func falls(in season: Season) -> Bool {
        switch self {
        case .snow: season == .winter
        case .rain, .coastFog: season == .spring || season == .autumn
        }
    }
}

/// One spell of weather. It is looks only: nothing in the simulation reads it.
public struct WeatherSpell: Hashable, Sendable {
    public let kind: WeatherKind
    /// The first tick it may start on.
    public let startTick: UInt64
    /// How long it lasts in real seconds, from the light changing to the light returning.
    public let seconds: Double

    public init(kind: WeatherKind, startTick: UInt64, seconds: Double) {
        self.kind = kind
        self.startTick = startTick
        self.seconds = seconds
    }
}

/// Which season has weather, decided from the seed and the season alone, so no save holds it and
/// the world's own generator is never consumed. Spec: `weather`.
public enum WeatherSchedule {
    static let secondsRange = 25 ... 40
    /// Ticks into a season in which a spell may begin, early enough to be seen at 3×.
    static let startOffsets: ClosedRange<UInt64> = 50 ... 300
    static let chancePercent: UInt64 = 50
    static let fogPercent: UInt64 = 35
    /// The part of the day in which fog may rise.
    static let morning = 0.2 ..< 0.4

    /// The spell of the season `index` seasons after tick 0, if that season has one.
    public static func spell(seed: UInt64, season index: UInt64) -> WeatherSpell? {
        var rng = DeterministicRNG(seed: seed ^ 0x57EA_7E12 &+ index &* 0x9E37_79B9_7F4A_7C15)
        let season = Season(rawValue: Int(index % 4)) ?? .spring
        guard season != .summer, rng.next() % 100 < chancePercent else { return nil }
        let first = index * CalendarState.ticksPerSeason
        let offset = startOffsets.lowerBound + rng.next() % UInt64(startOffsets.count)
        let seconds = Double(secondsRange.lowerBound) + Double(rng.next() % UInt64(secondsRange.count))
        if season == .winter {
            return WeatherSpell(kind: .snow, startTick: first + offset, seconds: seconds)
        }
        if rng.next() % 100 < fogPercent, let tick = morningTick(from: first) {
            return WeatherSpell(kind: .coastFog, startTick: tick, seconds: seconds)
        }
        return WeatherSpell(kind: .rain, startTick: first + offset, seconds: seconds)
    }

    /// The season's first tick that falls in a morning. A season is shorter than a day, so some
    /// have none, and they get rain.
    private static func morningTick(from first: UInt64) -> UInt64? {
        (first + startOffsets.lowerBound ..< first + CalendarState.ticksPerSeason - WeatherDirector.startWindow)
            .first { morning.contains(TimeOfDay(tick: $0).fraction) }
    }
}
