import CityCore
import SpriteKit

/// Everything the building sprites on screen were drawn from: a snapshot field that
/// `SnapshotReconciler.buildingSprites` reads belongs here too. A frame with the same inputs keeps
/// the sprites; the snapshot shares most of these collections' storage with the world, so the check
/// is cheap while nothing changes.
struct BuildingSpriteInputs: Equatable {
    let xRange: ClosedRange<Int>
    let yRange: ClosedRange<Int>
    let buildings: [EntityID: Building]
    let occupiedTiles: [TileCoordinate: EntityID]
    let roadDisconnectedBuildings: Set<EntityID>
    /// Each house's tier: the sprite shows it, while the population counts change every tick.
    let houseTiers: [EntityID: HouseTier]
    /// The smoky houses, the one house modifier the sprite shows.
    let smokyHouses: Set<EntityID>
    let rivals: [RivalLook]
    /// Paving cobbles the roads beside it.
    let paving: Set<TileCoordinate>

    init(_ snapshot: WorldSnapshot, view: VisibleTiles) {
        xRange = view.xRange
        yRange = view.yRange
        buildings = snapshot.buildings
        occupiedTiles = snapshot.occupiedTiles
        roadDisconnectedBuildings = snapshot.roadDisconnectedBuildings
        houseTiers = snapshot.housePopulations.mapValues(\.tier)
        smokyHouses = Set(snapshot.houseModifiers.lazy.filter(\.value.smoky).map(\.key))
        rivals = snapshot.rivals.map(RivalLook.init)
        paving = snapshot.decorations?.pavedTiles ?? []
    }
}

/// How much work the sprite reconcile has done, so tests can pin it to the frames that change
/// something.
struct SpriteReconcileCounts: Equatable {
    var terrainPasses = 0
    var buildingPasses = 0
    var decorPasses = 0
    var tilesAdded = 0
    var tilesRemoved = 0
    /// Builds of the transition map and the backdrop, each a pass over every tile of the map.
    var groundRebuilds = 0
    /// Night lights checked against what stands in front of them, and those baked for it.
    var lightsChecked = 0
    var lightsBaked = 0
}

extension IsoWorldScene {
    /// Brings the terrain and building sprites in line with the snapshot. A frame with the same view,
    /// terrain and buildings as the last does nothing; a pan adds and removes only the tiles at the
    /// edges. Spec: `rendering-2_5d` / Snapshot-driven rendering.
    func reconcileSprites(with snapshot: WorldSnapshot) {
        guard let view = VisibleTiles(
            camera: snapshot.camera, viewSize: size, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight
        )
        else { return }
        reconcileTerrain(in: view, with: snapshot)
        reconcileBuildings(in: view, with: snapshot)
        reconcileDecor(in: view, with: snapshot)
    }

    private func reconcileTerrain(in view: VisibleTiles, with snapshot: WorldSnapshot) {
        let redrawAll = refreshTerrainMaps(for: snapshot)
        if redrawAll || view != shownTiles {
            fitGroundBackdrop(to: Culling.screenBounds(camera: snapshot.camera, viewSize: size))
        }
        guard redrawAll || view != shownTiles || !staleTerrain.isEmpty else { return }
        spriteReconcileCounts.terrainPasses += 1
        for coord in shownTiles?.tiles(notIn: view) ?? [] {
            removeTerrain(at: coord)
        }
        for coord in redrawAll ? view.tiles : view.tiles(notIn: shownTiles) {
            drawTerrain(at: coord, in: snapshot)
        }
        for coord in staleTerrain where !redrawAll && view.contains(coord) {
            drawTerrain(at: coord, in: snapshot)
        }
        shownTiles = view
        staleTerrain.removeAll()
    }

    /// Places the tile's terrain sprite, replacing the one there when it differs. Plain ground has no
    /// sprite of its own, as the ground backdrop draws it: such a tile places only its tree or rock.
    private func drawTerrain(at coord: TileCoordinate, in snapshot: WorldSnapshot) {
        guard groundBackdropMap?.covers(coord) != true || objectMap?.object(at: coord) != nil else {
            removeTerrain(at: coord)
            return
        }
        guard let spec = SnapshotReconciler.terrainSprite(at: coord, in: snapshot, transitions: transitionMap, objects: objectMap),
              spec != terrainSpecs[coord]
        else { return }
        removeTerrain(at: coord)
        place(spec)
        terrainSpecs[coord] = spec
        spriteReconcileCounts.tilesAdded += 1
        noteLightChange(objectNode(at: coord))
    }

    func removeTerrain(at coord: TileCoordinate) {
        noteLightChange(objectNode(at: coord))
        guard let spec = terrainSpecs.removeValue(forKey: coord) else { return }
        presentSprites.removeValue(forKey: spec)?.removeFromParent()
        spriteReconcileCounts.tilesRemoved += 1
    }

    private func reconcileBuildings(in view: VisibleTiles, with snapshot: WorldSnapshot) {
        let inputs = BuildingSpriteInputs(snapshot, view: view)
        guard inputs != shownBuildingInputs else { return }
        shownBuildingInputs = inputs
        spriteReconcileCounts.buildingPasses += 1
        let desired = SnapshotReconciler.buildingSprites(
            in: snapshot, xRange: view.xRange, yRange: view.yRange, roadLinks: roadLinks(for: snapshot)
        )
        for spec in buildingSpecs.subtracting(desired) {
            guard let node = presentSprites.removeValue(forKey: spec) else { continue }
            noteLightChange(node)
            node.removeFromParent()
            windowGlows.removeValue(forKey: spec)
            if buildingNodes[spec.coord] === node { buildingNodes.removeValue(forKey: spec.coord) }
        }
        for spec in desired.subtracting(buildingSpecs) {
            let node = placedNode(for: spec)
            addBuildingInDrawOrder(node)
            noteLightChange(node)
            presentSprites[spec] = node
            if let sprite = node as? SKSpriteNode { buildingNodes[spec.coord] = sprite }
        }
        buildingSpecs = desired
    }

    /// Nodes at equal depth draw in child order, and side-by-side buildings overlap where a wide sprite's
    /// shadow margin meets its neighbour. Buildings live in `buildingLayer`, whose children stay sorted by
    /// depth, then left to right, so the order holds however the buildings come on screen: in one pass,
    /// across pans, or one at a time as they change. A binary search finds each new building's place.
    private func addBuildingInDrawOrder(_ node: SKNode) {
        if buildingLayer.parent == nil { addChild(buildingLayer) }
        let siblings = buildingLayer.children
        let key = (node.zPosition, node.position.x)
        var low = 0, high = siblings.count
        while low < high {
            let mid = (low + high) / 2
            if (siblings[mid].zPosition, siblings[mid].position.x) <= key {
                low = mid + 1
            } else {
                high = mid
            }
        }
        buildingLayer.insertChild(node, at: low)
    }

    @discardableResult
    private func place(_ spec: SpriteSpec) -> SKNode {
        let node = placedNode(for: spec)
        addChild(node)
        presentSprites[spec] = node
        return node
    }
}

extension IsoWorldScene {
    /// The named texture, or the placeholder with the miss reported to `missLog`.
    func textureOrPlaceholder(named name: String) -> SKTexture {
        SpriteAtlas.textureOrPlaceholder(named: name, log: missLog)
    }
}
