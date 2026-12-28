import CityCore
import SpriteKit

/// The snow overlays that lie on buildings in winter: what they are called and where they are packed.
/// Spec: `rendering-2_5d` / Buildings carry snow in winter.
enum SnowArt {
    private static let suffix = "-snow"
    private static let patchSuffix = "-patch"

    /// The overlay for a building drawn with `picture`. A working building's frames share one; a
    /// construction stage, a road and a ruin have none.
    static func name(for picture: String) -> String? {
        guard picture.hasPrefix("building-"), !picture.hasPrefix("building-road"), !picture.hasPrefix("building-ruins"),
              !picture.contains("-constructing-")
        else { return nil }
        let still = picture.range(of: "-operational-").map { String(picture[..<$0.lowerBound]) } ?? picture
        return still + suffix
    }

    /// The patch of `picture`, for a building whose overlay is not enough (`SnowPatchNode`).
    static func patchName(for picture: String) -> String {
        picture + patchSuffix + suffix
    }

    static func isOverlay(_ name: String) -> Bool {
        name.hasPrefix("building-") && name.hasSuffix(suffix)
    }

    /// The sprite an overlay or a patch lies on.
    static func base(of name: String) -> String {
        let still = String(name.dropLast(isOverlay(name) ? suffix.count : 0))
        return still.hasSuffix(patchSuffix) ? String(still.dropLast(patchSuffix.count)) : still
    }

    /// One atlas per age, so a town holds only the snow of the looks it shows.
    static func atlasName(for name: String) -> String {
        let parts = Set(name.split(separator: "-").map(String.init))
        let age = Age.allCases.first { parts.contains($0.rawValue) }
        return "Snow" + (age.map(\.rawValue.capitalized) ?? "")
    }
}

extension IsoWorldScene {
    static let snowNodeName = "snow"
    /// Just over its building, and under the figures that stand at the same depth.
    static let snowLift: CGFloat = 0.00002

    /// Lays snow on every building on screen, or takes it off, as the season says.
    func refreshSnow() {
        for spec in buildingSpecs {
            guard let node = presentSprites[spec] as? SKSpriteNode else { continue }
            dressSnow(node, for: spec)
        }
    }

    /// Gives a finished building its overlay in winter. Without the art there is no overlay.
    func dressSnow(_ node: SKSpriteNode, for spec: SpriteSpec) {
        node.childNode(withName: Self.snowNodeName)?.removeFromParent()
        node.childNode(withName: Self.snowPatchNodeName)?.removeFromParent()
        guard appliedSeason == .winter, !snowKeeper.isDropped,
              case let .building(_, state, _, _, _, _, _, _, _) = spec.kind, state == .operational,
              case let names = spriteNames(for: spec), let name = SnowArt.name(for: names.picture), hasSprite(name)
        else { return }
        let snow = SKSpriteNode(texture: textureOrPlaceholder(named: name))
        snow.name = Self.snowNodeName
        snow.anchorPoint = node.anchorPoint
        snow.zPosition = Self.snowLift
        snow.color = node.color
        snow.colorBlendFactor = node.colorBlendFactor
        node.addChild(snow)
        addSnowPatch(to: node, for: names)
    }
}
