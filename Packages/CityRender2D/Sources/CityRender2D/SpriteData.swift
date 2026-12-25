import CoreGraphics
import Foundation
import ImageIO

/// What the game would otherwise read back from a texture, made ahead from the atlas sprites
/// (`make sprite-data`, and a test keeps the two equal). Reading a texture back while the scene
/// draws can crash the renderer (#652).
public enum SpriteData {
    /// Per building sprite, the height of its topmost opaque row as a fraction of its height.
    static let roofLines: [String: Double] = {
        guard let url = Bundle.module.url(forResource: "RoofLines", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: Double].self, from: data)
        else { return [:] }
        return table
    }()

    /// A ground tile the look strips are drawn from, at `scale` pixels per point.
    static let groundTile: @Sendable (_ name: String, _ scale: Int) -> CGImage? = { name, scale in
        image(name, in: "GroundTiles/\(scale)x")
    }

    /// The @2x sprite the HUD shows as the icon of a building, a good or the ship.
    public static func icon(_ name: String) -> CGImage? {
        image(name, in: "IconArt")
    }

    private static func image(_ name: String, in folder: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: folder),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
