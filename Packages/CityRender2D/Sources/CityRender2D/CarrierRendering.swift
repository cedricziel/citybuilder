import CityCore
import CoreGraphics
import SpriteKit

/// What a carrier holds, by good family. Carrier sprites are drawn per
/// family, so goods that look alike share one. Spec: `rendering-2_5d` /
/// Carriers glide and show their load.
public enum CarrierLoad: String, CaseIterable, Sendable {
    case logs, sack, barrel, crate

    public static func family(of good: Good) -> CarrierLoad {
        // Goods added in a pack need no Swift edit: they travel in crates.
        switch good {
        case .wood, .planks: .logs
        case .beer, .wine: .barrel
        case .food, .bread, .grain, .flour, .hops, .grapes, .teaLeaves, .tea, .coffeeCherries, .coffee: .sack
        default: .crate
        }
    }
}

extension Carrier {
    var good: Good {
        mission.good
    }
}

public extension SpriteAtlas {
    /// The walk cycle of a carrier holding `load`: its own frames when the
    /// atlas has every one, else the walker's. The one lookup carrier art
    /// goes through.
    static func carrierAnimation(load: CarrierLoad, facing: WalkerFacing) -> [SKTexture]? {
        frames(for: .carrier(load, facing)) ?? walkerAnimation(facing: facing)
    }
}

struct CarrierVisual {
    let node: SKSpriteNode
    var look: CarrierLook
    /// The road tile it was last seen on, which its node walks to.
    var tile: TileCoordinate?
    /// Where the current walk started, and the points it passes.
    var route: [CGPoint] = []
    var movedAt: TimeInterval
    /// False while the game is paused and the carrier stands on its frame 0.
    var walking = true
}

/// Who walks the road: a carrier with a load, a fire watch's watchman with his bucket, or a market porter
/// with the yoke's baskets filled or, on the way back, empty.
enum RoadFigure: Equatable {
    case carrier(CarrierLoad)
    case watchman
    case porter(empty: Bool)
}

struct CarrierLook: Equatable {
    let figure: RoadFigure
    let facing: SpriteAtlas.WalkerFacing
    var vehicle: Vehicle?
}

/// One figure on the road this tick: a carrier, or a watchman, who stands still while he douses.
private struct RoadWalker {
    let id: EntityID
    let look: CarrierLook
    let path: [TileCoordinate]
    let index: Int
    let moving: Bool

    var tile: TileCoordinate? {
        path.indices.contains(index) ? path[index] : nil
    }
}

extension IsoWorldScene {
    /// Despawns finished carriers, and glides live ones to their tile over
    /// the time since their last step, so they keep pace at any speed.
    func reconcileCarriers(with snapshot: WorldSnapshot, now: TimeInterval) {
        guard snapshot.tickCount != lastCarrierTick else {
            // Paused: carriers stop mid-road on their standing frame instead of walking in place.
            if simulationIsStill(now: now) {
                for (id, visual) in carrierVisuals where visual.walking {
                    Self.animate(visual.node, look: visual.look, moving: false)
                    carrierVisuals[id]?.walking = false
                }
            }
            return
        }
        lastCarrierTick = snapshot.tickCount
        let walkers = Self.roadWalkers(in: snapshot)
        let live = Set(walkers.map(\.id))
        for (id, visual) in carrierVisuals where !live.contains(id) {
            visual.node.removeFromParent()
            carrierVisuals.removeValue(forKey: id)
        }
        for walker in walkers {
            let (look, tile) = (walker.look, walker.tile)
            guard var visual = carrierVisuals[walker.id] else {
                let node = SKSpriteNode.walker()
                node.position = Self.position(of: tile)
                node.zPosition = Self.figureZ(at: node.position)
                Self.animate(node, look: look, moving: walker.moving)
                addChild(node)
                carrierVisuals[walker.id] = CarrierVisual(node: node, look: look, tile: tile, movedAt: now, walking: walker.moving)
                continue
            }
            if visual.look != look || visual.walking != walker.moving {
                visual.look = look
                visual.walking = walker.moving
                Self.animate(visual.node, look: look, moving: walker.moving)
            }
            if visual.tile != tile {
                let step = min(0.25, max(0.03, now - visual.movedAt))
                // Road tile by road tile: a straight line past a corner crosses the buildings beside it.
                let points = Self.unwalked(visual.route, from: visual.node.position)
                    + Self.tiles(from: visual.tile, to: walker.index, along: walker.path).map(Self.position(of:))
                visual.route = [visual.node.position] + points
                visual.node.glide(through: points, duration: step)
                visual.tile = tile
                visual.movedAt = now
            }
            carrierVisuals[walker.id] = visual
        }
    }

    /// Sorts each carrier by where this frame draws it, once its glide has moved it, so one stepping out
    /// from behind a building stays behind it until it is level with it.
    func sortCarriers() {
        for visual in carrierVisuals.values {
            visual.node.zPosition = Self.figureZ(at: visual.node.position)
        }
    }

    /// The carriers, the porters and the watchmen at work, each with its look and where it stands.
    private static func roadWalkers(in snapshot: WorldSnapshot) -> [RoadWalker] {
        snapshot.carriers.map { carrier in
            RoadWalker(
                id: carrier.id,
                look: CarrierLook(
                    figure: .carrier(CarrierLoad.family(of: carrier.good)), facing: facing(of: carrier), vehicle: carrier.vehicle
                ),
                path: carrier.path,
                index: carrier.pathIndex,
                moving: true
            )
        } + snapshot.porters.map { porter in
            RoadWalker(
                id: porter.id,
                look: CarrierLook(figure: .porter(empty: porter.returning), facing: facing(path: porter.path, index: porter.pathIndex)),
                path: porter.path,
                index: porter.pathIndex,
                moving: true
            )
        } + snapshot.watchmen.map { man in
            // Dousing, he stands on the fire's road tile still facing the way he came.
            let step = min(man.pathIndex, man.path.count - 2)
            return RoadWalker(
                id: man.watch,
                look: CarrierLook(figure: .watchman, facing: facing(path: man.path, index: step)),
                path: man.path,
                index: man.pathIndex,
                moving: !man.isDousing
            )
        }
    }

    /// The tiles a figure walks from `last` to `path[index]`, more than one when several ticks passed
    /// between frames. It may have turned round since, on a reversed path, with `last` now further along.
    /// A tile that is no longer on its path leaves only the new one.
    static func tiles(from last: TileCoordinate?, to index: Int, along path: [TileCoordinate]) -> [TileCoordinate] {
        guard path.indices.contains(index) else { return [] }
        guard let last, let start = path.firstIndex(of: last), start != index else { return [path[index]] }
        return start < index ? Array(path[(start + 1) ... index]) : path[index ..< start].reversed()
    }

    /// The points of `route` still ahead of a figure standing at `point` on one of its legs.
    static func unwalked(_ route: [CGPoint], from point: CGPoint) -> [CGPoint] {
        func isOnLeg(endingAt end: Int) -> Bool {
            let (from, to) = (route[end - 1], route[end])
            let detour = hypot(point.x - from.x, point.y - from.y) + hypot(to.x - point.x, to.y - point.y)
            return detour - hypot(to.x - from.x, to.y - from.y) < 0.1
        }
        guard route.count > 1, point != route.last, let end = (1 ..< route.count).first(where: isOnLeg) else { return [] }
        return Array(route[end...])
    }

    /// The figure's own frames, or the walker's while its art is missing, each with its own key.
    private static func animate(_ node: SKSpriteNode, look: CarrierLook, moving: Bool = true) {
        if let vehicle = look.vehicle, let frames = SpriteAtlas.frames(for: .vehicle(vehicle, look.facing)) {
            node.anchorPoint = SpriteAtlas.vehicleAnchor(vehicle)
            node.playWalkCycle(.vehicle(vehicle, look.facing), frames: frames, moving: moving)
            return
        }
        node.anchorPoint = SpriteAtlas.walkerAnchor
        let own: SpriteAnimation.AnimationKey = switch look.figure {
        case let .carrier(load): .carrier(load, look.facing)
        case .watchman: .watchman(look.facing)
        case let .porter(empty): .porter(look.facing, empty: empty)
        }
        if let frames = SpriteAtlas.frames(for: own) {
            node.playWalkCycle(own, frames: frames, moving: moving)
        } else {
            node.playWalkCycle(.walker(look.facing), frames: SpriteAtlas.walkerAnimation(facing: look.facing), moving: moving)
        }
    }

    /// Facing from the next path segment.
    static func facing(of carrier: Carrier) -> SpriteAtlas.WalkerFacing {
        facing(path: carrier.path, index: carrier.pathIndex)
    }

    /// Facing along the step from `path[index]` to the next tile.
    static func facing(path: [TileCoordinate], index: Int) -> SpriteAtlas.WalkerFacing {
        guard index >= 0, index < path.count - 1 else { return .se }
        let from = path[index], next = path[index + 1]
        return SpriteAtlas.WalkerFacing(stepX: Double(next.x - from.x), stepY: Double(next.y - from.y))
    }

    static func position(of carrier: Carrier) -> CGPoint {
        position(of: carrier.currentTile)
    }

    /// Slightly below the tile centre, so the figure stands on the tile.
    static func position(of tile: TileCoordinate?) -> CGPoint {
        guard let current = tile else { return .zero }
        let base = IsoMath.screenPoint(forTile: current)
        return CGPoint(x: base.x, y: base.y - IsoMath.tileHeight / 2)
    }
}
