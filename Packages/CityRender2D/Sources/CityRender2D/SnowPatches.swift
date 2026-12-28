import CityCore
import SpriteKit

/// The snow an animated building's overlay lacks. A part that moves is somewhere else in each frame,
/// so the overlay leaves clear whatever any frame covers, and the patch of the frame on screen puts
/// back the snow that frame leaves free. `scripts/art/snow_overlay.py` cuts both.
/// Spec: `rendering-2_5d` / Buildings carry snow in winter.
final class SnowPatchNode: SKSpriteNode {
    /// By the building's texture, the patch that goes with it.
    private var patches: [ObjectIdentifier: SKTexture] = [:]
    /// Keeps the textures the patches are keyed by alive.
    private var pictures: [SKTexture] = []

    init(patches: [(picture: SKTexture, patch: SKTexture)], size: CGSize) {
        super.init(texture: nil, color: .white, size: size)
        for pair in patches {
            self.patches[ObjectIdentifier(pair.picture)] = pair.patch
            pictures.append(pair.picture)
        }
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Shows the patch of the picture the building shows now.
    func follow() {
        let patch = (parent as? SKSpriteNode)?.texture.flatMap { patches[ObjectIdentifier($0)] }
        isHidden = patch == nil
        if let patch, texture !== patch { texture = patch }
    }
}

extension IsoWorldScene {
    static let snowPatchNodeName = "snow-patch"

    /// The patch names of the pictures a building may show: the one it is made with and its loop's.
    func snowPatches(for names: BuildingSpriteNames) -> [(picture: String, patch: String)] {
        let pictures = Set([names.picture] + (names.loop.map(SpriteAnimation.assetNames(for:)) ?? []))
        return pictures.sorted().map { ($0, SnowArt.patchName(for: $0)) }.filter { hasSprite($0.patch) }
    }

    /// Gives a snowed building the patches its art has, if any.
    func addSnowPatch(to node: SKSpriteNode, for names: BuildingSpriteNames) {
        let textures = snowPatches(for: names).map {
            (picture: textureOrPlaceholder(named: $0.picture), patch: textureOrPlaceholder(named: $0.patch))
        }
        guard !textures.isEmpty else { return }
        let patch = SnowPatchNode(patches: textures, size: node.size)
        patch.name = Self.snowPatchNodeName
        patch.anchorPoint = node.anchorPoint
        patch.zPosition = Self.snowLift
        patch.color = node.color
        patch.colorBlendFactor = node.colorBlendFactor
        node.addChild(patch)
        patch.follow()
        shownSnowPatches.add(patch)
    }

    /// Keeps each patch in step with its building's animation.
    func followSnowPatches() {
        for patch in shownSnowPatches.allObjects {
            patch.follow()
        }
    }
}
