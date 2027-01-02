import CityCore
import SpriteKit

/// One sprite of the decorations: a piece, or the paving under a road.
struct DecorSpec: Hashable {
    let anchor: TileCoordinate
    let kind: DecorationKind
    let picture: String

    /// Whether it rises from the ground far enough to stand in front of a light.
    var standsUp: Bool {
        kind != .paving && kind != .flowerBed
    }
}

/// Which pictures the pieces show: how they join, which way they face. Pure. Spec: `rendering-2_5d` /
/// Paving, hedges and beds join.
struct DecorPlanner {
    let layer: DecorationLayer?
    let roads: Set<TileCoordinate>
    let townCenter: Set<TileCoordinate>
    /// Pieces still under the finger, which join as placed ones will.
    var planned: (kind: DecorationKind, tiles: Set<TileCoordinate>) = (.paving, [])

    private var paving: Set<TileCoordinate> {
        let placed = layer?.pavedTiles ?? []
        return planned.kind == .paving ? placed.union(planned.tiles) : placed
    }

    /// Whether a `kind` stands on `tile`, or will when the finger lifts.
    private func stands(_ kind: DecorationKind, on tile: TileCoordinate) -> Bool {
        layer?.piece(at: tile)?.kind == kind || (planned.kind == kind && planned.tiles.contains(tile))
    }

    /// The paving's shape on `tile`: roads and the town center count as paving.
    func pavingMask(at tile: TileCoordinate) -> Int {
        let paving = paving
        return Self.mask(at: tile) { paving.contains($0) || roads.contains($0) || townCenter.contains($0) }
    }

    /// The sprites of the pieces whose anchor `shows`.
    func specs(where shows: (TileCoordinate) -> Bool) -> Set<DecorSpec> {
        guard let layer else { return [] }
        var specs: Set<DecorSpec> = []
        for kind in DecorationKind.allCases {
            for anchor in layer.anchors(of: kind) where shows(anchor) {
                specs.insert(DecorSpec(anchor: anchor, kind: kind, picture: picture(of: kind, at: anchor)))
            }
        }
        return specs.union(pavingUnderRoads(where: shows))
    }

    /// A road is half a tile wide, so one with paving at an edge lies on paving too. It joins the
    /// paving beside it, such roads among it, and ends in a kerb where the road runs on alone.
    private func pavingUnderRoads(where shows: (TileCoordinate) -> Bool) -> Set<DecorSpec> {
        let paving = paving
        guard !paving.isEmpty else { return [] }
        let underlaid = roads.filter { Self.mask(at: $0, joins: paving.contains) != 0 }
        return Set(underlaid.filter(shows).map { tile in
            let mask = Self.mask(at: tile) { paving.contains($0) || underlaid.contains($0) || townCenter.contains($0) }
            return DecorSpec(anchor: tile, kind: .paving, picture: "decor-paving-c\(mask)")
        })
    }

    func picture(of kind: DecorationKind, at tile: TileCoordinate) -> String {
        switch kind {
        case .paving: "decor-paving-c\(pavingMask(at: tile))"
        case .hedge: "decor-hedge-c\(Self.mask(at: tile) { stands(.hedge, on: $0) })"
        case .flowerBed: "decor-bed-c\(Self.mask(at: tile) { stands(.flowerBed, on: $0) })"
        case .tree: SpriteAtlas.variantAssetName(stem: "decor-tree", variant: SpriteAtlas.variantIndex(coord: tile, count: 3))
        case .bench: facesEast(tile) ? "decor-bench-e" : "decor-bench-s"
        case .lamp: "decor-lamp"
        case .statue: "decor-statue"
        case .fountain: "decor-fountain-operational-0"
        }
    }

    /// A bench has two pictures, towards +y and +x. It faces the road or paving beside it, and one
    /// behind it by sitting along it.
    private func facesEast(_ tile: TileCoordinate) -> Bool {
        let paving = paving
        let way = { (dx: Int, dy: Int) in
            let next = TileCoordinate(x: tile.x + dx, y: tile.y + dy)
            return roads.contains(next) || paving.contains(next)
        }
        if way(0, 1) { return false }
        if way(1, 0) { return true }
        return !way(0, -1) && way(-1, 0)
    }

    /// The edges of `tile` whose neighbour joins, counted like a road's arms.
    private static func mask(at tile: TileCoordinate, joins: (TileCoordinate) -> Bool) -> Int {
        RoadLinks.arms.reduce(0) { mask, arm in
            joins(TileCoordinate(x: tile.x + arm.dx, y: tile.y + arm.dy)) ? mask | arm.bit : mask
        }
    }
}

/// What the decoration sprites on screen were drawn from. A frame with the same keeps them: the layer
/// and the road tiles share their storage from frame to frame, so the check costs next to nothing.
struct DecorInputs: Equatable {
    let view: VisibleTiles?
    let layer: DecorationLayer?
    let roads: Set<TileCoordinate>
    let townCenter: Set<TileCoordinate>
    let winter: Bool
    let culture: Culture
}

struct DecorState {
    var nodes: [DecorSpec: SKSpriteNode] = [:]
    var shown: DecorInputs?
    /// The layer whose tiles the wild trees were last taken off.
    var clearedFor: DecorationLayer?
    /// How bright the lamps are.
    var glow: CGFloat = 0
}

extension IsoWorldScene {
    static let lampLightZ: CGFloat = 96
    private static let fountainFrames = 4
    private static let fountainFrameTime = 0.2

    /// Takes the wild trees off the tiles under a piece. The ground stays as it is.
    func clearUnderDecorations(_ snapshot: WorldSnapshot, rebuilt: Bool) {
        guard rebuilt || snapshot.decorations != decor.clearedFor else { return }
        decor.clearedFor = snapshot.decorations
        staleTerrain.formUnion(objectMap?.clear(snapshot.decorations?.coveredTiles ?? []) ?? [])
    }

    /// Brings the decoration sprites in line with the snapshot, and the lamps with the hour. Spec:
    /// `rendering-2_5d` / Many decorations stay in budget.
    func reconcileDecor(in view: VisibleTiles, with snapshot: WorldSnapshot) {
        let layer = snapshot.decorations
        if layer != nil { _ = roadLinks(for: snapshot) }
        let inputs = DecorInputs(
            view: layer == nil ? nil : view,
            layer: layer,
            roads: layer == nil ? [] : roadLinkCache.roads,
            townCenter: layer == nil ? [] : roadLinkCache.townCenter,
            winter: showsSnow,
            culture: snapshot.culture
        )
        if inputs != decor.shown {
            decor.shown = inputs
            if layer != nil || !decor.nodes.isEmpty { drawDecor(inputs) }
        }
        lightLamps(at: TimeOfDay(tick: snapshot.tickCount))
    }

    private func drawDecor(_ inputs: DecorInputs) {
        spriteReconcileCounts.decorPasses += 1
        let planner = DecorPlanner(layer: inputs.layer, roads: inputs.roads, townCenter: inputs.townCenter)
        let shows = { (tile: TileCoordinate) in inputs.view?.contains(tile) == true }
        let desired = Set(planner.specs(where: shows).map { spec in
            var picture = inCulture(spec.picture, inputs.culture)
            if inputs.winter, let winter = DecorArt.winterName(for: picture), hasSprite(winter) { picture = winter }
            return DecorSpec(anchor: spec.anchor, kind: spec.kind, picture: picture)
        })
        for (spec, node) in decor.nodes where !desired.contains(spec) {
            noteLightChange(node)
            node.removeFromParent()
            decor.nodes[spec] = nil
        }
        for spec in desired where decor.nodes[spec] == nil {
            let node = decorNode(for: spec, culture: inputs.culture)
            addChild(node)
            noteLightChange(node)
            decor.nodes[spec] = node
        }
    }

    /// A piece stands on its footprint as a building does; paving lies flat, just under the roads.
    private func decorNode(for spec: DecorSpec, culture: Culture) -> SKSpriteNode {
        let node = SKSpriteNode(texture: textureOrPlaceholder(named: spec.picture))
        node.userData = [Self.textureNameKey: spec.picture]
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        let width = CGFloat(spec.kind.footprint.width), height = CGFloat(spec.kind.footprint.height)
        let tile = IsoMath.screenPoint(forTile: spec.anchor)
        node.position = CGPoint(
            x: tile.x + (width - height) * IsoMath.tileWidth / 4,
            y: tile.y - IsoMath.tileHeight / 2 * (width + height - 1)
        )
        if spec.kind == .paving {
            node.zPosition = Self.flatGroundZ - 0.1
        } else {
            // Among the buildings and wild trees, as a tree of the forest would be.
            let depth = Double(spec.anchor.x + spec.anchor.y) + Double(width + height) / 2
            node.zPosition = Self.depthZ(depth) - Self.objectSink + CGFloat(spec.anchor.x % 3) * Self.objectColumnStep
        }
        if spec.kind == .lamp { node.addChild(lampLight(on: node, picture: inCulture(DecorArt.lampLight, culture))) }
        // A frozen fountain has no frames.
        if spec.kind == .fountain, spec.picture.hasSuffix("-operational-0") { runWater(on: node, from: spec.picture) }
        return node
    }

    /// The lamp's light, over the night shade.
    private func lampLight(on lamp: SKSpriteNode, picture: String) -> SKSpriteNode {
        let light = SKSpriteNode(texture: textureOrPlaceholder(named: picture))
        light.userData = [Self.textureNameKey: picture]
        // The middle of the pool is the middle of the lamp's tile.
        light.anchorPoint = CGPoint(x: 0.5, y: 40.0 / 96.0)
        light.position = CGPoint(x: 0, y: IsoMath.tileHeight / 2)
        light.zPosition = Self.lampLightZ - lamp.zPosition
        light.blendMode = .add
        light.alpha = decor.glow
        return light
    }

    /// The culture's picture, or the northern one where that art is missing.
    func inCulture(_ picture: String, _ culture: Culture) -> String {
        let own = DecorArt.picture(picture, in: culture)
        return hasSprite(own) ? own : picture
    }

    /// The names of the running water's frames, from that of the first.
    private static func waterFrames(from first: String) -> [String] {
        (0 ..< fountainFrames).map { "\(first.dropLast())\($0)" }
    }

    private func runWater(on fountain: SKSpriteNode, from first: String) {
        let frames = Self.waterFrames(from: first).map { textureOrPlaceholder(named: $0) }
        let water = SKAction.repeatForever(.animate(with: frames, timePerFrame: Self.fountainFrameTime))
        BuildingMotion.arm(water, on: fountain, state: buildingMotionState)
    }

    private func lightLamps(at time: TimeOfDay) {
        let glow = CGFloat(time.darkness / TimeOfDay.nightDarkness) * WindowLights.strength
        guard glow != decor.glow else { return }
        decor.glow = glow
        for (spec, node) in decor.nodes where spec.kind == .lamp {
            node.children.first?.alpha = glow
        }
    }

    /// Every picture the town's pieces show in summer, in view or not.
    func townDecorNames(in snapshot: WorldSnapshot) -> [String] {
        guard let layer = snapshot.decorations else { return [] }
        _ = roadLinks(for: snapshot)
        let planner = DecorPlanner(layer: layer, roads: roadLinkCache.roads, townCenter: roadLinkCache.townCenter)
        var names = Set(planner.specs { _ in true }.map { inCulture($0.picture, snapshot.culture) })
        if !layer.anchors(of: .lamp).isEmpty { names.insert(inCulture(DecorArt.lampLight, snapshot.culture)) }
        if !layer.anchors(of: .fountain).isEmpty {
            let first = inCulture(planner.picture(of: .fountain, at: TileCoordinate(x: 0, y: 0)), snapshot.culture)
            names.formUnion(Self.waterFrames(from: first))
        }
        return names.sorted()
    }
}
