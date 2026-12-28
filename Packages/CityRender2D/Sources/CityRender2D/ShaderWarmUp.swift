import SpriteKit

/// SpriteKit compiles a custom shader from source inside the first frame that draws it: 200 ms
/// and more on the main thread, which fell on the player's first tap (#924). `SKShader` has no
/// call to prepare one, so the map's first frame, under the loading title, draws it unseen. The
/// compiled shader then serves every node and scene of the process.
@MainActor
enum ShaderWarmUp {
    static let nodeName = "shader-warm-up"

    private static let clearTexel = SKTexture(data: Data(count: 4), size: CGSize(width: 1, height: 1))

    /// A clear point that draws nothing. It must not be hidden, at alpha 0 or out of the camera's
    /// view: SpriteKit skips those, and compiles nothing.
    static func node(for shader: SKShader) -> SKSpriteNode {
        let node = SKSpriteNode(texture: clearTexel, size: CGSize(width: 1, height: 1))
        node.name = nodeName
        node.shader = shader
        return node
    }
}
