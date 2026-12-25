import CoreGraphics
import Foundation
import ImageIO

/// What the renderer would otherwise read back from a texture, made ahead from the atlas sprites
/// (`make sprite-data`, and a test keeps the two equal). Reading a texture back off the main thread
/// while the scene draws crashes the renderer (#652).
enum SpriteData {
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
        guard let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "GroundTiles/\(scale)x"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
