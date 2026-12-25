import CityCore
import CityRender2D
import SwiftUI

/// Loads the goods icons into SwiftUI `Image`s for the HUD stocks row.
/// Falls back to an SF Symbol when a good has no icon so the row never
/// goes blank.
///
/// The icons are the renderer's `good-*` sprites, shipped as images
/// (`SpriteData`): reading them back from the atlas texture can crash
/// (#652). They are anti-aliased SVG renders, so they scale smoothly, as
/// the SpriteKit scene filters them.
public enum GoodIconLoader {
    /// SF Symbol name used when a good's PNG can't be resolved.
    public static let fallbackSymbolName = "cube.fill"

    /// Interpolation for the goods icons: the HUD draws the 24-point
    /// icons at 16 points, and smooth scaling keeps the anti-aliased
    /// edges clean.
    public static let interpolation: Image.Interpolation = .high

    /// Interpolation for pixel art, such as a legacy building sprite:
    /// nearest-neighbor keeps the pixels crisp instead of blurring.
    public static let pixelArtInterpolation: Image.Interpolation = .none

    static func art(for good: Good) -> CGImage? {
        SpriteData.icon("good-\(good.rawValue)")
    }

    /// One image per good, built on first use: view bodies ask for these on
    /// every 10 Hz HUD refresh.
    @MainActor private static var cache: [Good: Image] = [:]

    @MainActor
    public static func image(for good: Good) -> Image {
        if let cached = cache[good] { return cached }
        let image = art(for: good).map { Image(decorative: $0, scale: 1).interpolation(interpolation) }
            ?? Image(systemName: fallbackSymbolName)
        cache[good] = image
        return image
    }
}
