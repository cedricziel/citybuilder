import CityCore
import CoreGraphics
import SpriteKit

/// What the camera shows of the weather: the softer light and the rain or snow falling in three
/// depths. It hangs on the camera, so it is measured in screen points and costs the same at every
/// zoom. It lies under the night shade, which darkens it with the town, and under badges and the
/// ghost. Spec: `rendering-2_5d` / Rain and snow fall over the map.
final class WeatherLayerNode: SKNode {
    static let depth: CGFloat = 91
    /// The phone the particle counts are given for, in points.
    static let phoneArea: CGFloat = 375 * 667
    static let ghostShare = 0.3

    private struct Layer {
        let count: Int
        let size: ClosedRange<CGFloat>
        let speed: ClosedRange<CGFloat>
        let alpha: CGFloat
    }

    /// A snowflake's `size` is its width; a raindrop's is its length. Speeds are points a second.
    private static let snow = [
        Layer(count: 210, size: 1.4 ... 2, speed: 20 ... 30, alpha: 0.6),
        Layer(count: 170, size: 2.4 ... 3.3, speed: 37 ... 52, alpha: 0.85),
        Layer(count: 70, size: 4.2 ... 5.5, speed: 65 ... 85, alpha: 0.9)
    ]
    private static let rain = [
        Layer(count: 180, size: 6 ... 9, speed: 325 ... 375, alpha: 0.3),
        Layer(count: 120, size: 11 ... 15, speed: 475 ... 550, alpha: 0.42),
        Layer(count: 50, size: 18 ... 23, speed: 675 ... 750, alpha: 0.5)
    ]
    private static let rainWidth: [CGFloat] = [0.6, 0.8, 1.2]

    private struct Particle {
        let node: SKSpriteNode
        let depth: Int
        let speed: CGFloat
        let phase: CGFloat
        /// Its place in the queue, 0 to 1: it shows once this much of the fall has begun.
        let order: Double
    }

    private var rng = DeterministicRNG(seed: 0x5A0F_1A4E)
    private var particles: [Particle] = []
    private let tint = SKSpriteNode()
    private let falling = SKNode()
    private var built: (kind: WeatherKind, size: CGSize)?
    /// Seconds of weather shown, for the gusts; it stands while the game is paused.
    private(set) var clock: CGFloat = 0

    override init() {
        super.init()
        zPosition = Self.depth
        tint.size = CGSize(width: 8192, height: 8192)
        tint.color = SKColor(red: 70 / 255, green: 95 / 255, blue: 130 / 255, alpha: 1)
        falling.zPosition = 0.5
        addChild(tint)
        addChild(falling)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The sprites on screen now; for tests.
    var shown: [SKSpriteNode] {
        particles.map(\.node).filter { !$0.isHidden }
    }

    /// How much of the fall is drawn, 0 to 1; for tests.
    var fallAlpha: CGFloat {
        falling.isHidden ? 0 : falling.alpha
    }

    var lightAlpha: CGFloat {
        tint.alpha
    }

    struct Frame {
        let kind: WeatherKind
        let levels: WeatherLevels
        let viewSize: CGSize
        let zoom: Double
        /// Seconds since the last frame; 0 while the game is paused.
        let elapsed: CGFloat
        /// How much of the fall Reduce Motion leaves, 0 to 1.
        var motion: CGFloat = 1
        let ghost: Bool
    }

    func show(_ frame: Frame) {
        // Snow needs a darker sky than rain so white flakes show over white ground.
        tint.alpha = CGFloat((frame.kind == .snow ? 0.2 : 0.13) * frame.levels.light)
        tint.isHidden = tint.alpha == 0
        guard frame.motion > 0, frame.kind != .coastFog, frame.levels.fall > 0 else {
            falling.isHidden = true
            return
        }
        falling.isHidden = false
        falling.alpha = frame.motion
        if built?.kind != frame.kind || built?.size != frame.viewSize {
            build(kind: frame.kind, size: frame.viewSize)
        }
        clock += frame.elapsed
        move(frame)
    }

    private func build(kind: WeatherKind, size: CGSize) {
        built = (kind, size)
        falling.removeAllChildren()
        particles = []
        let layers = kind == .snow ? Self.snow : Self.rain
        let texture = kind == .snow ? WeatherArt.flake : WeatherArt.drop
        let density = min(max(size.width * size.height / Self.phoneArea, 0.5), 2)
        for (depth, layer) in layers.enumerated() {
            for _ in 0 ..< Int((CGFloat(layer.count) * density).rounded()) {
                let extent = uniform(layer.size)
                let node = SKSpriteNode(texture: texture)
                node.size = kind == .snow
                    ? CGSize(width: extent, height: extent)
                    : CGSize(width: Self.rainWidth[depth], height: extent)
                node.alpha = layer.alpha
                node.position = CGPoint(
                    x: uniform(-size.width / 2 ... size.width / 2),
                    y: uniform(-size.height / 2 ... size.height / 2)
                )
                falling.addChild(node)
                particles.append(Particle(
                    node: node, depth: depth, speed: uniform(layer.speed), phase: uniform(0 ... 6.28),
                    order: Double(uniform(0 ... 1))
                ))
            }
        }
    }

    private func move(_ frame: Frame) {
        let size = frame.viewSize
        // Far out everything is a little smaller and slower; snow less so, or it is lost on white ground.
        let far: CGFloat = frame.kind == .snow ? 0.85 : 0.66
        let nearness = min(max((CGFloat(frame.zoom) - 0.5) / 0.5, 0), 1)
        let scale = far + (1 - far) * nearness
        let gust = max(0, sin(clock * 0.9) + 0.5 * sin(clock * 2.3 + 1)) / 1.5
        let slant = 0.16 + 0.1 * gust
        let share = frame.levels.fall * (frame.ghost ? Self.ghostShare : 1)
        let edge: CGFloat = 25
        for particle in particles {
            let node = particle.node
            node.isHidden = particle.order >= share
            node.setScale(scale)
            var position = node.position
            let fall = particle.speed * scale * frame.elapsed
            position.y -= fall
            if frame.kind == .snow {
                let wind = (14 + 40 * gust) * (0.6 + 0.3 * CGFloat(particle.depth))
                position.x += (wind + 9 * sin(clock * 1.6 + particle.phase)) * frame.elapsed
                node.zRotation = 0
            } else {
                position.x += fall * slant
                node.zRotation = atan(slant)
            }
            if position.y < -size.height / 2 - edge {
                position.y += size.height + 2 * edge
                position.x = uniform(-size.width / 2 ... size.width / 2)
            }
            if position.x > size.width / 2 + edge {
                position.x -= size.width + 2 * edge
            }
            node.position = position
        }
    }

    private func uniform(_ range: ClosedRange<CGFloat>) -> CGFloat {
        range.lowerBound + CGFloat(rng.next() % 10000) / 10000 * (range.upperBound - range.lowerBound)
    }
}

/// The flake and the drop, drawn in code. One texture per fall, so all its sprites share one draw.
@MainActor
enum WeatherArt {
    /// White with a thin blue-grey edge, so it shows over snow.
    static let flake = texture(width: 16, height: 16) { context in
        context.setFillColor(CGColor(red: 0.27, green: 0.35, blue: 0.49, alpha: 0.45))
        context.fillEllipse(in: CGRect(x: 0, y: 0, width: 16, height: 16))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fillEllipse(in: CGRect(x: 2, y: 2, width: 12, height: 12))
    }

    static let drop = texture(width: 4, height: 32) { context in
        context.setFillColor(CGColor(red: 0.8, green: 0.87, blue: 0.94, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 32))
    }

    /// The ring a drop leaves on water, twice as wide as high.
    static let ring = texture(width: 40, height: 20) { context in
        context.setStrokeColor(CGColor(red: 0.86, green: 0.92, blue: 0.94, alpha: 1))
        context.setLineWidth(2)
        context.strokeEllipse(in: CGRect(x: 1, y: 1, width: 38, height: 18))
    }

    /// A soft bank of fog: a few faint round patches that run into one another.
    static let bank = texture(width: 128, height: 64) { context in
        let grey = { (alpha: CGFloat) in CGColor(red: 0.87, green: 0.9, blue: 0.91, alpha: alpha) }
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [grey(0.75), grey(0)] as CFArray, locations: [0, 1]
        )
        else { return }
        // Drawn twice as high as wide and then squeezed, to lie flat on the ground.
        context.scaleBy(x: 1, y: 0.5)
        let patches: [(CGPoint, CGFloat)] = [
            (CGPoint(x: 48, y: 62), 46), (CGPoint(x: 82, y: 70), 42), (CGPoint(x: 64, y: 50), 40),
            (CGPoint(x: 30, y: 70), 28), (CGPoint(x: 100, y: 56), 26)
        ]
        for (centre, radius) in patches {
            context.drawRadialGradient(
                gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: radius, options: []
            )
        }
    }

    private static func texture(width: Int, height: Int, draw: (CGContext) -> Void) -> SKTexture {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        else { return SKTexture() }
        draw(context)
        let texture = context.makeImage().map { SKTexture(cgImage: $0) } ?? SKTexture()
        texture.filteringMode = .linear
        return texture
    }
}
