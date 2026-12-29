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
    static let walkTicks = 30.0
    /// Each sets off this much after the one ahead, so a row of them never moves as one.
    static let stagger = 8.0
    /// The middle of each side of the basin, in tiles from the footprint's far corner. They form a row that
    /// ends on either side of the far corner: from there someone would seem to stand on top of the fountain.
    static let places: [(u: Double, v: Double)] = [(0.15, 1), (1, 1.85), (1.85, 1), (1, 0.15)]
    /// The way round from each place to the next goes by a footprint corner, outside its flower pot.
    static let corners: [(u: Double, v: Double)] = [(-0.1, 2.1), (2.1, 2.1), (2.1, -0.1)]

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
        let company = seats.reduce(into: [TileCoordinate: Int]()) { $0[$1.anchor, default: 0] += 1 }
        return seats.lazy.filter { view.x.contains($0.anchor.x) && view.y.contains($0.anchor.y) }
            .prefix(maxOnScreen)
            .map { figure(at: $0, of: company[$0.anchor] ?? 1, tick: reduceMotion ? 0 : tick) }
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

    /// Those at one fountain keep to neighbouring places. Every so often they all step one place on, or
    /// back, into those nobody has taken, the one in front first. Four fill the row and stay.
    static func figure(at seat: Seat, of company: Int, tick: UInt64) -> Figure {
        var rng = DeterministicRNG(seed: UInt64(bitPattern: Int64(seat.anchor.x &* 73_856_093 ^ seat.anchor.y &* 19_349_663)))
        let clock = tick &+ rng.next() % ticksPerVisit
        let visit = clock / ticksPerVisit
        let phase = rng.next() % 6
        let free = places.count - company
        func shift(_ visit: UInt64) -> Int {
            guard free > 0 else { return 0 }
            let step = Int((visit &+ phase) % UInt64(2 * free))
            return step <= free ? step : 2 * free - step
        }
        let target = seat.slot + shift(visit), previous = visit == 0 ? target : seat.slot + shift(visit - 1)
        let turn = target > previous ? company - 1 - seat.slot : seat.slot
        let into = Double(clock % ticksPerVisit) - Double(turn) * stagger
        let progress = min(1, max(0, into / walkTicks))
        let walking = previous != target && progress > 0 && progress < 1
        let spot: (u: Double, v: Double)
        var heading: (u: Double, v: Double)
        if walking {
            // Half the way to the corner, half from it.
            let corner = corners[min(previous, target)]
            let (from, to) = progress < 0.5 ? (places[previous], corner) : (corner, places[target])
            let part = progress < 0.5 ? progress * 2 : progress * 2 - 1
            spot = (from.u + (to.u - from.u) * part, from.v + (to.v - from.v) * part)
            heading = (to.u - from.u, to.v - from.v)
        } else {
            spot = places[progress < 1 ? previous : target]
            heading = (1 - spot.u, 1 - spot.v)
        }
        return Figure(
            anchor: seat.anchor,
            slot: seat.slot,
            house: seat.house,
            col: Double(seat.anchor.x) - 0.5 + spot.u,
            row: Double(seat.anchor.y) - 0.5 + spot.v,
            walking: walking,
            facing: SpriteAtlas.WalkerFacing(stepX: heading.u, stepY: heading.v),
            // Past the middle of the footprint is the near side; the side corners count, too.
            inFront: spot.u + spot.v >= 1.99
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
