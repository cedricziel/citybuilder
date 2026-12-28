import CityCore

/// The load under way for the building the player has armed.
@MainActor
struct ArmedArt {
    var kind: BuildingKind?
    var preparation: SpritePreparation?
}

extension IsoWorldScene {
    /// Loads the art of the armed building off the main thread while the player still picks a site, so
    /// that neither the ghost nor the new building stops the picture to decode an atlas page (#890).
    /// A new town has roads and a town center, so most first placements bring in a page. The atlas
    /// keeps a page once it is loaded, which is why only the armed kind is loaded and not all of them.
    /// Spec: `rendering-2_5d` / The armed building's art is loaded ahead.
    func prepareArmedArt(with snapshot: WorldSnapshot) {
        guard shownTiles != nil else { return }
        let kind = armedKindProvider?()
        if kind != armedArt.kind {
            armedArt.preparation?.stop()
            armedArt.kind = kind
            armedArt.preparation = kind.map {
                SpritePreparation(names: armedSpriteNames(for: $0, in: snapshot), loader: spriteLoader)
            }
        }
        armedArt.preparation?.advance()
    }

    /// Every sprite a new building of `kind` is drawn with, the ghost's picture first. A look picked
    /// by the site, such as a house's, is the one of the tile in the middle of the view.
    func armedSpriteNames(for kind: BuildingKind, in snapshot: WorldSnapshot) -> [String] {
        let tile = TileCoordinate(x: Int(snapshot.camera.centerX), y: Int(snapshot.camera.centerY))
        let onShore = BuildingCatalog.spec(for: kind).shorePlacement != nil
        let orientations: [ShoreOrientation?] = onShore ? ShoreOrientation.allCases : [nil]
        var names = orientations.map { orientation in
            orientation.map { ShoreOrientationMath.textureName(kind: kind, orientation: $0, state: nil, frame: nil) }
                ?? roadPicture(SpriteAtlas.buildingName(for: kind, coord: tile))
        }
        let frames = SpriteAnimation.entry(for: .buildingConstructing(kind))?.frameCount
        let stages: [(BuildingState, Int?)] = (0 ..< (frames ?? 1)).map { stage in (.constructing, frames == nil ? nil : stage) }
            + [(.operational, nil)]
        for orientation in orientations {
            for (state, frame) in stages {
                let spec = SpriteSpec(coord: tile, kind: .building(
                    kind: kind, state: state, footprint: BuildingCatalog.spec(for: kind).footprint,
                    constructionFrameIndex: frame, orientation: orientation, isWaitingForMaterials: state == .constructing
                ))
                let building = spriteNames(for: spec)
                names += building.all
                if let lights = windowLightsName(of: spec, names: building, in: snapshot) {
                    names.append(lights)
                }
            }
        }
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }
}
