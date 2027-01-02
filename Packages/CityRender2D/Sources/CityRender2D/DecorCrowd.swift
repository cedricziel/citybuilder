import CityCore
import SpriteKit

/// People at the fountains and on the benches. Drawn from the snapshot, never simulated: each one is a stroller who
/// stopped there, so the town never shows more figures. Spec: `rendering-2_5d` / The town enjoys its
/// decorations (design D14 of `add-decorations`).
public enum DecorCrowdPlanner {
    /// A place someone from `house` takes at the piece on `anchor`.
    struct Seat: Hashable {
        let anchor: TileCoordinate
        let slot: Int
        let house: EntityID
        var onBench = false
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
        /// On a bench rather than standing.
        public var seated = false
    }

    static let maxPerFountain = 4
    static let maxPerBench = 2
    /// How far to either side of a bench's middle one sits, and how far back, in tiles.
    static let seatAside = 0.125
    static let seatBack = 0.02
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
        reduceMotion: Bool,
        facingEast: Set<TileCoordinate> = []
    ) -> [Figure] {
        figures(
            at: StrollerPlanner.plan(in: snapshot).seats, tick: snapshot.tickCount, in: (xRange, yRange),
            reduceMotion: reduceMotion, facingEast: facingEast
        )
    }

    static func figures(
        at seats: [Seat], tick: UInt64, in view: (x: ClosedRange<Int>, y: ClosedRange<Int>), reduceMotion: Bool,
        facingEast: Set<TileCoordinate>
    ) -> [Figure] {
        let company = seats.reduce(into: [TileCoordinate: Int]()) { $0[$1.anchor, default: 0] += 1 }
        return seats.lazy.filter { view.x.contains($0.anchor.x) && view.y.contains($0.anchor.y) }
            .prefix(maxOnScreen)
            .map { seat in
                seat.onBench
                    ? sitter(at: seat, east: facingEast.contains(seat.anchor))
                    : figure(at: seat, of: company[seat.anchor] ?? 1, tick: reduceMotion ? 0 : tick)
            }
    }

    /// Side by side on the seat, looking the way the bench does: +x with `east`, else +y.
    static func sitter(at seat: Seat, east: Bool) -> Figure {
        // Alone, someone takes the end their tile says.
        let end = (seat.slot + seat.anchor.x + seat.anchor.y) % 2 == 0 ? -seatAside : seatAside
        let col = Double(seat.anchor.x) + (east ? -seatBack : end)
        let row = Double(seat.anchor.y) + (east ? end : -seatBack)
        return Figure(
            anchor: seat.anchor, slot: seat.slot, house: seat.house, col: col, row: row, walking: false,
            facing: SpriteAtlas.WalkerFacing(stepX: east ? 1 : 0, stepY: east ? 0 : 1), inFront: true, seated: true
        )
    }

    static func seatedSprite(look: SpriteAtlas.WalkerLook, east: Bool) -> String {
        "walker-sit\(look == .worker ? "" : "-\(look.rawValue)")-\(east ? "se" : "sw")-0"
    }

    /// Who stops where. `walkers` counts each house's strollers: a house sends one at most, and none
    /// when only one is out, so that a decorated street never looks emptier than a bare one. Each fountain
    /// and bench gets one before any gets a second.
    static func seats(in snapshot: WorldSnapshot, walkers: [EntityID: Int]) -> [Seat] {
        guard snapshot.camera.zoom >= PlazaCrowdPlanner.minZoom, let layer = snapshot.decorations else { return [] }
        let pieces = (layer.anchors(of: .fountain).map { (anchor: $0, onBench: false) }
            + layer.anchors(of: .bench).map { (anchor: $0, onBench: true) })
            .sorted { ($0.anchor.y, $0.anchor.x) < ($1.anchor.y, $1.anchor.x) }
        guard !pieces.isEmpty else { return [] }
        let houses = snapshot.housePopulations.compactMap { id, pop in
            snapshot.buildings[id].map { (id: id, anchor: $0.anchor, residents: pop.population) }
        }
        let waiting = pieces.map { piece in
            func distance(_ tile: TileCoordinate) -> Int {
                max(abs(tile.x - piece.anchor.x), abs(tile.y - piece.anchor.y))
            }
            let near = houses.filter { distance($0.anchor) <= reach }
            let residents = near.reduce(UInt32(0)) { $0 &+ $1.residents }
            let most = piece.onBench ? maxPerBench : maxPerFountain
            return (
                piece: piece, places: min(most, Int(residents / residentsPerFigure)),
                neighbours: near.sorted { (distance($0.anchor), $0.id.raw) < (distance($1.anchor), $1.id.raw) }.map(\.id)
            )
        }
        var free = Set(walkers.filter { $0.value > 1 }.keys)
        var seats: [Seat] = []
        for slot in 0 ..< maxPerFountain {
            for (piece, places, neighbours) in waiting where slot < places {
                guard let house = neighbours.first(where: free.contains) else { continue }
                free.remove(house)
                seats.append(Seat(anchor: piece.anchor, slot: slot, house: house, onBench: piece.onBench))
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
        // The decorations are drawn by now, so each bench in view says which way it faces.
        let facingEast = Set(decor.nodes.keys.lazy.filter { $0.picture.hasPrefix("decor-bench-e") }.map(\.anchor))
        let figures = range.map {
            DecorCrowdPlanner.figures(
                at: seats, tick: snapshot.tickCount, in: ($0.xRange, $0.yRange),
                reduceMotion: reduceMotion, facingEast: facingEast
            )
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
        let look = PlazaCrowdPlanner.look(center: figure.house, slot: figure.slot)
        let pose = PlazaPose(walking: figure.walking, facing: figure.facing, look: look, seated: figure.seated)
        let shown = decorFigures[key]
        let node = shown?.node ?? SKSpriteNode.walker()
        if shown == nil {
            node.position = target
            addChild(node)
        } else if node.position != target {
            node.glide(to: target)
        }
        if shown?.pose != pose { show(pose, on: node) }
        decorFigures[key] = (node, pose)
        // By the piece's own depth. At a fountain: behind its far rim, over its near one. On a bench:
        // over it, the nearer of two over the other.
        let footprint = (figure.seated ? DecorationKind.bench : .fountain).footprint
        let depth = Double(figure.anchor.x + figure.anchor.y) + Double(footprint.width + footprint.height) / 2
        let nearer = figure.seated && figure.col + figure.row > Double(figure.anchor.x + figure.anchor.y)
        node.zPosition = Self.depthZ(depth)
            + (figure.inFront ? Self.figureLift * (nearer ? 2 : 1) : -2 * Self.objectSink)
    }

    private func show(_ pose: PlazaPose, on node: SKSpriteNode) {
        guard pose.seated else { return Self.apply(pose, to: node) }
        node.removeAllActions()
        let east = pose.facing == SpriteAtlas.WalkerFacing(stepX: 1, stepY: 0)
        let texture = textureOrPlaceholder(named: DecorCrowdPlanner.seatedSprite(look: pose.look, east: east))
        node.texture = texture
        node.size = texture.size()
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
