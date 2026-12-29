import Foundation
import Testing
@testable import CityCore

/// Pins every world that is not an island game to what the build before
/// island games created (`add-reason-to-sail` task 1.1), and every island
/// game without islands to settle to what the build before those created
/// (`settle-a-new-island` task 1.2). A changed digest means such games
/// changed: fix the code, not the pin.
private enum ClassicWorld: String, CaseIterable {
    case archipelago0, archipelago1, archipelago2, archipelago3, archipelago4
    case archipelago5, archipelago6, archipelago7, archipelago8, archipelago9
    case singleIsland, islandRivalry, chapter
    case islandGame0, islandGame1, islandGame2, islandGame3, islandGame4
    case islandGame5, islandGame6, islandGame7, islandGame8, islandGame9
    case easyIslandGame, hardIslandGame, playedIslandGame
    case playedArchipelago, playedRivals, playedChain, playedHaul, playedHomeRoute

    static let longGames: [ClassicWorld] = [.playedArchipelago, .playedRivals, .playedChain, .playedHaul, .playedHomeRoute]

    /// Kept out of `arguments:`, where a closure crashes the Swift 6.0 compiler.
    static let archipelagos = allCases.filter { $0.rawValue.hasPrefix("archipelago") }

    static let islandGames = allCases.filter { $0.rawValue.hasSuffix("IslandGame") || $0.rawValue.hasPrefix("islandGame") }

    func make() -> World {
        switch self {
        case .singleIsland:
            World.newGame()
        case .islandRivalry:
            World.newGame(layout: .singleIsland, seed: 7, culture: .northernEuropean, scenario: .islandRivalry)
        case .chapter:
            World.newGame(
                chapter: Chapter.testChapter(
                    layout: .archipelago, seed: 0xC17C, rivals: 1,
                    directives: [.thinForest(.home, keepPercent: 20), .raiseMineSite(.other(rank: 1))]
                ),
                difficulty: .hard,
                culture: .mediterranean
            )
        case .easyIslandGame:
            islandGame(difficulty: .easy)
        case .hardIslandGame:
            islandGame(difficulty: .hard)
        case .playedIslandGame:
            Self.played(islandGame())
        case .playedArchipelago, .playedRivals, .playedChain, .playedHaul, .playedHomeRoute:
            playedForward()
        case _ where rawValue.hasPrefix("islandGame"):
            islandGame(seed: UInt64(rawValue.dropFirst("islandGame".count))!)
        default:
            World.newGame(layout: .archipelago, seed: UInt64(rawValue.dropFirst("archipelago".count))!)
        }
    }

    private static func run(_ start: World, ticks: Int) -> World {
        var world = start
        for _ in 0 ..< ticks {
            _ = world.tick()
        }
        return world
    }

    /// The long games: run for some thousand ticks from their start.
    private func playedForward() -> World {
        switch self {
        case .playedArchipelago:
            Self.run(World.newGame(layout: .archipelago, seed: 0xC17B), ticks: 3000)
        case .playedRivals:
            Self.run(World.newGame(layout: .archipelago, seed: 42, difficulty: .hard), ticks: 3000)
        case .playedChain:
            Self.run(World.chainFixture(), ticks: 1200)
        case .playedHaul:
            Self.run(World.haulFixture(), ticks: 1200)
        default:
            Self.run(World.homeRouteFixture(), ticks: 1200)
        }
    }

    /// Two minutes with a lumberjack hut at home, so that trees are felled.
    private static func played(_ start: World) -> World {
        var world = start
        let anchors = (0 ..< world.mapHeight).lazy.flatMap { y in (0 ..< start.mapWidth).map { TileCoordinate(x: $0, y: y) } }
        let hut = anchors.first {
            start.canPlace(.lumberjackHut, at: $0) == .allowed
                && start.catchmentCount(kind: .lumberjackHut, anchor: $0, owner: .player) >= 6
        }
        world.enqueue(.place(.lumberjackHut, at: hut!))
        return run(world, ticks: 1200)
    }
}

/// FNV-1a over the world's stored state. Dictionaries and sets are taken in
/// sorted order, because their own order changes from run to run, which
/// rules out hashing the encoded bytes. Absent optionals are skipped, so a
/// new optional property leaves the digest of a world without it alone. The
/// undo journal and the kept road searches are skipped too: saves leave
/// them out.
private func digest(_ value: Any) -> UInt64 {
    var hash: UInt64 = 0xCBF2_9CE4_8422_2325
    for byte in canonical(value).utf8 {
        hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
    }
    return hash
}

private func canonical(_ value: Any) -> String {
    if let terrain = value as? [TerrainType] {
        return terrain.map(\.rawValue).map { "\($0)" }.joined(separator: ",")
    }
    let mirror = Mirror(reflecting: value)
    switch mirror.displayStyle {
    case .optional:
        return mirror.children.first.map { canonical($0.value) } ?? "nil"
    case .dictionary, .set:
        return "{" + mirror.children.map { canonical($0.value) }.sorted().joined(separator: ",") + "}"
    case .collection:
        return "[" + mirror.children.map { canonical($0.value) }.joined(separator: ",") + "]"
    default:
        if mirror.children.isEmpty { return String(describing: value) }
        let fields = mirror.children.compactMap { child -> String? in
            if child.value is UndoJournal || child.value is RoadSearches { return nil }
            let field = Mirror(reflecting: child.value)
            if field.displayStyle == .optional, field.children.isEmpty { return nil }
            return "\(child.label ?? ""):\(canonical(child.value))"
        }
        return "(" + fields.joined(separator: ",") + ")"
    }
}

private let pins: [ClassicWorld: UInt64] = [
    .archipelago0: 13_320_418_779_190_354_534,
    .archipelago1: 17_805_242_441_562_023_007,
    .archipelago2: 11_979_562_699_893_752_333,
    .archipelago3: 12_270_993_283_259_800_418,
    .archipelago4: 15_567_884_734_956_972_689,
    .archipelago5: 9_100_086_287_899_315_430,
    .archipelago6: 2_921_703_839_300_089_974,
    .archipelago7: 13_182_946_069_223_951_856,
    .archipelago8: 1_538_169_851_367_877_959,
    .archipelago9: 6_878_513_442_148_929_153,
    .singleIsland: 14_391_459_522_633_277_923,
    .islandRivalry: 12_835_796_533_837_826_116,
    .chapter: 15_551_925_525_439_005_950,
    .islandGame0: 13_041_883_638_683_578_771,
    .islandGame1: 16_932_035_607_924_097_617,
    .islandGame2: 1_939_439_893_224_777_694,
    .islandGame3: 1_037_255_968_281_629_322,
    .islandGame4: 192_870_132_264_610_709,
    .islandGame5: 16_005_680_287_319_196_386,
    .islandGame6: 8_104_459_920_752_624_256,
    .islandGame7: 6_950_696_721_229_118_701,
    .islandGame8: 6_183_883_332_336_961_782,
    .islandGame9: 1_540_344_850_950_726_522,
    .easyIslandGame: 16_513_765_856_065_407_529,
    .hardIslandGame: 8_727_392_550_033_571_970,
    .playedIslandGame: 12_810_151_775_168_347_106,
    .playedArchipelago: 17_938_671_598_840_059_346,
    .playedRivals: 12_440_328_364_455_468_951,
    .playedChain: 5_859_934_729_271_539_048,
    .playedHaul: 5_955_921_936_794_179_282,
    .playedHomeRoute: 16_215_963_095_168_995_515
]

@Test("scenario: the classic archipelago is unchanged", arguments: ClassicWorld.archipelagos)
private func scenarioTheClassicArchipelagoIsUnchanged(_ classic: ClassicWorld) {
    #expect(digest(classic.make()) == pins[classic], "\(classic): \(digest(classic.make()))")
}

@Test("other classic worlds are unchanged", arguments: [ClassicWorld.singleIsland, .islandRivalry, .chapter])
private func otherClassicWorldsAreUnchanged(_ classic: ClassicWorld) {
    #expect(digest(classic.make()) == pins[classic], "\(classic): \(digest(classic.make()))")
}

@Test("scenario: an island game without islands to settle is unchanged", arguments: ClassicWorld.islandGames)
private func scenarioAnIslandGameWithoutIslandsToSettleIsUnchanged(_ classic: ClassicWorld) {
    #expect(digest(classic.make()) == pins[classic], "\(classic): \(digest(classic.make()))")
}

@Test("games played forward are unchanged", arguments: ClassicWorld.longGames)
private func gamesPlayedForwardAreUnchanged(_ classic: ClassicWorld) {
    #expect(digest(classic.make()) == pins[classic], "\(classic): \(digest(classic.make()))")
}
