import CityCore
import Testing
@testable import CityUI

// Tests for the SwiftUI good-icon bridge added by
// `add-island-hud-overlay` → M5. Scenarios from
// openspec/changes/add-island-hud-overlay/specs/rendering-2_5d/spec.md
// + design D6.

@Test("scenario: Goods icon scales smoothly")
func scenarioGoodsIconScalesSmoothly() {
    // The icons are anti-aliased SVG renders: the loader and the HUD's
    // good chips draw them with high-quality interpolation, not the
    // nearest-neighbor mode kept for pixel art.
    #expect(GoodIconLoader.interpolation == .high)
    #expect(GoodIconLoader.interpolation != GoodIconLoader.pixelArtInterpolation)
}
