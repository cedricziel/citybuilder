import CoreGraphics
import SpriteKit

/// A texture's pixels, copied back from the renderer. Main actor only: SpriteKit draws there, and
/// reading a texture off it while a scene draws crashes (#652).
@MainActor
func readBack(_ texture: SKTexture) -> CGImage {
    texture.cgImage() // swiftlint:disable:this texture_readback
}
