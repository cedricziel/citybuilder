import CityCore

/// The atlas sprites a building is drawn with, by name. The node factory draws from these and the
/// town's art is prepared from them, so the two cannot name different sprites.
struct BuildingSpriteNames {
    /// The picture the node is made with.
    var picture: String
    /// Whether the node keeps the picture's name for later lookups, its window lights among them.
    var keepsName = true
    /// Frames loaded with the picture, so a site's next stage is there.
    var family: [String] = []
    /// The loop the building runs while it works.
    var loop: SpriteAnimation.AnimationKey?
    var showsFlames = false
    var showsWaitingBadge = false

    var kept: String? {
        keepsName ? picture : nil
    }

    /// The sprite it stands as: a working building rests on its first frame.
    var resting: String {
        loop.map { SpriteAnimation.assetName(for: $0, frame: 0) } ?? picture
    }

    var all: [String] {
        [picture] + family + (loop.map(SpriteAnimation.assetNames(for:)) ?? [])
            + (showsFlames ? SpriteAnimation.assetNames(for: .fire) : [])
            + (showsWaitingBadge ? [IsoWorldScene.waitingBadgeSprite] : [])
    }
}

extension IsoWorldScene {
    static let waitingBadgeSprite = "overlay-waiting-materials"

    func spriteNames(for spec: SpriteSpec) -> BuildingSpriteNames {
        guard case let .building(kind, state, footprint, frameIndex, orientation, waiting, houseTier, look, roadLink) = spec.kind else {
            preconditionFailure("spriteNames called with non-building spec kind")
        }
        var names: BuildingSpriteNames
        // The stem of a look with its own operational frames: a culture variant or a shore facing.
        var animationBase: String?
        let signature = signatureName(kind: kind, look: look, orientation: orientation)
        if let name = signature {
            names = BuildingSpriteNames(picture: name)
        } else if let name = cultureName(kind: kind, state: state, houseTier: houseTier, rival: look.rival) {
            names = BuildingSpriteNames(picture: name)
            animationBase = name
        } else if kind == .house, houseTier != .peasants, state != .constructing {
            // Spec: `rendering-2_5d` / Houses render their tier.
            let name = "building-house-tier\(houseTier.rawValue)"
            names = BuildingSpriteNames(picture: name)
        } else if kind == .ruins {
            // A ruin keeps the burnt building's footprint, and its sprite fits it.
            let name = SpriteAtlas.ruinsName(footprint: footprint)
            names = BuildingSpriteNames(picture: name)
        } else if let roadLink, hasSprite(roadLink.assetName) {
            // Spec: `rendering-2_5d` / Roads join their neighbours.
            names = BuildingSpriteNames(picture: roadLink.assetName)
        } else if let orientation {
            names = BuildingSpriteNames(
                picture: shorePicture(kind: kind, orientation: orientation, state: state, frame: frameIndex), keepsName: false
            )
            animationBase = ShoreOrientationMath.textureName(kind: kind, orientation: orientation, state: nil, frame: nil)
        } else {
            names = plainNames(kind: kind, state: state, frame: frameIndex, coord: spec.coord)
        }
        if let name = houseVariantName(kind: kind, state: state, look: names.kept, at: spec.coord) {
            names.picture = name
            names.keepsName = true
        }
        if signature == nil, state == .operational {
            let key = SpriteAnimation.AnimationKey.buildingOperational(kind, stem: animationBase)
            if SpriteAnimation.entry(for: key)?.loop == .forever { names.loop = key }
        }
        names.showsFlames = state == .burning
        names.showsWaitingBadge = waiting && state == .constructing
        return names
    }

    /// The picture of a building that stands still: a signature building
    /// that is off, an unfinished monument's construction frame or the empty
    /// slipway of a shipyard without an order. Nil otherwise.
    private func signatureName(kind: BuildingKind, look: BuildingLook, orientation: ShoreOrientation?) -> String? {
        if look.atRest, let orientation {
            // Spec: `rendering-2_5d` / Port and shipyard animate while operational.
            return ShoreOrientationMath.textureName(kind: kind, orientation: orientation, state: .operational, frame: 4)
        }
        if let frame = look.projectFrame {
            return SpriteAnimation.assetName(for: .buildingConstructing(kind), frame: frame)
        }
        return look.idle ? "building-\(kind.rawValue)" : nil
    }

    /// Shore buildings live under the `building-<kind>-<orientation>-*` grammar; resolve the right
    /// state-keyed name and skip the non-orientation fallback (which would magenta out).
    private func shorePicture(kind: BuildingKind, orientation: ShoreOrientation, state: BuildingState, frame: Int?) -> String {
        ShoreOrientationMath.textureName(
            kind: kind,
            orientation: orientation,
            state: state,
            frame: state == .constructing ? (frame ?? 0) : 0
        )
    }

    /// A stage of the kind's construction or its first operational frame, with the whole set as its
    /// family; the plain sprite when the set is incomplete.
    private func plainNames(kind: BuildingKind, state: BuildingState, frame: Int?, coord: TileCoordinate) -> BuildingSpriteNames {
        let frames: [String] = switch state {
        case .constructing: SpriteAnimation.assetNames(for: .buildingConstructing(kind))
        case .operational, .burning: SpriteAnimation.assetNames(for: .buildingOperational(kind))
        case .planned: []
        }
        guard !frames.isEmpty, frames.allSatisfy(SpriteAtlas.holds) else {
            return BuildingSpriteNames(picture: SpriteAtlas.buildingName(for: kind, coord: coord), keepsName: false, family: frames)
        }
        let index = state == .constructing ? max(0, min(frame ?? 0, frames.count - 1)) : 0
        return BuildingSpriteNames(picture: frames[index], keepsName: false, family: frames)
    }
}
