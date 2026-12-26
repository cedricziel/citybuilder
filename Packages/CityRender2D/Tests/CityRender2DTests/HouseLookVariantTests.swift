import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

/// Three looks per house, change `raise-building-detail` (design D7).
@MainActor
@Suite("House look variants")
struct HouseLookVariantTests {
    private func name(
        x: Int, y: Int = 0, looks: Int, tier: HouseTier = .peasants, culture: Culture = .northernEuropean, age: Age = .medieval,
        state: BuildingState = .operational, has: @escaping (String) -> Bool = { _ in true }
    ) -> String? {
        let scene = IsoWorldScene()
        scene.culture = culture
        scene.age = age
        scene.houseLooks = looks
        scene.hasSprite = has
        let spec = SpriteSpec(
            coord: TileCoordinate(x: x, y: y),
            kind: .building(
                kind: .house, state: state, footprint: Footprint(width: 2, height: 2),
                constructionFrameIndex: state == .constructing ? 0 : nil, orientation: nil,
                isWaitingForMaterials: false, houseTier: tier
            )
        )
        return scene.makeBuildingNode(for: spec).userData?[IsoWorldScene.textureNameKey] as? String
    }

    @Test("the classic set ships one look and no variant is asked for")
    func theClassicSetAsksForNoVariant() {
        #expect(IsoWorldScene.shippedHouseLooks == 1)
        var asked: [String] = []
        for x in 0 ..< 12 {
            for tier in [HouseTier.peasants, .citizens, .merchants] {
                _ = name(x: x, looks: IsoWorldScene.shippedHouseLooks, tier: tier, culture: .eastAsian) {
                    asked.append($0)
                    return true
                }
            }
        }
        #expect(!asked.contains { $0.contains("-v") }, "\(asked)")
    }

    @Test("scenario: Neighbouring houses differ")
    func neighbouringHousesDiffer() {
        let names = (0 ..< 12).map { name(x: $0 * 2, looks: 3) ?? "building-house" }
        #expect(Set(names) == ["building-house", "building-house-v1", "building-house-v2"])
    }

    @Test("a house keeps its look after loading and when its tier rises")
    func theLookFollowsTheAnchor() {
        for x in 0 ..< 12 {
            let peasants = name(x: x, y: 7, looks: 3) ?? "building-house"
            #expect(name(x: x, y: 7, looks: 3) ?? "building-house" == peasants)
            let citizens = name(x: x, y: 7, looks: 3, tier: .citizens) ?? ""
            #expect(citizens.hasSuffix("-v1") == peasants.hasSuffix("-v1"))
            #expect(citizens.hasSuffix("-v2") == peasants.hasSuffix("-v2"))
        }
    }

    @Test("a house without a variant sprite shows the first look")
    func aMissingVariantFallsBack() {
        for x in 0 ..< 12 {
            let shown = name(x: x, looks: 3, tier: .merchants, culture: .mediterranean, age: .industrial) { !$0.contains("-v") }
            #expect(shown == "building-house-tier3-industrial-mediterranean")
        }
    }

    @Test("a construction site has no look of its own")
    func constructionIsShared() {
        for x in 0 ..< 12 {
            #expect(name(x: x, looks: 3, state: .constructing) == nil)
        }
    }
}
