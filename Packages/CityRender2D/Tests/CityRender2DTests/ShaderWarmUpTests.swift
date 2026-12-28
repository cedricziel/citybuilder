import CityCore
import Metal
import SpriteKit
import Testing
@testable import CityRender2D

// SpriteKit compiles a custom shader from source during the first frame that draws it, which
// held the picture on the player's first tap (#924).

@MainActor
private final class Source: IsoWorldDataSource {
    var snapshot: WorldSnapshot? = World.newGame(layout: .singleIsland, seed: 0).snapshot()

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }
}

@MainActor
@Test("the first frame of a map draws the area shader, unseen, and the next drops it")
func theFirstFrameWarmsTheAreaShader() throws {
    let source = Source()
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    scene.dataSource = source

    scene.update(1)
    let node = try #require(scene.childNode(withName: ShaderWarmUp.nodeName) as? SKSpriteNode)
    #expect(node.shader === IsoWorldScene.areaObjectShader)
    // SpriteKit compiles nothing for a node it skips.
    #expect(!node.isHidden && node.alpha == 1)
    let camera = try #require(source.snapshot).camera
    #expect(node.position == IsoMath.screenPoint(forTileFractionalX: camera.centerX, fractionalY: camera.centerY))

    scene.update(2)
    #expect(scene.childNode(withName: ShaderWarmUp.nodeName) == nil)
    scene.update(3)
    #expect(scene.childNode(withName: ShaderWarmUp.nodeName) == nil, "only the first frame warms")
}

@MainActor
@Test("a map that is only a picture, such as the title's, leaves the shader for the game's map")
func aPictureDoesNotWarm() {
    let source = Source()
    let scene = IsoWorldScene()
    scene.dataSource = source
    scene.reportsCamera = false

    scene.update(1)
    #expect(scene.childNode(withName: ShaderWarmUp.nodeName) == nil)
}

/// An offscreen SpriteKit frame, drawn and waited for.
@MainActor
private struct Stage {
    let scene = SKScene(size: CGSize(width: 64, height: 64))
    private let renderer: SKRenderer
    private let queue: any MTLCommandQueue
    private let target: any MTLTexture

    init() throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        queue = try #require(device.makeCommandQueue())
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 64, height: 64, mipmapped: false)
        descriptor.usage = .renderTarget
        target = try #require(device.makeTexture(descriptor: descriptor))
        renderer = SKRenderer(device: device)
        renderer.scene = scene
    }

    /// Seconds to draw one frame.
    func frame() throws -> Double {
        let start = ContinuousClock.now
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        let buffer = try #require(queue.makeCommandBuffer())
        renderer.update(atTime: 1)
        renderer.render(
            withViewport: CGRect(x: 0, y: 0, width: 64, height: 64), commandBuffer: buffer, renderPassDescriptor: pass
        )
        buffer.commit()
        buffer.waitUntilCompleted()
        let elapsed = ContinuousClock.now - start
        return Double(elapsed.components.attoseconds) / 1e18 + Double(elapsed.components.seconds)
    }

    /// Seconds of the first frame that shows a tree-sized sprite with `shader`.
    func firstFrame(showing shader: SKShader) throws -> Double {
        let sprite = SKSpriteNode(color: .green, size: CGSize(width: 32, height: 32))
        sprite.position = CGPoint(x: 32, y: 32)
        sprite.shader = shader
        scene.addChild(sprite)
        defer { sprite.removeFromParent() }
        return try frame()
    }
}

/// The area shader's work under a source no compiler cache has seen.
private func unseenShader() -> SKShader {
    SKShader(source: """
    void main() {
        vec4 c = SKDefaultShading();
        gl_FragColor = vec4(min(c.rgb * 1.3 + c.a * vec3(\(Double.random(in: 0.1 ... 0.2)), 0.10, 0.02), vec3(c.a)), c.a);
    }
    """)
}

@MainActor
@Test("a warmed shader costs the frame that first shows it nothing like a cold one")
func aWarmedShaderIsCompiled() throws {
    let stage = try Stage()
    // The first compile of a process also starts the compiler.
    _ = try stage.firstFrame(showing: unseenShader())
    let cold = try stage.firstFrame(showing: unseenShader())

    let shader = unseenShader()
    let node = ShaderWarmUp.node(for: shader)
    node.position = CGPoint(x: 32, y: 32)
    stage.scene.addChild(node)
    let warmUp = try stage.frame()
    node.removeFromParent()
    let warmed = try stage.firstFrame(showing: shader)

    print("shader compile: cold first frame \(cold) s, warm-up frame \(warmUp) s, first frame after it \(warmed) s")
    // A second cold compile costs about what the first did; a compiled shader a hundredth.
    #expect(warmed * 4 < cold)
}
