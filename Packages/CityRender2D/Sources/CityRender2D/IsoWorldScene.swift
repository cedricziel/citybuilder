import CityCore
import CoreGraphics
import Foundation
import SpriteKit

/// Snapshot-driven SpriteKit scene. Holds no simulation state — every
/// frame it asks its `dataSource` for the current snapshot and reconciles
/// the scene tree against it (`reconcileSprites`).
public final class IsoWorldScene: SKScene {
    public var dataSource: IsoWorldDataSource?
    public var intentSink: ((Intent) -> Void)?

    /// Every terrain and building sprite in the scene tree, by spec.
    var presentSprites: [SpriteSpec: SKNode] = [:]
    /// City life (`add-city-life`): night shade and strolling residents.
    let nightOverlay = SKSpriteNode()
    /// Stroller nodes with the facing and walk state they show, so a node changes only on a turn or a pause.
    var strollerNodes: [StrollerKey: StrollerVisual] = [:]
    var strollerPlan = StrollerPlanCache()
    /// The window glows made so far, by building sprite.
    var windowGlows: [SpriteSpec: WindowGlow] = [:]
    /// Season whose terrain tint is on screen. Spec: `rendering-2_5d` /
    /// Terrain shows the season.
    var appliedSeason: Season = .spring
    /// Culture whose building looks are on screen. Spec: `rendering-2_5d`
    /// / Buildings render in the world's culture.
    public var culture: Culture = .northernEuropean
    /// Age whose house looks are on screen. Spec: `rendering-2_5d` /
    /// Houses render in the world's age.
    public var age: Age = .medieval
    /// Whether the atlas holds a sprite. Optional looks (culture and
    /// seasonal variants) check it before falling back; tests replace it
    /// because SwiftPM test bundles carry no atlases.
    var hasSprite: (String) -> Bool = SpriteAtlas.holds

    /// The town's art still to be decoded; tests replace the loader.
    var townPreparation: SpritePreparation?
    var spriteLoader: any SpriteLoading = SpriteAtlasCache.shared

    /// Looks per house the atlas holds. Tests raise it, for the richer set that has three.
    var houseLooks = IsoWorldScene.shippedHouseLooks
    /// Where the scene reports a missing sprite, variant or plain; tests give a scene its own log.
    var missLog = SpriteAtlas.missLog {
        didSet { shipLayer.missLog = missLog }
    }

    /// Terrain transitions for the current map, rebuilt only when the terrain grid changes.
    private(set) var transitionMap: TerrainTransitionMap?
    /// What stands on each tile (trees), rebuilt only when terrain or occupancy changes.
    private(set) var objectMap: TerrainObjectMap?
    /// Road links, worked out again only when a building is placed or removed.
    private(set) var roadLinkCache = RoadLinkCache()
    /// The terrain sprite on screen per tile, and the view those tiles fill.
    var terrainSpecs: [TileCoordinate: SpriteSpec] = [:]
    /// Plain grass, beach and water, drawn by one backdrop sprite rather than a sprite per tile, and
    /// the looks it shows.
    var groundBackdropNode: SKSpriteNode?
    var groundBackdropMap: GroundBackdropMap?
    /// The backdrop's animation clock: it advances only while motion runs.
    var groundClock: TimeInterval = 0
    var groundClockSeen: TimeInterval?
    /// The backdrop's look strips; tests give a scene its own.
    var lookStrips = GroundLookStrips.shared
    /// Since when the looks on screen have shown, and the season whose successor was asked for.
    var groundLooksSettling: TimeInterval?
    var groundLooksPreparedAfter: Season?
    var shownTiles: VisibleTiles?
    /// Tiles whose terrain sprite the next reconcile works out again: their object changed, or a
    /// season change dropped their node.
    var staleTerrain: Set<TileCoordinate> = []
    /// The building sprites on screen and what they were drawn from.
    var buildingSpecs: Set<SpriteSpec> = []
    var shownBuildingInputs: BuildingSpriteInputs?
    var spriteReconcileCounts = SpriteReconcileCounts()
    /// The ground macro field, built again only when terrain, occupancy or the season's look changes.
    var groundMacroCache = GroundMacroCache()
    /// The macro field building off the main thread, if any, and the latest request waiting for it.
    var groundMacroBuild: Task<Void, Never>?
    var groundMacroPending: GroundMacroInputs?
    /// What the macro field on screen was built from.
    var groundMacroShown: GroundMacroInputs?
    /// Carrier nodes keyed by carrier id. Spec: `rendering-2_5d` /
    /// Carriers glide and show their load.
    var carrierVisuals: [EntityID: CarrierVisual] = [:]
    var lastCarrierTick: UInt64?
    /// The last simulation tick seen and when it arrived; carriers and strollers stand still once
    /// ticks stop (`simulationIsStill`).
    var tickSeen: UInt64?
    var tickSeenAt: TimeInterval = 0
    private let cameraNode = SKCameraNode()

    /// Ghost preview node shown at the hovered tile when a build tool is
    /// armed. The scene polls `ghostProvider` on every update; the
    /// controller (GameSession) returns the current ghost state.
    private(set) var ghostNode: SKSpriteNode?
    public var ghostProvider: (() -> GhostState?)?
    /// Tile the inspector has selected; a selected signature building
    /// shows its range rings.
    public var selectionProvider: (() -> TileCoordinate?)?
    /// Whether the Inspect tool is the armed one. Only then does a tap on a status icon select its
    /// building; under Demolish or a place tool the tap goes to the tile underneath.
    public var inspectingProvider: (() -> Bool)?
    /// Whether the Demolish tool is the armed one, so a tap on a roof over empty ground demolishes.
    public var demolishingProvider: (() -> Bool)?
    /// Range rings and highlights, keyed by the source they show.
    let signatureRingLayer = SKNode()
    var signatureRingSource: SignatureRingSource?
    /// What the ghost or the selected building reaches, polled every
    /// frame. Spec: `rendering-2_5d` / Areas of effect while placing and
    /// selecting.
    public var areaOfEffectProvider: (() -> AreaOfEffect?)?
    /// The area's outline and tints, and the area they show.
    let areaLayer = SKNode()
    var shownArea: AreaOfEffect?
    /// The terrain pass the area's trees and rock were last brightened after.
    var areaBrightenedAfterPass: Int?
    /// The route to draw, polled every frame. Spec: `rendering-2_5d` /
    /// Route overlay from the session.
    public var routeOverlayProvider: (() -> RouteOverlay?)?
    let routeLayer = RouteLayerNode()
    /// The road a building lacks, polled every frame. Spec: `rendering-2_5d`
    /// / The missing road is drawn.
    public var roadGapProvider: (() -> RoadGap?)?
    let roadGapLayer = RoadGapLayerNode()
    let shipLayer = ShipLayerNode()
    /// Chimney smoke and steam. Spec: `rendering-2_5d` / Chimneys smoke.
    let ambientLayer = AmbientLayerNode()
    var lastAmbientPass: AmbientPass?
    var smokeSources: [SmokeSource] = []
    /// Every building sprite, its children sorted by depth and then left to right, at z 0 so each
    /// building's global depth stays its own `zPosition`.
    let buildingLayer = SKNode()
    /// Building sprites on screen by anchor tile, kept with `presentSprites`.
    var buildingNodes: [TileCoordinate: SKSpriteNode] = [:]
    /// Sheep, cows and hens. Spec: `rendering-2_5d` / Animals graze by the
    /// farms, Hens peck by the houses.
    var animalNodes: [AnimalKey: (node: SKSpriteNode, pose: AnimalPose)] = [:]
    var lastAnimalPass: AnimalPass?
    /// The animals' and workers' clock while Reduce Motion holds them still.
    var animalFrozenClock: UInt64?
    /// Woodcutters and miners by site. Spec: `rendering-2_5d` / Workers
    /// walk out from the gather sites.
    var gatherNodes: [EntityID: (node: SKSpriteNode, pose: GatherPose)] = [:]
    var lastGatherPass: AnimalPass?
    /// Each gather site's current trip, kept from tick to tick so its worker
    /// never jumps when the catchment changes.
    var gatherTrips: [EntityID: GatherWorkerPlanner.Trip] = [:]
    /// Each animal's round, kept from tick to tick so it never jumps when
    /// its pasture or yard is built on.
    var animalTours: [AnimalKey: AnimalPlanner.Tour] = [:]
    /// Flocks and gulls. Spec: `rendering-2_5d` / Birds cross the sky.
    let birdLayer = BirdLayerNode()
    /// Fish jumping near the coast. Spec: `rendering-2_5d` / Fish jump near the coast.
    let fishLayer = FishLayerNode()
    /// Sawdust at the working sawmills. Spec: `rendering-2_5d` / Sawdust puffs at the sawmills.
    let sawdustLayer = SawdustLayerNode()
    /// The lights texture per first-choice name, or nil when the atlas has
    /// none. Spec: `rendering-2_5d` / Lit windows follow the lights art.
    var lightsNames: [String: String?] = [:]
    /// Hearth glows on screen, by building. Spec: `rendering-2_5d` / Fire
    /// trades glow at night.
    var fireGlows: [EntityID: SKNode] = [:]
    /// What keeps the night lights behind what stands in front of them.
    var nightLights = NightLightState()
    /// Status icons on screen, by building. Spec: `rendering-2_5d` / Buildings show a status icon
    /// while something is wrong.
    var statusIcons: [EntityID: SKSpriteNode] = [:]
    /// Residents on the town center plazas. Spec: `rendering-2_5d`
    /// / Residents gather on the plaza.
    var plazaNodes: [PlazaFigureKey: (node: SKSpriteNode, pose: PlazaPose)] = [:]
    var lastPlazaPass: PlazaPass?
    /// Halves ambient motion when on. `IsoWorldView` sets it from the
    /// Reduce Motion accessibility setting.
    public var reduceMotion = false {
        didSet { if reduceMotion != oldValue { restyleFires() } }
    }

    /// Whether the tree clumps sway, hold or stand still. Spec:
    /// `rendering-2_5d` / Trees sway in the wind.
    var treeSwayState: TreeSway.State = .running
    var buildingMotionState: BuildingMotion.State = .running
    var highlightedSignatureTargets: [EntityID] {
        signatureRingSource?.affected ?? []
    }

    public struct GhostState {
        public let kind: BuildingKind
        public let tile: TileCoordinate
        public let valid: Bool
        public init(kind: BuildingKind, tile: TileCoordinate, valid: Bool) {
            self.kind = kind; self.tile = tile; self.valid = valid
        }
    }

    /// Where the drag under way last reported the pointer; nil while nothing drags.
    var lastDragPoint: CGPoint?
    #if canImport(AppKit) && !canImport(UIKit)
    /// Where the mouse button went down, until a drag from there has started.
    var mouseDownPoint: CGPoint?
    #endif
    /// The finger that may still tap or drag; nil once a second finger or a cancel voids it.
    var touchStroke: TouchStroke?

    /// Tells the audio layer what is on screen, so sounds are heard by their
    /// place there. Per spec `rendering-2_5d` "Camera listener callback":
    /// called at once when the view changed, at most ten times a second, and
    /// once a second while it rests, so a listener shared with another map
    /// cannot stay wrong. App shells set this to `audio.setCameraView`.
    public var cameraListener: ((CameraView) -> Void)? {
        didSet {
            lastView = nil
            lastListenerPushAt = -.infinity
        }
    }

    /// False for a map that is only a picture, so it leaves the listener to the game's map.
    public var reportsCamera = true

    /// The view last pushed.
    private var lastView: CameraView?

    /// Last wall-clock time (in SpriteKit's `update` clock) the listener
    /// callback fired. `-Double.infinity` means it has never fired, so the
    /// first tick after `cameraListener` is set produces an immediate push.
    private var lastListenerPushAt: TimeInterval = -.infinity

    /// Throttle interval for the listener push, in seconds.
    public static let listenerPushInterval: TimeInterval = 0.1

    /// How often a resting view is pushed again, in seconds.
    public static let listenerRepeatInterval: TimeInterval = 1

    override public func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.05, green: 0.08, blue: 0.12, alpha: 1)
        scaleMode = .resizeFill
        addChild(cameraNode)
        camera = cameraNode
        installNightOverlay()
        nightLights.warmUp = Task.detached(priority: .utility) { NightLightState.warmUp() }
        #if os(iOS)
        // Without it a second finger never reaches the scene, and the first one still taps.
        view.isMultipleTouchEnabled = true
        installLongPressRecognizer(on: view)
        #elseif canImport(AppKit)
        // mouseMoved only fires when the host window allows it; opt in here
        // so hover-driven ghost preview works on macOS.
        view.window?.acceptsMouseMovedEvents = true
        let trackingArea = NSTrackingArea(
            rect: view.bounds,
            options: [.activeInKeyWindow, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
            owner: view,
            userInfo: nil
        )
        view.addTrackingArea(trackingArea)
        #endif
    }

    #if os(iOS)
    override public func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let view else { return }
        let isOnlyTouch = (event?.touches(for: view)?.count ?? touches.count) == 1
        for touch in touches {
            touchBegan(ObjectIdentifier(touch), at: touch.location(in: self), inView: touch.location(in: view), isOnlyTouch: isOnlyTouch)
        }
    }

    override public func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent?) {
        for touch in touches {
            touchMoved(ObjectIdentifier(touch), at: touch.location(in: self), inView: touch.location(in: view))
        }
    }

    override public func touchesEnded(_ touches: Set<UITouch>, with _: UIEvent?) {
        for touch in touches {
            touchEnded(ObjectIdentifier(touch), at: touch.location(in: self), inView: touch.location(in: view))
        }
    }

    override public func touchesCancelled(_ touches: Set<UITouch>, with _: UIEvent?) {
        for touch in touches {
            touchCancelled(ObjectIdentifier(touch))
        }
    }

    #elseif canImport(AppKit)
    override public func mouseDown(with event: NSEvent) {
        mouseDownPoint = event.location(in: self)
    }

    override public func mouseUp(with event: NSEvent) {
        mouseDownPoint = nil
        handlePointerReleased(at: event.location(in: self))
    }

    override public func mouseDragged(with event: NSEvent) {
        // A fast drag first reports away from where the button went down.
        if let mouseDownPoint { handlePointerMoved(to: mouseDownPoint) }
        mouseDownPoint = nil
        handlePointerMoved(to: event.location(in: self))
    }

    override public func mouseMoved(with event: NSEvent) {
        let location = event.location(in: self)
        dispatchHover(at: location)
    }

    override public func mouseExited(with _: NSEvent) {
        intentSink?(.hoverTile(nil))
    }
    #endif

    /// Runs once, when a frame showing the map has been drawn: on the `update` after the one
    /// that built it, because SpriteKit draws between the two.
    public var onFirstFrameDrawn: (() -> Void)?
    private var hasBuiltMap = false

    /// Holds the view still while something covers the map, its last frame on screen. The scene
    /// pauses its own view, from `update`: so the map is drawn before it stops, and stops again
    /// when SpriteKit resumes a view as the app returns. Not `SpriteView(isPaused:)`: a later
    /// change reaches SwiftUI's view but stays deferred, and the map runs on.
    public var isCovered = false {
        didSet { if !isCovered { view?.isPaused = false } }
    }

    override public func update(_ currentTime: TimeInterval) {
        if hasBuiltMap, let report = onFirstFrameDrawn {
            onFirstFrameDrawn = nil
            report()
        }
        if isCovered, hasBuiltMap {
            view?.isPaused = true
            return
        }
        guard let snapshot = dataSource?.currentSnapshot() else { return }
        applyCamera(snapshot.camera)
        applySeason(snapshot.date.season)
        reconcileGround(with: snapshot)
        applyLook(culture: snapshot.culture, age: snapshot.age)
        // Before the reconcile, so it starts on the update after the one that drew the map.
        prepareTownArt(with: snapshot)
        applyTimeOfDay(TimeOfDay(tick: snapshot.tickCount))
        reconcileSprites(with: snapshot)
        updateWindowGlow(with: snapshot)
        noteTick(snapshot.tickCount, now: currentTime)
        updateTreeSway(zoom: snapshot.camera.zoom, now: currentTime)
        updateBuildingMotion(now: currentTime)
        updateGroundMotion(now: currentTime)
        prepareNextGroundLooks(now: currentTime)
        reconcileCarriers(with: snapshot, now: currentTime)
        reconcileRoutes(with: snapshot)
        reconcileRoadGap()
        reconcileShips(with: snapshot)
        reconcileStrollers(with: snapshot, now: currentTime)
        reconcilePlazaCrowd(with: snapshot, now: currentTime)
        reconcileAmbient(with: snapshot)
        reconcileFireGlow(with: snapshot)
        coverNightLights(darkness: TimeOfDay(tick: snapshot.tickCount).darkness)
        reconcileStatusIcons(with: snapshot)
        reconcileBirds(with: snapshot, now: currentTime)
        reconcileWaterAndMills(with: snapshot, now: currentTime)
        reconcileAnimals(with: snapshot, now: currentTime)
        reconcileGatherWorkers(with: snapshot, now: currentTime)
        reconcileGhost(with: snapshot)
        reconcileSignatureRings(with: snapshot)
        reconcileAreaOfEffect(with: snapshot)
        pushListenerIfDue(currentTime: currentTime, camera: snapshot.camera)
        hasBuiltMap = true
    }

    override public func didEvaluateActions() {
        sortCarriers()
    }

    private func pushListenerIfDue(currentTime: TimeInterval, camera: Camera) {
        // Skip all bookkeeping when no consumer is attached —
        // headless renderers and tests pay nothing for this path.
        guard reportsCamera, let listener = cameraListener else { return }
        let elapsed = currentTime - lastListenerPushAt
        guard elapsed >= Self.listenerPushInterval else { return }
        let view = CameraView(camera: camera, width: size.width, height: size.height)
        guard view != lastView || elapsed >= Self.listenerRepeatInterval else { return }
        lastListenerPushAt = currentTime
        lastView = view
        listener(view)
    }

    private func reconcileGhost(with snapshot: WorldSnapshot) {
        guard let ghost = ghostProvider?() else {
            ghostNode?.removeFromParent()
            ghostNode = nil
            return
        }
        // A shore building has no facing-free sprite: show the facing it would get there.
        let shore = ShoreOrientationMath.ghostTextureName(kind: ghost.kind, anchor: ghost.tile, terrain: snapshot.terrain(at:))
        let texture = shore.map(textureOrPlaceholder(named:))
            ?? SpriteAtlas.buildingTextureOrPlaceholder(for: ghost.kind, coord: ghost.tile)
        let node = ghostNode ?? SKSpriteNode(texture: texture)
        node.texture = texture
        // Sprites differ in size (a wide cell fits a long shadow), so the ghost takes each texture's own.
        node.size = texture.size()
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        let halfH = IsoMath.tileHeight / 2
        let footprint = BuildingCatalog.spec(for: ghost.kind).footprint
        let footprintH = CGFloat(footprint.height)
        let footprintW = CGFloat(footprint.width)
        let tileScreen = IsoMath.screenPoint(forTile: ghost.tile)
        node.position = CGPoint(
            x: tileScreen.x + (footprintW - footprintH) * IsoMath.tileWidth / 4,
            y: tileScreen.y - halfH * (footprintW + footprintH - 1)
        )
        node.zPosition = 1000 // always on top
        node.alpha = 0.5
        node.color = ghost.valid
            ? SKColor(red: 0.4, green: 1.0, blue: 0.4, alpha: 1)
            : SKColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1)
        node.colorBlendFactor = 0.55
        if ghostNode == nil {
            ghostNode = node
            addChild(node)
        }
    }

    private func applyCamera(_ stateCamera: Camera) {
        let center = IsoMath.screenPoint(
            forTileFractionalX: stateCamera.centerX,
            fractionalY: stateCamera.centerY
        )
        cameraNode.position = center
        let scale = CGFloat(1.0 / stateCamera.zoom)
        cameraNode.setScale(scale)
    }

    /// Rebuilds every sprite when culture or age changes, so houses
    /// restyle in place.
    private func applyLook(culture newCulture: Culture, age newAge: Age) {
        guard newCulture != culture || newAge != age else { return }
        culture = newCulture
        age = newAge
        for node in presentSprites.values {
            node.removeFromParent()
        }
        presentSprites.removeAll()
        buildingNodes.removeAll()
        windowGlows.removeAll()
        terrainSpecs.removeAll()
        shownTiles = nil
        buildingSpecs.removeAll()
        shownBuildingInputs = nil
    }

    /// Brings the terrain caches and the ground backdrop in line with the snapshot. Returns true when
    /// the grid changed, so any tile may look different; tiles whose object alone changed join
    /// `staleTerrain`.
    func refreshTerrainMaps(for snapshot: WorldSnapshot) -> Bool {
        let (width, height, grid) = (snapshot.mapWidth, snapshot.mapHeight, snapshot.terrainGrid)
        var gridChanged = false
        // Transitions and backdrop follow blend classes alone, which trees leave as they are.
        if transitionMap?.adopt(width: width, height: height, grid: grid) != true {
            let transitions = TerrainTransitionMap(width: width, height: height, grid: grid)
            transitionMap = transitions
            showGroundBackdrop(GroundBackdropMap(width: width, height: height, grid: grid, transitions: transitions))
            spriteReconcileCounts.groundRebuilds += 1
            gridChanged = true
        }
        if objectMap?.matches(width: width, height: height, grid: grid) == true {
            staleTerrain.formUnion(objectMap?.update(occupancy: snapshot.occupiedTiles) ?? [])
        } else {
            objectMap = TerrainObjectMap(width: width, height: height, grid: grid, occupancy: snapshot.occupiedTiles)
            gridChanged = true
        }
        return gridChanged
    }

    /// Each operational road's link to its neighbours, from the cache.
    func roadLinks(for snapshot: WorldSnapshot) -> [TileCoordinate: RoadLink] {
        roadLinkCache.links(for: snapshot)
    }

    /// Drops present vegetation nodes, and the grass edges that blend them, on a
    /// season change so the next reconcile rebuilds them with the season's sprites.
    /// Seasons with the same look (spring and summer) redraw nothing.
    private func applySeason(_ season: Season) {
        guard season != appliedSeason else { return }
        let changesLook = Self.seasonalTerrain.contains {
            Self.seasonalTerrainName(kind: $0, season: season) != Self.seasonalTerrainName(kind: $0, season: appliedSeason)
        }
        appliedSeason = season
        guard changesLook else { return }
        refreshGroundBackdropLooks()
        for (coord, spec) in terrainSpecs {
            guard case let .terrain(kind, transition, object) = spec.kind,
                  Self.seasonalTerrain.contains(kind) || transition?.upper == .grass || object != nil
            else { continue }
            removeTerrain(at: coord)
            staleTerrain.insert(coord)
        }
    }
}

@MainActor
public protocol IsoWorldDataSource: AnyObject {
    func currentSnapshot() -> WorldSnapshot?
}
