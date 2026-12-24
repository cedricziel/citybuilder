import Foundation
import Testing
@testable import CityCore

/// Pins every world that is not an island game to what the build before
/// island games created (`add-reason-to-sail` task 1.1). A changed digest
/// means classic games changed: fix the code, not the pin.
private enum ClassicWorld: String, CaseIterable {
    case archipelago0, archipelago1, archipelago2, archipelago3, archipelago4
    case archipelago5, archipelago6, archipelago7, archipelago8, archipelago9
    case singleIsland, islandRivalry, chapter

    /// Kept out of `arguments:`, where a closure crashes the Swift 6.0 compiler.
    static let archipelagos = allCases.filter { $0.rawValue.hasPrefix("archipelago") }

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
        default:
            World.newGame(layout: .archipelago, seed: UInt64(rawValue.dropFirst("archipelago".count))!)
        }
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
    .chapter: 15_551_925_525_439_005_950
]

@Test("scenario: the classic archipelago is unchanged", arguments: ClassicWorld.archipelagos)
private func scenarioTheClassicArchipelagoIsUnchanged(_ classic: ClassicWorld) {
    #expect(digest(classic.make()) == pins[classic], "\(classic): \(digest(classic.make()))")
}

@Test("other classic worlds are unchanged", arguments: [ClassicWorld.singleIsland, .islandRivalry, .chapter])
private func otherClassicWorldsAreUnchanged(_ classic: ClassicWorld) {
    #expect(digest(classic.make()) == pins[classic], "\(classic): \(digest(classic.make()))")
}
