import Testing
@testable import CityCore

/// Spec: `weather`.
struct WeatherTests {
    static let seed: UInt64 = 7
    static let spells: [(season: Season, spell: WeatherSpell)] = (0 ..< 2000 as Range<UInt64>).compactMap { index in
        WeatherSchedule.spell(seed: seed, season: index).map { (Season(rawValue: Int(index % 4)) ?? .spring, $0) }
    }

    /// The first season of `kind` at or after `from`.
    static func spell(_ kind: WeatherKind, from: UInt64 = 0) throws -> WeatherSpell {
        try #require((from ..< from + 400).lazy
            .compactMap { WeatherSchedule.spell(seed: seed, season: $0) }
            .first { $0.kind == kind })
    }

    struct Started {
        var director: WeatherDirector
        var tick: UInt64
        let spell: WeatherSpell
    }

    /// A director that has just started the season's spell of `kind`.
    static func started(_ kind: WeatherKind) throws -> Started {
        let spell = try spell(kind)
        var director = WeatherDirector()
        director.advance(tick: spell.startTick, seed: seed, hazard: false, elapsed: 0, running: true)
        try #require(director.spell == spell)
        return Started(director: director, tick: spell.startTick, spell: spell)
    }

    /// Runs `seconds` of real time, the tick moving at `speed` times ten a second.
    static func run(
        _ director: inout WeatherDirector, seconds: Double, tick: inout UInt64,
        speed: Int = 1, hazard: Bool = false, running: Bool = true
    ) {
        let start = tick
        for frame in 1 ... Int((seconds * 20).rounded()) {
            if running { tick = start + UInt64(frame * speed / 2) }
            director.advance(tick: tick, seed: seed, hazard: hazard, elapsed: 0.05, running: running)
        }
    }

    @Test("scenario: snow falls only in winter")
    func snowInWinter() {
        #expect(Self.spells.filter { $0.season == .winter }.allSatisfy { $0.spell.kind == .snow })
        #expect(Self.spells.filter { $0.spell.kind == .snow }.allSatisfy { $0.season == .winter })
    }

    @Test("scenario: spring and autumn bring rain or coast fog")
    func rainAndFog() {
        for season in [Season.spring, .autumn] {
            let kinds = Set(Self.spells.filter { $0.season == season }.map(\.spell.kind))
            #expect(kinds == [.rain, .coastFog])
        }
    }

    @Test("scenario: summer has no weather")
    func summer() {
        #expect(!Self.spells.contains { $0.season == .summer })
    }

    @Test("scenario: about every second season that can has a spell")
    func frequency() {
        // 1500 of the 2000 seasons are not summer.
        #expect((675 ... 825).contains(Self.spells.count))
    }

    @Test("scenario: a spell lasts 25 to 40 seconds")
    func length() {
        #expect(Self.spells.allSatisfy { (25 ... 40).contains($0.spell.seconds) })
    }

    @Test("scenario: the same seed and date give the same weather")
    func deterministic() {
        let again = (0 ..< 2000 as Range<UInt64>).compactMap { WeatherSchedule.spell(seed: Self.seed, season: $0) }
        #expect(again == Self.spells.map(\.spell))
        let other = (0 ..< 2000 as Range<UInt64>).compactMap { WeatherSchedule.spell(seed: 8, season: $0) }
        #expect(other != again)
    }

    @Test("scenario: coast fog rises in the morning")
    func morningFog() {
        let fogs = Self.spells.filter { $0.spell.kind == .coastFog }
        #expect(fogs.allSatisfy { $0.spell.startTick % CalendarState.ticksPerSeason >= 50 })
        #expect(fogs.allSatisfy { (0.2 ..< 0.4).contains(TimeOfDay(tick: $0.spell.startTick).fraction) })
    }

    @Test("scenario: a season has at most one spell")
    func oncePerSeason() throws {
        var now = try Self.started(.snow)
        Self.run(&now.director, seconds: now.spell.seconds + 1, tick: &now.tick, speed: 0)
        #expect(now.director.spell == nil)
        now.director.advance(tick: now.spell.startTick + 1, seed: Self.seed, hazard: false, elapsed: 0.05, running: true)
        #expect(now.director.spell == nil)
    }

    @Test("scenario: no spell starts during a fire, blight or fever")
    func hazardBlocks() throws {
        let spell = try Self.spell(.rain)
        var director = WeatherDirector()
        director.advance(tick: spell.startTick, seed: Self.seed, hazard: true, elapsed: 0.05, running: true)
        #expect(director.spell == nil)
    }

    @Test("scenario: a hazard clears the weather within 2 seconds")
    func hazardClears() throws {
        var now = try Self.started(.rain)
        Self.run(&now.director, seconds: 10, tick: &now.tick)
        #expect(now.director.levels.fall == 1)
        Self.run(&now.director, seconds: 1, tick: &now.tick, hazard: true)
        #expect(now.director.levels.fall > 0.4 && now.director.levels.fall < 0.6)
        Self.run(&now.director, seconds: 1.1, tick: &now.tick, hazard: true)
        #expect(now.director.spell == nil)
        #expect(now.director.levels == .clear)
    }

    @Test("scenario: a hazard's ending runs to its end")
    func hazardLatches() throws {
        var now = try Self.started(.rain)
        Self.run(&now.director, seconds: 10, tick: &now.tick)
        Self.run(&now.director, seconds: 1, tick: &now.tick, hazard: true)
        Self.run(&now.director, seconds: 1.1, tick: &now.tick)
        #expect(now.director.spell == nil)
    }

    @Test("scenario: a season that cannot bring it ends the spell", arguments: WeatherKind.allCases)
    func seasonEnds(kind: WeatherKind) throws {
        var now = try Self.started(kind)
        Self.run(&now.director, seconds: 10, tick: &now.tick, speed: 0)
        let next = (now.spell.startTick / CalendarState.ticksPerSeason + 1) * CalendarState.ticksPerSeason
        // Steps too small to be a jump, taking no time, so the spell is mid-way when the season turns.
        while now.tick < next {
            now.tick = min(now.tick + 50, next)
            now.director.advance(tick: now.tick, seed: Self.seed, hazard: false, elapsed: 0, running: true)
        }
        let before = now.director.levels.light
        #expect(before == 1)
        Self.run(&now.director, seconds: 2, tick: &now.tick)
        #expect(now.director.levels.light > before * 0.4 && now.director.levels.light < before * 0.6)
        Self.run(&now.director, seconds: 2.1, tick: &now.tick)
        #expect(now.director.spell == nil)
    }

    @Test("scenario: a forced spell outlasts its season")
    func forcedSeason() {
        var director = WeatherDirector()
        director.forced = .snow
        var tick: UInt64 = 550
        director.advance(tick: tick, seed: Self.seed, hazard: false, elapsed: 0, running: true)
        Self.run(&director, seconds: 12, tick: &tick, speed: 2)
        #expect(director.levels.fall == 1)
    }

    @Test("scenario: the light changes before anything falls, and returns after")
    func lightLeads() throws {
        var now = try Self.started(.rain)
        Self.run(&now.director, seconds: 3, tick: &now.tick)
        #expect(now.director.levels.light > 0.7 && now.director.levels.fall == 0)
        Self.run(&now.director, seconds: now.spell.seconds - 6, tick: &now.tick)
        #expect(now.director.levels.fall == 0 && now.director.levels.light > 0.5)
        Self.run(&now.director, seconds: 4, tick: &now.tick)
        #expect(now.director.levels.light == 0)
    }

    @Test("scenario: wet roads dry after the rain")
    func drying() throws {
        var now = try Self.started(.rain)
        Self.run(&now.director, seconds: now.spell.seconds, tick: &now.tick)
        #expect(now.director.levels.wet > 0.5 && now.director.levels.wet < 1)
        Self.run(&now.director, seconds: 12, tick: &now.tick)
        #expect(now.director.spell == nil)
    }

    @Test("scenario: a paused game holds the weather")
    func pause() throws {
        var now = try Self.started(.snow)
        Self.run(&now.director, seconds: 6, tick: &now.tick)
        let held = now.director.levels
        Self.run(&now.director, seconds: 60, tick: &now.tick, running: false)
        #expect(now.director.levels == held)
    }

    @Test("scenario: game speed does not hasten a spell", arguments: [2, 3])
    func speed(speed: Int) throws {
        var slow = try Self.started(.snow)
        var fast = try Self.started(.snow)
        Self.run(&slow.director, seconds: 6, tick: &slow.tick)
        Self.run(&fast.director, seconds: 6, tick: &fast.tick, speed: speed)
        #expect(fast.director.levels == slow.director.levels)
    }

    @Test("scenario: a return from the background does not jump")
    func longFrame() throws {
        var now = try Self.started(.snow)
        now.director.advance(tick: now.tick, seed: Self.seed, hazard: false, elapsed: 3600, running: true)
        #expect(now.director.spell != nil)
        #expect(now.director.levels.light < 0.05)
    }

    @Test("scenario: a jump of the clock clears the weather")
    func clockJump() throws {
        var now = try Self.started(.snow)
        Self.run(&now.director, seconds: 6, tick: &now.tick)
        now.director.advance(tick: now.tick + 5000, seed: Self.seed, hazard: false, elapsed: 0.05, running: true)
        #expect(now.director.levels == .clear)
    }

    @Test("scenario: a forced spell starts at once and repeats")
    func forced() {
        var director = WeatherDirector()
        director.forced = .rain
        var tick: UInt64 = 700 // summer
        director.advance(tick: tick, seed: Self.seed, hazard: false, elapsed: 0, running: true)
        #expect(director.spell?.kind == .rain)
        Self.run(&director, seconds: 60, tick: &tick, speed: 0)
        #expect(director.spell?.kind == .rain)
    }

    @Test("scenario: the snapshot carries the seed")
    func snapshotSeed() {
        #expect(World(seed: 42).snapshot().seed == 42)
    }
}
