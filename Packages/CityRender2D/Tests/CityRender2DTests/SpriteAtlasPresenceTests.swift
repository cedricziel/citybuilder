import CityCore
import Foundation
import SpriteKit
import Testing
@testable import CityRender2D

// Tests for `SpriteAtlas.missingSprites(in:)`, which returns the names
// in its input list that do NOT resolve to a packed atlas texture, and
// for the catalog's enumeration. Whether the art exists is checked by
// `SpriteCatalogArtTests`.

@Test("a name no atlas holds is reported missing")
func nameNoAtlasHoldsIsReportedMissing() {
    // A name that's prefix-routed to Buildings but never declared in
    // the catalog (no `building-not-real.png` exists). The presence
    // check returns the name in its missing-list.
    SpriteAtlas.resetForTesting()
    let missing = SpriteAtlas.missingSprites(in: ["building-not-real"])
    #expect(missing.contains("building-not-real"))
}

@Test("no names, none missing")
func noNamesNoneMissing() {
    // An empty input list always returns an empty missing list — the
    // trivial case. The non-trivial case (full catalog with bundled
    // resources) is `SpriteCatalogArtTests`, on the committed PNGs,
    // and verified via the visual-smoke check in M7.
    SpriteAtlas.resetForTesting()
    let missing = SpriteAtlas.missingSprites(in: [])
    #expect(missing.isEmpty)
}

@Test("scenario: catalog enumerates every declared sprite name")
func scenarioCatalogEnumeratesEveryDeclaredSpriteName() {
    // Cross-check the catalog enumerator covers each terrain kind, each
    // building kind, each walker facing — exactly the set the
    // sprite-asset-pipeline naming grammar describes.
    let names = SpriteAtlas.catalogSpriteNames
    for kind in TerrainType.allCases {
        // Forest and mountain draw grass ground under their objects, so they have no ground sprite.
        #expect(names.contains("terrain-\(kind.rawValue)") != TerrainObject.kinds.contains(kind))
    }
    for kind in BuildingKind.allCases {
        let isShore = SpriteName.shorePlacementKindRawValues.contains(kind.rawValue)
        if isShore {
            // Shore-placement kinds use the orientation grammar; the
            // bare `building-<kind>` form was retired in M7.5.
            for orientation in SpriteName.shoreOrientations {
                #expect(names.contains("building-\(kind.rawValue)-\(orientation)"))
            }
        } else {
            #expect(names.contains("building-\(kind.rawValue)"))
        }
    }
    for facing in SpriteAtlas.WalkerFacing.allCases {
        // Each walker has 2 frames in the catalog.
        #expect(names.contains("walker-\(facing.rawValue)-0"))
        #expect(names.contains("walker-\(facing.rawValue)-1"))
    }
}
