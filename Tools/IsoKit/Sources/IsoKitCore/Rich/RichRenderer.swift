// The richer look's light: many directional passes, one shadowed light each, averaged on the GPU. That
// gives soft shadows and true sky occlusion without screen-space AO's run-to-run noise, and the
// jittered camera gives the anti-aliasing.
import AppKit
import SceneKit

public enum RichRenderer {
    private static let jitters = 16, sunsPerJitter = 3, skiesPerJitter = 7

    private static let kernel = """
    #include <metal_stdlib>
    using namespace metal;
    kernel void add(texture2d<float, access::read> from [[texture(0)]], texture2d<float, access::read_write> to [[texture(1)]],
                    uint2 at [[thread_position_in_grid]]) { to.write(to.read(at) + from.read(at), at); }
    """

    /// Low-discrepancy point `index` in the unit square.
    static func halton(_ index: Int) -> (Double, Double) {
        func radical(_ base: Int) -> Double {
            var (rest, fraction, result) = (index + 1, 1.0, 0.0)
            while rest > 0 {
                fraction /= Double(base)
                result += fraction * Double(rest % base)
                rest /= base
            }
            return result
        }
        return (radical(2), radical(3))
    }

    /// Renders `model` (no lights, no ground of its own) into its cell. With `ground`, the shadow it casts
    /// lands in the sprite's alpha; a moving-part overlay has none, or the shadow would be drawn twice.
    public static func image(_ model: SCNNode, cell: SpriteCell, scale: Int, ground: Bool = true) throws -> CGImage {
        // Each call makes its own renderer and textures; let them go before the next sprite.
        try autoreleasepool { try accumulate(model, cell: cell, scale: scale, ground: ground) }
    }

    private static func accumulate(_ model: SCNNode, cell: SpriteCell, scale: Int, ground: Bool) throws -> CGImage {
        let width = cell.widthPx * scale, height = cell.heightPx * scale
        let stage = try Stage(model, cell: cell, ground: ground)
        let sums = try Accumulator(device: stage.device, width: width, height: height)
        let sun = Rig.sunOffset.normalized
        for jitter in 0 ..< jitters {
            stage.nudge(halton(jitter), scale: scale)
            stage.floor?.isHidden = true
            stage.aim(sun, .white, 1000)
            try sums.add(stage.renderer, into: .cover, time: Double(jitter))
            stage.floor?.isHidden = false
            for index in 0 ..< sunsPerJitter {
                let (turn, reach) = halton(jitter * sunsPerJitter + index)
                let spread = 0.045 * reach.squareRoot(), angle = turn * 2 * .pi
                stage.aim(
                    sun + SCNVector3(cos(angle) * spread, 0, sin(angle) * spread),
                    NSColor(red: 1.0, green: 0.86, blue: 0.68, alpha: 1),
                    2450
                )
                try sums.add(stage.renderer, into: .sun, time: Double(jitter))
            }
            for index in 0 ..< skiesPerJitter {
                let (turn, reach) = halton(jitter * skiesPerJitter + index)
                let up = 0.08 + 0.92 * reach, angle = turn * 2 * .pi, flat = (1 - up * up).squareRoot()
                stage.aim(
                    SCNVector3(cos(angle) * flat, up, sin(angle) * flat),
                    NSColor(red: 0.88, green: 0.92, blue: 1.0, alpha: 1),
                    1600
                )
                try sums.add(stage.renderer, into: .sky, time: Double(jitter))
            }
        }
        return try develop(
            sun: sums.mean(.sun, count: jitters * sunsPerJitter),
            sky: sums.mean(.sky, count: jitters * skiesPerJitter),
            cover: sums.mean(.cover, count: jitters),
            width: width,
            height: height
        )
    }

    /// Tone-maps the light and writes an sRGB image with the ground's shadow in the alpha.
    private static func develop(
        sun: [SIMD4<Float>], sky: [SIMD4<Float>], cover: [SIMD4<Float>], width: Int, height: Int
    ) throws -> CGImage {
        let ctx = try Renderer.canvas(width: width, height: height)
        guard let base = ctx.data else { throw RenderError.snapshot("develop") }
        let out = base.assumingMemoryBound(to: UInt8.self)
        for row in 0 ..< height {
            for column in 0 ..< width {
                let index = row * width + column
                let pixel = shade(sun: sun[index], sky: sky[index], cover: min(1, cover[index].w))
                let offset = row * ctx.bytesPerRow + column * 4
                for channel in 0 ..< 4 {
                    out[offset + channel] = UInt8(pixel[channel] * 255 + 0.5)
                }
            }
        }
        guard let image = ctx.makeImage() else { throw RenderError.snapshot("develop") }
        return image
    }

    /// One premultiplied sRGB pixel from the light that fell on it.
    private static func shade(sun: SIMD4<Float>, sky: SIMD4<Float>, cover: Float) -> SIMD4<Float> {
        let shadow = max(0, 0.50 * max(0, sun.w - cover) + 0.50 * max(0, sky.w - cover - 0.10))
        let alpha = min(1, cover + shadow)
        guard alpha > 0.002 else { return .zero }
        var rgb = SIMD3<Float>(0.020, 0.022, 0.035) * shadow
        if cover > 0.002 {
            let light = (SIMD3(sun.x, sun.y, sun.z) + SIMD3(sky.x, sky.y, sky.z)) / cover
            // A filmic shoulder: shadows keep their colour, bright plaster doesn't clip.
            let mapped = (light * (light * 2.51 + 0.03)) / (light * (light * 2.43 + 0.59) + 0.14)
            rgb += simd_clamp(mapped, .zero, .one) * cover
        }
        var pixel = SIMD4<Float>(0, 0, 0, alpha)
        for channel in 0 ..< 3 {
            let straight = max(0, min(1, rgb[channel] / alpha))
            let encoded = straight <= 0.0031308 ? straight * 12.92 : 1.055 * pow(straight, 1 / 2.4) - 0.055
            pixel[channel] = encoded * alpha
        }
        return pixel
    }
}

/// The sums a render keeps.
private enum Layer: Int, CaseIterable {
    case sun, sky, cover
}

private extension RichRenderer {
    /// The scene, camera and the one movable light.
    struct Stage {
        let device: MTLDevice
        let renderer: SCNRenderer
        let floor: SCNNode?
        private let camera: SCNNode
        private let home: SCNVector3
        private let centre: SCNVector3
        private let lamp = SCNNode()
        private let light = SCNLight()

        init(_ model: SCNNode, cell: SpriteCell, ground: Bool) throws {
            guard let device = MTLCreateSystemDefaultDevice() else { throw RenderError.noMetalDevice }
            self.device = device
            let scene = SCNScene()
            scene.background.contents = NSColor.clear
            scene.rootNode.addChildNode(model)
            floor = ground ? Rig.shadowCatcher() : nil
            floor.map(scene.rootNode.addChildNode)
            camera = Rig.camera(for: cell)
            camera.camera?.wantsHDR = false
            camera.camera?.screenSpaceAmbientOcclusionIntensity = 0
            scene.rootNode.addChildNode(camera)
            home = camera.position
            centre = SCNVector3(cell.sizeMetres / 2, 1, cell.depthMetres / 2)

            light.type = .directional
            light.castsShadow = true
            light.shadowMapSize = CGSize(width: 2048, height: 2048)
            light.shadowSampleCount = 4
            light.shadowRadius = 1
            light.shadowBias = 2
            light.shadowColor = NSColor(white: 0, alpha: 1)
            light.orthographicScale = max(cell.sizeMetres, cell.depthMetres) * 1.15
            light.zNear = 1
            light.zFar = 120
            lamp.light = light
            scene.rootNode.addChildNode(lamp)

            // Light thrown back up by the ground; the sun and sky passes both carry a little.
            let bounce = SCNLight()
            bounce.type = .ambient
            bounce.color = NSColor(red: 1.0, green: 0.93, blue: 0.80, alpha: 1)
            bounce.intensity = 75
            let glow = SCNNode()
            glow.light = bounce
            scene.rootNode.addChildNode(glow)

            renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = scene
            renderer.pointOfView = camera
        }

        /// Shifts the camera by a fraction of a pixel.
        func nudge(_ offset: (Double, Double), scale: Int) {
            let pixel = 1 / (Iso.pxPerMetre * CGFloat(scale))
            camera.position = home + Projection.right * ((offset.0 - 0.5) * pixel) + Iso.up * ((offset.1 - 0.5) * pixel)
        }

        func aim(_ direction: SCNVector3, _ colour: NSColor, _ intensity: CGFloat) {
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            light.color = colour
            light.intensity = intensity
            lamp.position = centre + direction.normalized * 50
            lamp.look(at: centre)
            SCNTransaction.commit()
            SCNTransaction.flush()
        }
    }

    /// Three running sums on the GPU: sunlight, sky light and the model's own coverage.
    struct Accumulator {
        private let width: Int
        private let height: Int
        private let queue: MTLCommandQueue
        private let pipeline: MTLComputePipelineState
        private let target: MTLTexture
        private let depth: MTLTexture
        private let sums: [MTLTexture]

        init(device: MTLDevice, width: Int, height: Int) throws {
            self.width = width
            self.height = height
            let library = try device.makeLibrary(source: RichRenderer.kernel, options: nil)
            guard let queue = device.makeCommandQueue(), let function = library.makeFunction(name: "add") else {
                throw RenderError.snapshot("kernel")
            }
            self.queue = queue
            pipeline = try device.makeComputePipelineState(function: function)

            func texture(_ format: MTLPixelFormat, _ usage: MTLTextureUsage, _ storage: MTLStorageMode) throws -> MTLTexture {
                let descriptor = MTLTextureDescriptor
                    .texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
                descriptor.usage = usage
                descriptor.storageMode = storage
                guard let made = device.makeTexture(descriptor: descriptor) else { throw RenderError.snapshot("texture") }
                return made
            }
            target = try texture(.rgba16Float, [.renderTarget, .shaderRead], .private)
            depth = try texture(.depth32Float, .renderTarget, .private)
            sums = try Layer.allCases.map { _ in try texture(.rgba32Float, [.shaderRead, .shaderWrite], .shared) }
            let zero = [Float](repeating: 0, count: width * height * 4)
            for sum in sums {
                sum.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: zero, bytesPerRow: width * 16)
            }
        }

        /// Renders one pass of `renderer`'s scene and adds it to `layer`.
        func add(_ renderer: SCNRenderer, into layer: Layer, time: Double) throws {
            guard let commands = queue.makeCommandBuffer() else { throw RenderError.snapshot("commands") }
            let descriptor = MTLRenderPassDescriptor()
            descriptor.colorAttachments[0].texture = target
            descriptor.colorAttachments[0].loadAction = .clear
            descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            descriptor.colorAttachments[0].storeAction = .store
            descriptor.depthAttachment.texture = depth
            descriptor.depthAttachment.loadAction = .clear
            descriptor.depthAttachment.clearDepth = renderer.usesReverseZ ? 0 : 1
            let viewport = CGRect(x: 0, y: 0, width: width, height: height)
            renderer.render(atTime: time, viewport: viewport, commandBuffer: commands, passDescriptor: descriptor)
            guard let encoder = commands.makeComputeCommandEncoder() else { throw RenderError.snapshot("encoder") }
            encoder.setComputePipelineState(pipeline)
            encoder.setTexture(target, index: 0)
            encoder.setTexture(sums[layer.rawValue], index: 1)
            let group = MTLSize(width: 16, height: 16, depth: 1)
            encoder.dispatchThreads(MTLSize(width: width, height: height, depth: 1), threadsPerThreadgroup: group)
            encoder.endEncoding()
            commands.commit()
            commands.waitUntilCompleted()
            // A pass lost on a busy GPU would leave the sprite silently darker.
            guard commands.status == .completed else { throw RenderError.snapshot("accumulate") }
        }

        /// The layer's sum divided by the passes that went into it.
        func mean(_ layer: Layer, count: Int) -> [SIMD4<Float>] {
            var pixels = [SIMD4<Float>](repeating: .zero, count: width * height)
            pixels.withUnsafeMutableBytes { buffer in
                guard let base = buffer.baseAddress else { return }
                let region = MTLRegionMake2D(0, 0, width, height)
                sums[layer.rawValue].getBytes(base, bytesPerRow: width * 16, from: region, mipmapLevel: 0)
            }
            return pixels.map { $0 / Float(count) }
        }
    }
}
