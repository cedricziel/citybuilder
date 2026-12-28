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
    let birds: [BirdNode]
    private let start: CGPoint
    private let velocity: CGVector
    private let launched: Double
    private let duration: Double

    init(count: Int, start: CGPoint, direction: CGVector, distance: CGFloat, launched: Double) {
        let speed: CGFloat = 70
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
    private var rng = DeterministicRNG(seed: 0xB1D5_F10C)
    private(set) var nextFlockAt: TimeInterval?
    private var gullTile: TileCoordinate?
    private var lastRange: String?
    private var lastSeen: TimeInterval?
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
        defer { lastSeen = now }
        guard StrollerPlanner.residentsOut(atTick: snapshot.tickCount), motion != .stopped else {
            removeAllChildren()
            nextFlockAt = nil
            gullTile = nil
            lastRange = nil
            return
        }
        isHidden = snapshot.camera.zoom < Self.minZoom
        // Paused, the birds hang where they are and no flock sets out; the wait for the next one
        // resumes where it stopped.
        guard motion == .running else {
            nextFlockAt = nextFlockAt.map { $0 + now - (lastSeen ?? now) }
            return
        }
        clock += max(0, now - (lastSeen ?? now))
        let range = Culling.visibleTileRange(
            camera: snapshot.camera, viewSize: viewSize, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight
        )
        updateGulls(snapshot: snapshot, range: range)
        if let flock, !flock.fly(at: clock) { flock.removeFromParent() }
        gulls?.wheel(at: clock)
        guard let due = nextFlockAt else {
            nextFlockAt = now + uniform(10 ... 25)
            return
        }
        if flock == nil, now >= due {
            launchFlock(camera: snapshot.camera, viewSize: viewSize)
            nextFlockAt = now + uniform(BirdPlanner.flockGap)
        }
    }

    private func uniform(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + Double(rng.next() % 10000) / 10000 * (range.upperBound - range.lowerBound)
    }

    private func launchFlock(camera: Camera, viewSize: CGSize) {
        let centre = IsoMath.screenPoint(forTileFractionalX: camera.centerX, fractionalY: camera.centerY)
        let reach = (viewSize.width * viewSize.width + viewSize.height * viewSize.height).squareRoot() / (2 * CGFloat(camera.zoom)) + 80
        let angle = CGFloat(uniform(0 ... 2 * Double.pi))
        let direction = CGVector(dx: cos(angle), dy: sin(angle))
        let count = BirdPlanner.flockSizes.lowerBound + Int(rng.next() % UInt64(BirdPlanner.flockSizes.count))
        addChild(FlockNode(
            count: count, start: CGPoint(x: centre.x - direction.dx * reach, y: centre.y - direction.dy * reach),
            direction: direction, distance: 2 * reach, launched: clock
        ))
    }

    private func updateGulls(snapshot: WorldSnapshot, range: (xRange: ClosedRange<Int>, yRange: ClosedRange<Int>)?) {
        // The coast is looked for again when the view or the zoom gate
        // changes, and every 5 s for new shoreline.
        let near = snapshot.camera.zoom >= Self.minZoom
        let key = range.map { "\($0.xRange)\($0.yRange)\(near)\(snapshot.tickCount / 50)" }
        guard key != lastRange else { return }
        lastRange = key
        let tile = range.flatMap { near
            ? BirdPlanner.coastTile(in: snapshot, xRange: $0.xRange, yRange: $0.yRange)
            : nil
        }
        guard tile != gullTile || (tile != nil && gulls == nil) else { return }
        gulls?.removeFromParent()
        gullTile = tile
        guard let tile else { return }
        let group = GullsNode()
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
