import SpriteKit
import Testing
@testable import CityRender2D

// A plain name makes SpriteKit walk the whole atlas; an entry's own name does not.

private enum Pick: String {
    case oneX = ".png", twoX = "@2x.png", neither = ""
}

/// Two sprites packed at both scales, a plain name answering with the entry of `pick`.
private final class FakeAtlas: NamedTextures {
    nonisolated(unsafe) var asked: [String] = []
    let textureNames = ["building-a", "building-b"].flatMap { [$0 + ".png", $0 + "@2x.png"] }
    private let pick: Pick
    private let page = SKTexture(data: Data(count: 4 * 16 * 16), size: CGSize(width: 16, height: 16))

    init(pick: Pick) {
        self.pick = pick
    }

    func textureNamed(_ name: String) -> SKTexture {
        asked.append(name)
        let entry = name.hasSuffix(".png") ? name : name + pick.rawValue
        let left: CGFloat = entry.hasSuffix("@2x.png") ? 0 : entry.hasSuffix(".png") ? 0.5 : 0.25
        return SKTexture(rect: CGRect(x: left, y: 0, width: 0.25, height: 0.25), in: page)
    }
}

private func cache(_ atlas: FakeAtlas) -> SpriteAtlasCache {
    SpriteAtlasCache { _ in atlas }
}

@Test("after the first sprite, a sprite is asked for by the entry SpriteKit picks", arguments: ["@2x.png", ".png"])
func laterSpritesAreAskedByEntry(suffix: String) throws {
    let atlas = try FakeAtlas(pick: #require(Pick(rawValue: suffix)))
    let lookup = cache(atlas)
    #expect(lookup.texture(named: "building-a") != nil)
    #expect(atlas.asked.first == "building-a")
    atlas.asked = []
    #expect(lookup.texture(named: "building-b") != nil)
    #expect(atlas.asked == ["building-b" + suffix])
}

@Test("while SpriteKit's pick matches no entry, sprites are asked for by name")
func unknownPickKeepsPlainNames() {
    let atlas = FakeAtlas(pick: .neither)
    let lookup = cache(atlas)
    _ = lookup.texture(named: "building-a")
    atlas.asked = []
    _ = lookup.texture(named: "building-b")
    #expect(atlas.asked.first == "building-b")
}

@Test("a missing sprite is nil and the atlas is never asked for it")
func missingSpriteIsNotAsked() {
    let atlas = FakeAtlas(pick: .twoX)
    #expect(cache(atlas).texture(named: "building-missing") == nil)
    #expect(atlas.asked == [])
}

@MainActor
@Test("a sprite prepared ahead is asked for by its entry too")
func preparingAsksByEntry() {
    let atlas = FakeAtlas(pick: .twoX)
    let lookup = cache(atlas)
    _ = lookup.texture(named: "building-a")
    atlas.asked = []
    #expect(lookup.startLoading("building-b") {} != nil)
    #expect(atlas.asked == ["building-b@2x.png"])
}
