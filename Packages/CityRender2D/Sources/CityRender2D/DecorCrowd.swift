import CityCore
import SpriteKit

/// People at the fountains. Drawn from the snapshot, never simulated: each one is a stroller who
/// stopped there, so the town never shows more figures. Spec: `rendering-2_5d` / The town enjoys its
/// decorations (design D14 of `add-decorations`).
public enum DecorCrowdPlanner {
    /// A place someone from `house` takes at the piece on `anchor`.
    struct Seat: Hashable {
        let anchor: TileCoordinate
        let slot: Int
        let house: EntityID
    }

    public struct Figure: Hashable, Sendable {
        public let anchor: TileCoordinate
        public let slot: Int
        public let house: EntityID
        /// Position in fractional tile coordinates.
        public let col: Double
        public let row: Double
        public let walking: Bool
        public let facing: SpriteAtlas.WalkerFacing
        /// Whether the figure is on the near side of the piece, and drawn over it.
        public let inFront: Bool
    }

    static let maxPerFountain = 4
    static let maxOnScreen = 24
    static let residentsPerFigure: UInt32 = 3
    static let reach = 12
    static let ticksPerVisit: UInt64 = 90
    static let walkTicks: UInt64 = 20
    /// Around the basin in tiles from the footprint's far corner, in walking order.
    static let ring: [(u: Double, v: Double)] = [
        (0.15, 0.15), (1, 0.15), (1.85, 0.15), (1.85, 1), (1.85, 1.85), (1, 1.85), (0.15, 1.85), (0.15, 1)
    ]

    public static func figures(
        in snapshot: WorldSnapshot,
        xRange: ClosedRange<Int>,
        yRange: ClosedRange<Int>,
        reduceMotion: Bool
    ) -> [Figure] {
        figures(at: StrollerPlanner.plan(in: snapshot).seats, tick: snapshot.tickCount, in: (xRange, yRange), reduceMotion: reduceMotion)
    }

    static func figures(
        at seats: [Seat], tick: UInt64, in view: (x: ClosedRange<Int>, y: ClosedRange<Int>), reduceMotion: Bool
    ) -> [Figure] {
        seats.lazy.filter { view.x.contains($0.anchor.x) && view.y.contains($0.anchor.y) }
            .prefix(maxOnScreen)
            .map { figure(at: $0, tick: reduceMotion ? 0 : tick) }
    }

    /// Who stops where. `walkers` counts each house's strollers: a house sends one at most, and none
    /// when only one is out, so that a decorated street never looks emptier than a bare one.
    static func seats(in snapshot: WorldSnapshot, walkers: [EntityID: Int]) -> [Seat] {
        guard snapshot.camera.zoom >= PlazaCrowdPlanner.minZoom, let layer = snapshot.decorations else { return [] }
        let fountains = layer.anchors(of: .fountain)
        guard !fountains.isEmpty else { return [] }
        let houses = snapshot.housePopulations.compactMap { id, pop in
            snapshot.buildings[id].map { (id: id, anchor: $0.anchor, residents: pop.population) }
        }
        var free = Set(walkers.filter { $0.value > 1 }.keys)
        var seats: [Seat] = []
        for anchor in fountains {
            func distance(_ tile: TileCoordinate) -> Int {
                max(abs(tile.x - anchor.x), abs(tile.y - anchor.y))
            }
            let near = houses.filter { distance($0.anchor) <= reach }
            let residents = near.reduce(UInt32(0)) { $0 &+ $1.residents }
            let donors = near.filter { free.contains($0.id) }
                .sorted { (distance($0.anchor), $0.id.raw) < (distance($1.anchor), $1.id.raw) }
                .prefix(min(maxPerFountain, Int(residents / residentsPerFigure)))
            for (slot, donor) in donors.enumerated() {
                seats.append(Seat(anchor: anchor, slot: slot, house: donor.id))
                free.remove(donor.id)
            }
        }
        return seats
    }

    /// Two places apart on the ring, so no two share one; every so often they all move on by one, each
    /// a little after the one before.
    static func figure(at seat: Seat, tick: UInt64) -> Figure {
        var rng = DeterministicRNG(seed: UInt64(bitPattern: Int64(seat.anchor.x &* 73_856_093 ^ seat.anchor.y &* 19_349_663)))
        let clock = tick &+ rng.next() % ticksPerVisit
        let visit = clock / ticksPerVisit
        let into = Double(clock % ticksPerVisit) - Double(seat.slot * 6)
        // Who has not set off yet is still on the last visit's place.
        let index = (Int(rng.next() % UInt64(ring.count)) + seat.slot * 2 + Int(visit % UInt64(ring.count))) % ring.count
        let target = ring[index], previous = ring[(index + ring.count - 1) % ring.count]
        let progress = tick == 0 ? 1 : min(1, max(0, into / Double(walkTicks)))
        let along = previous.u + (target.u - previous.u) * progress
        let across = previous.v + (target.v - previous.v) * progress
        let walking = progress > 0 && progress < 1
        let middle = Double(DecorationKind.fountain.footprint.width) / 2
        return Figure(
            anchor: seat.anchor,
            slot: seat.slot,
            house: seat.house,
            col: Double(seat.anchor.x) - 0.5 + along,
            row: Double(seat.anchor.y) - 0.5 + across,
            walking: walking,
            facing: walking
                ? SpriteAtlas.WalkerFacing(stepX: target.u - previous.u, stepY: target.v - previous.v)
                : SpriteAtlas.WalkerFacing(stepX: middle - along, stepY: middle - across),
            inFront: along + across >= 2 * middle
        )
    }
}

struct DecorFigureKey: Hashable {
    let anchor: TileCoordinate
    let slot: Int
}

extension IsoWorldScene {
    /// Re-plans the people at the fountains when the tick, the visible tiles, the zoom threshold or
    /// Reduce Motion change.
    func reconcileDecorCrowd(with snapshot: WorldSnapshot, now: TimeInterval) {
        let seats = strollerPlan.seats
        let range = Culling.visibleTileRange(
            camera: snapshot.camera, viewSize: size, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight
        )
        let pass = PlazaPass(
            tick: snapshot.tickCount, xRange: range?.xRange, yRange: range?.yRange,
            shown: !seats.isEmpty, reduceMotion: reduceMotion
        )
        guard pass != lastDecorCrowdPass else {
            standStillAtFountains(now: now)
            return
        }
        lastDecorCrowdPass = pass
        let figures = range.map {
            DecorCrowdPlanner.figures(at: seats, tick: snapshot.tickCount, in: ($0.xRange, $0.yRange), reduceMotion: reduceMotion)
        } ?? []
        let keys = Set(figures.map { DecorFigureKey(anchor: $0.anchor, slot: $0.slot) })
        for (key, shown) in decorFigures where !keys.contains(key) {
            shown.node.removeFromParent()
            decorFigures.removeValue(forKey: key)
        }
        for figure in figures {
            showDecorFigure(figure)
        }
    }

    private func showDecorFigure(_ figure: DecorCrowdPlanner.Figure) {
        let key = DecorFigureKey(anchor: figure.anchor, slot: figure.slot)
        let target = IsoMath.screenPoint(forTileFractionalX: figure.col, fractionalY: figure.row)
        let pose = PlazaPose(
            walking: figure.walking, facing: figure.facing, look: PlazaCrowdPlanner.look(center: figure.house, slot: figure.slot)
        )
        let shown = decorFigures[key]
        let node = shown?.node ?? SKSpriteNode.walker()
        if shown == nil {
            node.position = target
            addChild(node)
        } else if node.position != target {
            node.glide(to: target)
        }
        if shown?.pose != pose { Self.apply(pose, to: node) }
        decorFigures[key] = (node, pose)
        // By the fountain's own depth: behind its far rim, over its near one.
        let footprint = DecorationKind.fountain.footprint
        let depth = Double(figure.anchor.x + figure.anchor.y) + Double(footprint.width + footprint.height) / 2
        node.zPosition = Self.depthZ(depth) + (figure.inFront ? Self.figureLift : -2 * Self.objectSink)
    }

    /// As on the plaza: no new tick for a while stops walk cycles mid-stride.
    private func standStillAtFountains(now: TimeInterval) {
        guard simulationIsStill(now: now) else { return }
        for (key, shown) in decorFigures where shown.pose.walking {
            let standing = PlazaPose(walking: false, facing: shown.pose.facing, look: shown.pose.look)
            Self.apply(standing, to: shown.node)
            decorFigures[key] = (shown.node, standing)
        }
    }
}
