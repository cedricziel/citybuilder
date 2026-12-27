import CityCore
import SpriteKit

public extension SpriteAtlas.WalkerFacing {
    /// The facing for a step in tile space: +x is screen down-right (se),
    /// +y is down-left (sw); the larger component wins.
    init(stepX dx: Double, stepY dy: Double) {
        if abs(dx) >= abs(dy) {
            self = dx >= 0 ? .se : .nw
        } else {
            self = dy >= 0 ? .sw : .ne
        }
    }
}

extension SKSpriteNode {
    static let walkKey = "walk"

    /// A person node, anchored at the feet; the caller sorts it by depth (`IsoWorldScene.depthZ`).
    static func walker() -> SKSpriteNode {
        let node = SKSpriteNode()
        node.anchorPoint = SpriteAtlas.walkerAnchor
        return node
    }

    /// Shows the first of `frames`, `key`'s own, and, while `moving`, loops them at `key`'s pace, from
    /// the shared action cache when the atlas has them. Asking again for the cycle already playing leaves
    /// it running.
    func playWalkCycle(_ key: SpriteAnimation.AnimationKey, frames: [SKTexture]?, moving: Bool = true) {
        if moving, isWalking, userData?[Self.walkKey] as? SpriteAnimation.AnimationKey == key { return }
        removeAction(forKey: Self.walkKey)
        userData?.removeObject(forKey: Self.walkKey)
        guard let frames, let first = frames.first else { return }
        texture = first
        size = first.size()
        guard moving, frames.count > 1, let entry = SpriteAnimation.entry(for: key) else { return }
        run(
            SpriteAnimation.loopingAction(for: key) ?? .repeatForever(.animate(with: frames, timePerFrame: entry.timePerFrame)),
            withKey: Self.walkKey
        )
        if userData == nil { userData = [:] }
        userData?[Self.walkKey] = key
    }

    /// Whether the walk cycle is playing.
    var isWalking: Bool {
        action(forKey: Self.walkKey) != nil
    }
}

extension SKNode {
    static let glideKey = "glide"

    /// Moves to the next 10 Hz position over `duration` instead of jumping,
    /// replacing any glide still running.
    func glide(to target: CGPoint, duration: TimeInterval = 0.1) {
        run(.move(to: target, duration: duration), withKey: Self.glideKey)
    }

    /// Walks through `points` at one pace, taking `duration` for all of it, replacing any glide still running.
    func glide(through points: [CGPoint], duration: TimeInterval) {
        let legs = zip([position] + points, points).map { hypot($1.x - $0.x, $1.y - $0.y) }
        let length = max(legs.reduce(0, +), .leastNonzeroMagnitude)
        let moves = zip(points, legs).map { SKAction.move(to: $0, duration: duration * $1 / length) }
        run(.sequence(moves), withKey: Self.glideKey)
    }

    /// Glides to `target` and sorts by `depth` of where the figure stands:
    /// on the way, by the further back of its two ends, so a figure leaving
    /// from behind a building never draws over its corner, and by the
    /// target once it arrives. A position it is already at needs no move.
    func glide(to target: CGPoint, sortingBy depth: @escaping (CGPoint) -> CGFloat) {
        guard hypot(position.x - target.x, position.y - target.y) > 0.01 else {
            zPosition = depth(target)
            return
        }
        zPosition = min(depth(position), depth(target))
        run(.sequence([.move(to: target, duration: 0.1), .run { [weak self] in self?.zPosition = depth(target) }]), withKey: Self.glideKey)
    }
}

extension StrollerPlanner {
    /// Residents are out walking by day and at dusk.
    static func residentsOut(atTick tick: UInt64) -> Bool {
        let phase = TimeOfDay(tick: tick).phase
        return phase == .day || phase == .dusk
    }
}
