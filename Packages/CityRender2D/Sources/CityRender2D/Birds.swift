import CityCore
import CoreGraphics
import SpriteKit

/// Flocks crossing the view and gulls over the coast. Drawn on scene time,
/// never from the simulation. Spec: `rendering-2_5d` / Birds cross the sky.
enum BirdPlanner {
    static let flockSizes = 5 ... 9
    /// Seconds between flocks.
    static let flockGap: ClosedRange<Double> = 40 ... 90
    static let gullCount = 3

    /// Where bird `index` of a group is in its wing-beat cycle. The golden ratio spreads any group
    /// over the cycle without two falling together.
    static func phase(of index: Int, kind: BirdKind) -> Double {
        (Double(index) * 0.618_034).truncatingRemainder(dividingBy: 1) * kind.cycle
    }

    /// A loose V behind a leader at the origin, flying toward +x.
    static func flockOffsets(count: Int) -> [CGPoint] {
        (0 ..< count).map { index in
            guard index > 0 else { return .zero }
            let rank = CGFloat((index + 1) / 2), side: CGFloat = index.isMultiple(of: 2) ? 1 : -1
            return CGPoint(x: -rank * 14, y: side * rank * 9)
        }
    }

    /// A visible water tile with land beside it, nearest the camera
    /// centre (ties by reading order), or nil when no coast is in view.
    static func coastTile(
        in snapshot: WorldSnapshot, xRange: ClosedRange<Int>, yRange: ClosedRange<Int>
    ) -> TileCoordinate? {
        let centre = (x: snapshot.camera.centerX, y: snapshot.camera.centerY)
        var best: (tile: TileCoordinate, distance: Double)?
        for row in yRange {
            for col in xRange {
                let tile = TileCoordinate(x: col, y: row)
                guard snapshot.terrain(at: tile) == .water else { continue }
                let neighbours = [(1, 0), (-1, 0), (0, 1), (0, -1)].map { TileCoordinate(x: col + $0.0, y: row + $0.1) }
                guard neighbours.contains(where: { (snapshot.terrain(at: $0) ?? .water) != .water }) else { continue }
                let distance = (Double(col) - centre.x) * (Double(col) - centre.x) + (Double(row) - centre.y) * (Double(row) - centre.y)
                if best == nil || distance < best!.distance { best = (tile, distance) }
            }
        }
        return best?.tile
    }
}

/// The bird art: IsoKit renders and their soft shadow, on one atlas page. Spec: `rendering-2_5d` / Birds cross
/// the sky.
enum BirdArt {
    static let atlasName = "Birds"
    static let shadowName = "bird-shadow"
    static let shadowAlpha: CGFloat = 0.26
    /// Where a bird's shadow falls: down and to the right of it, as the sun casts it.
    static let shadowOffset = CGVector(dx: 24, dy: -56)
    /// Every bird's stem for texture filtering (`bird-rook-ne`).
    static let stems = BirdKind.allCases.flatMap { kind in BirdHeading.allCases.map { "bird-\(kind.rawValue)-\($0.rawValue)" } }
}

/// One bird and its shadow, posed from the layer's clock.
final class BirdNode: SKNode {
    let kind: BirdKind
    /// Where in its own wing-beat cycle this bird is, so a group never beats in step.
    private let phase: Double
    private let body = SKSpriteNode()
    private(set) var textureName = ""

    init(kind: BirdKind, index: Int) {
        self.kind = kind
        phase = BirdPlanner.phase(of: index, kind: kind)
        super.init()
        let shadow = SKSpriteNode(texture: SpriteAtlas.textureOrPlaceholder(named: BirdArt.shadowName))
        shadow.alpha = BirdArt.shadowAlpha
        shadow.position = CGPoint(x: BirdArt.shadowOffset.dx, y: BirdArt.shadowOffset.dy)
        shadow.zPosition = -1
        addChild(shadow)
        addChild(body)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func pose(heading: BirdHeading, time: Double) {
        let name = kind.textureName(heading: heading, frame: kind.frame(at: time + phase))
        guard name != textureName else { return }
        textureName = name
        let texture = SpriteAtlas.textureOrPlaceholder(named: name)
        body.texture = texture
        body.size = texture.size()
    }
}

/// A V of rooks crossing the view in a straight line.
final class FlockNode: SKNode {
    static let speed: CGFloat = 70
    let birds: [BirdNode]
    private let start: CGPoint
    private let velocity: CGVector
    private let launched: Double
    /// How long the crossing takes, in seconds.
    let duration: Double

    init(count: Int, start: CGPoint, direction: CGVector, distance: CGFloat, launched: Double) {
        let speed = Self.speed
        self.start = start
        self.launched = launched
        velocity = CGVector(dx: direction.dx * speed, dy: direction.dy * speed)
        duration = Double(distance / speed)
        birds = BirdPlanner.flockOffsets(count: count).enumerated().map { index, offset in
            let bird = BirdNode(kind: .rook, index: index)
            // Rotate the V so it points along the flight.
            bird.position = CGPoint(
                x: offset.x * direction.dx - offset.y * direction.dy,
                y: offset.x * direction.dy + offset.y * direction.dx
            )
            return bird
        }
        super.init()
        name = BirdLayerNode.flockName
        birds.forEach(addChild)
        fly(at: launched)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Moves the flock to where it is at `time`; false once it has crossed.
    @discardableResult
    func fly(at time: Double) -> Bool {
        let flown = time - launched
        position = CGPoint(x: start.x + velocity.dx * flown, y: start.y + velocity.dy * flown)
        let heading = BirdHeading(velocity: velocity)
        birds.forEach { $0.pose(heading: heading, time: time) }
        return flown < duration
    }
}

/// Gulls circling over one coastal tile, each on its own ring.
final class GullsNode: SKNode {
    let birds = (0 ..< BirdPlanner.gullCount).map { BirdNode(kind: .gull, index: $0) }

    override init() {
        super.init()
        name = BirdLayerNode.gullsName
        birds.forEach(addChild)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func wheel(at time: Double) {
        for (index, bird) in birds.enumerated() {
            let radius = CGFloat(30 + index * 12), lap = 8 + Double(index) * 1.7
            let angle = CGFloat(2 * .pi * (time / lap + Double(index) / Double(birds.count)))
            bird.position = CGPoint(x: radius * cos(angle), y: radius * 0.6 * sin(angle) + 40)
            bird.pose(heading: BirdHeading(velocity: CGVector(dx: -sin(angle), dy: 0.6 * cos(angle))), time: time)
        }
    }
}

final class BirdLayerNode: SKNode {
    static let flockName = "flock"
    static let gullsName = "gulls"
    /// Under this zoom a bird is a speck of a few points, so none is shown.
    static let minZoom = 0.5
    /// Birds leave and return over this long at the zoom limit and with Reduce Motion.
    static let fade = 0.3
    /// The gulls leave over this long when dusk begins, and return over it at dawn.
    static let duskFade = 2.0
    /// A clock further on than this, or behind, is a loaded save or another game, not the same day.
    static let clockJump: UInt64 = 100
    /// Ticks per second at 1× and at 3×.
    private static let tickRates = 10.0 ... 30.0
    private var rng = DeterministicRNG(seed: 0xB1D5_F10C)
    /// Seconds of daylight until the next flock sets out; nil from dusk to dawn.
    private(set) var flockWait: TimeInterval?
    private var firstFlockOfDay = true
    private var gullTile: TileCoordinate?
    private var lastRange: String?
    private var lastSeen: TimeInterval?
    private var lastTick: UInt64?
    private var rateSample: (tick: UInt64, time: TimeInterval)?
    private var ticksPerSecond = tickRates.lowerBound
    /// Seconds the birds have flown: scene time, less the time they were held.
    private var clock = 0.0

    override init() {
        super.init()
        zPosition = 90 // over the buildings, under the night shade (95)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    var flock: FlockNode? {
        childNode(withName: Self.flockName) as? FlockNode
    }

    var gulls: GullsNode? {
        childNode(withName: Self.gullsName) as? GullsNode
    }

    func reconcile(snapshot: WorldSnapshot, viewSize: CGSize, motion: MotionState, now: TimeInterval) {
        let elapsed = max(0, now - (lastSeen ?? now))
        let tick = snapshot.tickCount
        let jumped = lastTick.map { tick < $0 || tick - $0 > Self.clockJump } ?? true
        defer { (lastSeen, lastTick) = (now, tick) }
        // Another moment altogether: the birds are simply as it has them.
        if jumped { clear() }
        measureTickRate(tick: tick, motion: motion, now: now)
        let wanted: CGFloat = motion != .stopped && snapshot.camera.zoom >= Self.minZoom ? 1 : 0
        alpha = jumped ? wanted : Self.approach(alpha, wanted, by: elapsed / Self.fade)
        isHidden = alpha == 0
        if motion == .stopped, alpha == 0 { clear() }
        // Paused, the birds hang where they are and no flock sets out.
        guard motion == .running else { return }
        clock += elapsed
        let phase = TimeOfDay(tick: tick).phase
        let light = phase == .dawn || phase == .day
        updateGulls(snapshot: snapshot, viewSize: viewSize, out: light, elapsed: elapsed, snap: jumped)
        // A flock in the air always finishes its crossing, into the dusk or the night.
        if let flock, !flock.fly(at: clock) { flock.removeFromParent() }
        gulls?.wheel(at: clock)
        guard light else {
            flockWait = nil
            return
        }
        guard let wait = flockWait else {
            flockWait = uniform(10 ... 25)
            firstFlockOfDay = true
            return
        }
        // A fast game's daylight is short, so the day's first flock comes that much sooner.
        let left = wait - elapsed * (firstFlockOfDay ? ticksPerSecond / Self.tickRates.lowerBound : 1)
        flockWait = left
        if flock == nil, left <= 0 {
            launchFlock(camera: snapshot.camera, viewSize: viewSize)
            flockWait = uniform(BirdPlanner.flockGap)
            firstFlockOfDay = false
        }
    }

    private func clear() {
        removeAllChildren()
        flockWait = nil
        gullTile = nil
        lastRange = nil
        rateSample = nil
        ticksPerSecond = Self.tickRates.lowerBound
    }

    /// The game's speed, read off the ticks of the last second or so.
    private func measureTickRate(tick: UInt64, motion: MotionState, now: TimeInterval) {
        guard motion == .running, let sample = rateSample else {
            rateSample = motion == .running ? (tick, now) : nil
            return
        }
        guard now - sample.time >= 1, tick >= sample.tick else { return }
        let measured = Double(tick - sample.tick) / (now - sample.time)
        ticksPerSecond = min(max(measured, Self.tickRates.lowerBound), Self.tickRates.upperBound)
        rateSample = (tick, now)
    }

    private static func approach(_ value: CGFloat, _ target: CGFloat, by step: Double) -> CGFloat {
        target > value ? min(target, value + CGFloat(step)) : max(target, value - CGFloat(step))
    }

    /// From the view's centre to where a flock sets out or is gone.
    private static func reach(_ camera: Camera, _ viewSize: CGSize) -> CGFloat {
        (viewSize.width * viewSize.width + viewSize.height * viewSize.height).squareRoot() / (2 * CGFloat(camera.zoom)) + 80
    }

    private func uniform(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + Double(rng.next() % 10000) / 10000 * (range.upperBound - range.lowerBound)
    }

    private func launchFlock(camera: Camera, viewSize: CGSize) {
        let centre = IsoMath.screenPoint(forTileFractionalX: camera.centerX, fractionalY: camera.centerY)
        let reach = Self.reach(camera, viewSize)
        let angle = CGFloat(uniform(0 ... 2 * Double.pi))
        let direction = CGVector(dx: cos(angle), dy: sin(angle))
        let count = BirdPlanner.flockSizes.lowerBound + Int(rng.next() % UInt64(BirdPlanner.flockSizes.count))
        addChild(FlockNode(
            count: count, start: CGPoint(x: centre.x - direction.dx * reach, y: centre.y - direction.dy * reach),
            direction: direction, distance: 2 * reach, launched: clock
        ))
    }

    /// Keeps the gulls over the coast in view while they are `out`, fading them out when they are
    /// not. Zoomed out past the limit they stay as they were, behind the hidden layer.
    private func updateGulls(snapshot: WorldSnapshot, viewSize: CGSize, out: Bool, elapsed: TimeInterval, snap: Bool) {
        if out, snapshot.camera.zoom >= Self.minZoom {
            let range = Culling.visibleTileRange(
                camera: snapshot.camera, viewSize: viewSize, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight
            )
            placeGulls(snapshot: snapshot, range: range, snap: snap)
        }
        guard let gulls else { return }
        gulls.alpha = Self.approach(gulls.alpha, out ? 1 : 0, by: elapsed / Self.duskFade)
        if gulls.alpha == 0, !out {
            gulls.removeFromParent()
            gullTile = nil
            lastRange = nil
        }
    }

    private func placeGulls(
        snapshot: WorldSnapshot, range: (xRange: ClosedRange<Int>, yRange: ClosedRange<Int>)?, snap: Bool
    ) {
        // The coast is looked for again when the view changes, and every 5 s for new shoreline.
        let key = range.map { "\($0.xRange)\($0.yRange)\(snapshot.tickCount / 50)" }
        guard key != lastRange else { return }
        lastRange = key
        let tile = range.flatMap { BirdPlanner.coastTile(in: snapshot, xRange: $0.xRange, yRange: $0.yRange) }
        guard tile != gullTile || (tile != nil && gulls == nil) else { return }
        // Moving to another stretch of coast keeps how far they have faded in.
        let shown = gulls?.alpha ?? (snap ? 1 : 0)
        gulls?.removeFromParent()
        gullTile = tile
        guard let tile else { return }
        let group = GullsNode()
        group.alpha = shown
        group.position = IsoMath.screenPoint(forTile: tile)
        group.wheel(at: clock)
        addChild(group)
    }
}

extension IsoWorldScene {
    func reconcileBirds(with snapshot: WorldSnapshot, now: TimeInterval) {
        if birdLayer.parent == nil { addChild(birdLayer) }
        birdLayer.reconcile(snapshot: snapshot, viewSize: size, motion: motionState(now: now), now: now)
    }
}
