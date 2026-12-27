import CityCore
import Foundation
import QuartzCore
import SwiftUI

/// Owns the live World and exposes snapshots + HUD bindings to the views.
/// Marked @Observable so SwiftUI rebinds when the HUD numbers move.
/// MainActor-isolated because the timer-driven `advance()` mutates state
/// that SwiftUI reads on the main thread.
@MainActor
@Observable
public final class GameSession {
    /// Every assignment drops the snapshot taken of it; `updateCamera` keeps it for a camera move.
    public var world: World {
        didSet { takenSnapshot = nil }
    }

    @ObservationIgnored var takenSnapshot: WorldSnapshot?
    /// Snapshots taken of the world, which tests count.
    @ObservationIgnored private(set) var snapshotsTaken = 0
    /// What the last tick cost, for the performance reading.
    @ObservationIgnored var lastTickNanos: UInt64?
    /// `instanceID` tells views apart and is never reused. `gameID` names the save: new until a save is opened.
    public let instanceID = UUID()
    public internal(set) var gameID = UUID()
    /// A game that is never saved, as the test town is.
    public internal(set) var isScratch = false

    public let hud: HUDViewModel
    /// Optional sink for the `WorldEvent` stream. When non-nil, the events
    /// of each timer firing's ticks are forwarded after the snapshot is applied.
    /// Per spec `audio-playback` "AudioCoordinator consumes per-tick events".
    public var audioEventConsumer: AudioEventConsumer?
    /// Haptic feedback for placements, refusals and event warnings. The
    /// phone buzzes; other platforms and tests swap it.
    @ObservationIgnored public var haptics: any HapticPlaying = GameSession.platformHaptics()
    /// Optional sink for the `WorldSnapshot` after a timer firing's ticks.
    /// When non-nil, the session pushes it to the audio layer before the
    /// matching events, so the coordinator can resolve entity positions
    /// for spatial playback. Per spec `audio-playback` "Cue dispatched
    /// with optional position".
    public var audioSnapshotConsumer: AudioSnapshotConsumer?
    /// Called once when the player leaves this game, so the audio layer
    /// can silence the game's loops. Spec: `audio-playback` / A session's
    /// loops end with it.
    public var onEnd: (@MainActor () -> Void)?
    /// Told on every timer firing whether the game stands still.
    public var audioPauseConsumer: (@MainActor (Bool) -> Void)?
    /// Hard pause: no tick, snapshot or events. Music and nature play on. Spec: `add-game-pause-menu` / `pause-menu`
    /// Requirement: Paused session does not tick the world.
    public var isPaused: Bool = false {
        // On resume the next tick refreshes it, once the queued undo has run.
        didSet {
            guard isPaused else { return }
            refreshUndoPill()
            // The pause menu takes the market's place.
            closeMarket()
        }
    }

    var undoPill: UndoPill?
    @ObservationIgnored var undoClock = UndoClock()

    /// Autosave hooks (`GameSession+Autosave.swift`); the shell owns the clock.
    public var onPlayStep: (@MainActor () -> Void)?
    public var onSeasonChange: (@MainActor () -> Void)?
    public var lastAutosave: Date?
    var autosaveFailureAnnounced: Date?

    /// Ticks per timer firing. Session state, never saved.
    public var speed: GameSpeed = .normal
    /// Route mode's view-model; non-nil while the player authors a route.
    public var routeAuthoring: RouteAuthoringViewModel? {
        didSet { closeMarketIfCovered() }
    }

    /// The route list; its selection drives the map's route overlay.
    public let routeList = RouteListViewModel()
    /// The minimap's terrain image and markers. Spec: `platform-shells` / Minimap.
    public let minimap = MinimapModel()
    /// A minimap tap's camera move in progress; a pan stops it.
    public internal(set) var cameraGlide: CameraGlide?
    /// The order to bring a good home and its banner (`GameSession+HomeRoutes.swift`).
    var homeRoutes = HomeRouteState()
    @ObservationIgnored let homeCallouts = HomeCalloutCache()
    @ObservationIgnored var shipFollow: ShipFollow?
    /// The Apple TV map overview while it is open.
    public internal(set) var overview: MapOverview?

    public init(
        world: World = World.newGame(),
        audioEventConsumer: AudioEventConsumer? = nil,
        audioSnapshotConsumer: AudioSnapshotConsumer? = nil
    ) {
        self.world = world
        self.hud = HUDViewModel(money: 0, population: 0)
        self.audioEventConsumer = audioEventConsumer
        self.audioSnapshotConsumer = audioSnapshotConsumer
        routeList.commandSink = { [weak self] in self?.enqueue($0) }
        // The deficit hint holds the first step, so the status bar fills now.
        hud.apply(snapshot)
        minimap.apply(snapshot)
        minimap.camera = world.camera
        // A save in the red emits no warning on load (`deficit-hint` D2).
        if world.economy.balance < 0, !world.economy.gameOver {
            showDeficitHint()
        }
        isFirstStepsHidden = firstStepsFlags.flag(forKey: Self.firstStepsHiddenKey)
        openFirstSteps()
        self.tickTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
            // The run loop keeps the timer, so it outlives a game that never closed.
            guard let self else { return timer.invalidate() }
            // Already on the main run loop. A queued firing could still tick a game that just closed.
            MainActor.assumeIsolated { self.timerFired() }
        }
    }

    private(set) var tickTimer: Timer?

    /// The world's snapshot, taken once per change and shared by everyone who asks.
    var snapshot: WorldSnapshot {
        // Read even when the snapshot is at hand, so an observing view hears of the next change.
        let world = world
        if let takenSnapshot { return takenSnapshot }
        let snapshot = world.snapshot()
        takenSnapshot = snapshot
        snapshotsTaken += 1
        return snapshot
    }

    /// What the renderer draws this frame, after the minimap's glide and camera follow moved on.
    func frameSnapshot(at now: TimeInterval) -> WorldSnapshot {
        frameWillRender(now: now)
        return snapshot
    }

    /// The banner on screen and the tick it hides at.
    var bannerState: ShownBanner?
    /// Banners waiting their turn, urgent ones ("Fire!") first.
    var bannerQueue: [QueuedBanner] = []
    /// The fires the event chip has moved the view to, so that each tap goes to another.
    @ObservationIgnored var chipFiresShown: Set<EntityID> = []
    /// True while a tick's events queue their banners, so the slot goes to
    /// the most urgent of them, not the first.
    var isQueueingTickBanners = false
    /// True once this session showed the deficit hint (`deficit-hint` D2).
    var hasShownDeficitHint = false
    /// The deficit hint while it shows; the simulation waits for the
    /// player to dismiss it (`deficit-hint` D1).
    public internal(set) var deficitHint: SessionBanner? {
        didSet { closeMarketIfCovered() }
    }

    /// Says the town was read from its backup, while the game waits for the
    /// player to read it. It shows before the deficit hint.
    public internal(set) var backupCard: SessionBanner? {
        didSet { closeMarketIfCovered() }
    }

    /// Says play went on in a copy of the town (`GameSession+KeptTwice.swift`).
    var keptNotice: KeptNotice?
    /// Copies whose banner showed for its full time here.
    var readKeptCopies: Set<UUID> = []
    /// Every first step was met in this session.
    var isFirstStepsDone = false
    /// The player hid the guide: the device setting, or a launch flag for this session.
    var isFirstStepsHidden = false
    /// A step was open in this session, so meeting the last is news.
    var hasOpenFirstSteps = false
    @ObservationIgnored var firstStepsFlags: any FlagStoring = UserDefaults.standard {
        didSet {
            isFirstStepsHidden = firstStepsFlags.flag(forKey: Self.firstStepsHiddenKey)
            refreshFirstSteps()
        }
    }

    /// Goods the idle-good hint has named this session.
    var hintedIdleGoods: Set<Good> = []
    /// The session came from a new game, so its first screen may offer the pinch hint once.
    public internal(set) var offersPinchHint = false
    /// Problems the building-problem hint has named this session, by their text.
    var hintedProblems: Set<String> = []
    /// The distant-house market hint has shown this session.
    var hintedDistantHouses = false
    /// What each building with a status icon is waiting on and since which tick, so a problem that
    /// the next tap would fix stays unnamed.
    var problemsSeen: [EntityID: (text: String, since: UInt64)] = [:]
    /// First steps met so far this session; a met step stays met.
    var firstStepsMet: Set<FirstStepsGuide.Step> = []
    /// The first-hour guide while it shows, refreshed after each timer firing's ticks.
    var firstStepsGuide: FirstStepsGuide?
    /// The next goal of a town that knows the basics (`NextGoalGuide.swift`).
    var nextGoalGuide: NextGoalGuide?
    @ObservationIgnored var nextGoalMemory = NextGoalMemory()
    public var isWinSheetPresented = false {
        didSet { closeMarketIfCovered() }
    }

    /// The chapter this game plays, its card, its progress record and the
    /// title screen's card actions (`GameSession+Chapter.swift`).
    public var chapter: Chapter?
    public internal(set) var chapterCard: ChapterCard? {
        didSet { closeMarketIfCovered() }
    }

    public var campaignProgress: CampaignProgressModel?
    public var onChapterAction: (@MainActor (ChapterAction) -> Void)?
    /// The Statistics sheet is open. Session state, never saved.
    public var isStatisticsPresented = false
    /// "Ships & islands" is open. Session state, never saved.
    public var isRoutesPresented = false {
        didSet { refreshShipsList() }
    }

    /// What the open list shows (`GameSession+ShipsList.swift`).
    var shipsList: ShipsList?
    /// One of the game screen's sheets covers it, so a note or banner would not be read.
    var isUnderSheet = false {
        didSet {
            if isUnderSheet != oldValue { holdOrShowBanners() }
        }
    }

    /// The same for a sheet a panel presents itself: the orders board and a route stop's goods.
    var isUnderPanelSheet = false {
        didSet {
            if isUnderPanelSheet != oldValue { holdOrShowBanners() }
        }
    }

    /// The title still covers the game (`GameSession+Reveal.swift`).
    var isUnderTitle = false
    public var onReveal: (() -> Void)?

    /// The sailing steps' card (`GameSession+SailingSteps.swift`).
    var sailing = SailingState()
    /// The sailing notes (`GameSession+SailingNotes.swift`).
    var notes = SailingNotes()
    /// The route the ships list scrolls to when it opens.
    var routeToReveal: RouteID?
    /// The order board is open. Session state, never saved.
    public var isOrdersPresented = false {
        didSet {
            guard isOrdersPresented != oldValue else { return }
            boardPlaces = isOrdersPresented ? BoardPlaces(world: world) : nil
        }
    }

    /// Where the open board's cards stand; nil while it is closed.
    var boardPlaces: BoardPlaces?
    /// Where the board and the inspector callout cannot share the screen
    /// (a compact width), opening one closes the other. The root view sets
    /// it from the layout. Spec: `platform-shells` / Order board layout.
    public var ordersReplaceInspector = false
    /// The Statistics sheet's open tab, kept between openings.
    public var statisticsTab: StatisticsModel.Tab = .goods

    /// The build tool currently armed for placement / demolition. When `.inspect`,
    /// taps select the tile for the inspector. When `.place` or `.demolish`,
    /// taps enqueue the corresponding command and leave the tool armed so the
    /// player can place a run of roads or houses in a row without re-arming.
    public var selectedTool: BuildTool = .inspect {
        didSet {
            isPaintingRoad = false
            // A ghost belongs to the tool it was started with.
            pendingPlacement = nil
            pendingRoadGap = nil
            if selectedTool == .inspect, buildRail.openDrawer == nil { roadOffer.isRefused = false }
            closeMarketIfCovered()
            refreshRoadGap()
        }
    }

    /// Apple TV road painting: select toggles it while the road tool is
    /// armed. Design D6.
    public var isPaintingRoad = false {
        didSet { paintingRoadChanged(from: oldValue) }
    }

    /// The tool taps and drags act with: inspect once the game is over.
    var activeTool: BuildTool {
        isGameOver ? .inspect : selectedTool
    }

    /// Queues a player command, or drops it once the game is over. Spec:
    /// `platform-shells` / Game-over banner and tools.
    func enqueue(_ command: Command) {
        guard !isGameOver else { return }
        world.enqueue(command)
        refreshUndoPill()
    }

    /// The player pauses or resumes: the pause button, the pause hotkeys,
    /// or the Apple TV Menu button. Only these make the toggle sound, not
    /// a pause the game makes itself. Spec: `platform-shells` / Interface
    /// actions make a sound.
    public func togglePause() {
        if holdsForCard {
            dismissHeldCard()
        } else {
            isPaused.toggle()
        }
        UISounds.play(.toggle)
    }

    /// The player pauses (the Apple TV Menu button); no-op when paused.
    public func pauseByPlayer() {
        guard !isPaused else { return }
        togglePause()
    }

    /// Toggle a tool: tap the same palette button twice to disarm.
    public func selectTool(_ tool: BuildTool) {
        guard !isGameOver || tool == .inspect else { return }
        UISounds.play(.select)
        if selectedTool == tool {
            selectedTool = .inspect
        } else {
            selectedTool = tool
            if tool != .inspect {
                selectedTile = nil
            }
        }
    }

    public func clearTool() {
        selectedTool = .inspect
    }

    // Gesture state. SwiftUI's DragGesture reports cumulative translation;
    // we track the previous reading to derive per-frame deltas.
    public var lastPanX: CGFloat = 0
    public var lastPanY: CGFloat = 0
    public var lastMagnification: CGFloat = 1.0
    /// The map's drag when it took the pending building, and whether a drag began on an arrow.
    var placementDrag: PlacementDrag?
    var isArrowPan = false

    /// The build controls' open drawer or tray. Session state, so the rules that close it need
    /// no view.
    var buildRail = BuildRailModel() {
        didSet {
            // The thumb bar's items change places with the tray.
            guard (oldValue.openDrawer == nil) != (buildRail.openDrawer == nil) else { return }
            hud.thumbBarSwappedAt = Date()
            if buildRail.openDrawer == nil { roadOffer.isRefused = false }
        }
    }

    /// The layout is an iPhone's, where panels share one place. The root view sets it.
    var showsPhonePanels = false
    /// The HUD folds Orders into its More menu. The root view sets it.
    var ordersFoldIntoMore = false
    /// Picks the undo control: a pill on touch, a held select on Apple TV.
    var undoIdiom: HUDIdiom?

    /// The open market, nil while it is closed. Never saved.
    var marketVisit: MarketVisit? {
        didSet {
            if (oldValue == nil) != (marketVisit == nil) { holdOrShowBanners() }
        }
    }

    /// The inspector's Details are open; they stay open across selections.
    public var inspectorExpanded = false

    public var selectedTile: TileCoordinate? {
        didSet {
            if selectedTile != oldValue { closeMarket() }
            refreshRoadGap()
            guard selectedTile != nil else { return }
            if ordersReplaceInspector { isOrdersPresented = false }
            giveThePlaceToTheCallout()
        }
    }

    /// The building being positioned, never saved. Spec: `rendering-2_5d` / Placement HUD.
    public var pendingPlacement: PendingPlacement? {
        didSet {
            let wasUp = oldValue != nil && !isChoosingBuilding
            if pendingPlacement == nil { isChoosingBuilding = false }
            noteBarSwap(wasUp: wasUp)
            guard (oldValue == nil) != (pendingPlacement == nil) else { return }
            placementStartedOrEnded()
        }
    }

    /// The road gap view's state, never saved.
    public internal(set) var pendingRoadGap: PendingRoadGap? {
        didSet {
            guard (oldValue == nil) != (pendingRoadGap == nil) else { return }
            noteBarSwap(wasUp: oldValue != nil)
            placementStartedOrEnded()
        }
    }

    /// The inspected building whose missing road can be shown.
    var roadGapOffer: EntityID?
    @ObservationIgnored var roadGapCache = RoadGapCache()
    @ObservationIgnored var roadOffer = RoadOffer()

    private func placementStartedOrEnded() {
        if isPlacementPending {
            hud.collapseFirstSteps()
            yieldToPhonePanel()
        }
        holdOrShowBanners()
    }

    /// The bar's picture opened the tray over the pending building, and the bar stands aside.
    var isChoosingBuilding = false

    /// Set by a long-press; the iOS shell shows the tile menu while non-nil.
    public var tileMenuRequest: TileMenuRequest?

    /// A demolish waiting for the player's yes, shown while non-nil.
    public var demolishRequest: DemolishRequest? {
        didSet { noteDemolishQuestion(wasUp: oldValue != nil) }
    }

    /// Whether demolishing a road asks first, by tap or drag: on iPhone,
    /// where a swipe meant to move the map can cross them.
    public var confirmsRoadDemolish = HUDMetrics.idiom == .phone
    /// The roads the running demolish drag has crossed.
    @ObservationIgnored var markedRoads: [TileCoordinate] = []
    @ObservationIgnored var roadStroke = RoadStroke()

    /// Whether a building other than a road waits for a confirmation
    /// instead of committing on tap. On by default on iOS and Apple TV; macOS
    /// keeps commit-on-click. A flag rather than `#if` so the touch flow
    /// is testable on the Mac.
    public var confirmsBuildingPlacement: Bool = {
        #if os(iOS) || os(tvOS)
        true
        #else
        false
        #endif
    }()

    /// Keeps the camera center on the map after every camera move, so
    /// the remote's reticle never leaves it. On by default on Apple TV
    /// only. Spec: `tv-remote-controls` / Reticle marks the target tile.
    public var clampsCameraToMap: Bool = {
        #if os(tvOS)
        true
        #else
        false
        #endif
    }()

    /// Tile currently under the pointer / fingertip. Drives the ghost
    /// preview. nil when no hover position is known (e.g. on iPhone
    /// before a drag starts, or when the pointer leaves the world view).
    public var hoveredTile: TileCoordinate?

    /// The last area of effect asked for, kept for the tick it was asked
    /// on. The scene and the count capsule both ask every frame.
    @ObservationIgnored var areaOfEffectCache: AreaOfEffectCache?

    @MainActor
    public var worldView: some View {
        // The renderer asks every frame: the minimap's glide and camera follow on the same clock.
        let provider: @MainActor @Sendable () -> WorldSnapshot? = { [weak self] in
            self?.frameSnapshot(at: CACurrentMediaTime())
        }
        let tapSink: @MainActor @Sendable (TileCoordinate) -> Void = { [weak self] tile in
            self?.handleTap(at: tile)
        }
        let dragSink: @MainActor @Sendable (DragStep) -> Void = { [weak self] step in
            switch step {
            case .touchDown: self?.handleTouchDown()
            case let .tile(tile): self?.handleDrag(at: tile)
            case let .ended(completed): self?.handleDragEnd(completed: completed)
            }
        }
        let hoverSink: @MainActor @Sendable (TileCoordinate?) -> Void = { [weak self] tile in
            self?.handleHover(at: tile)
        }
        let longPressSink: @MainActor @Sendable (TileCoordinate) -> Void = { [weak self] tile in
            self?.handleLongPress(at: tile)
        }
        let ghostProvider: @MainActor @Sendable () -> GameSession.GhostPreview? = { [weak self] in
            self?.ghostState()
        }
        return SnapshotHostView(
            snapshotProvider: provider,
            tapSink: tapSink,
            dragSink: dragSink,
            hoverSink: hoverSink,
            longPressSink: longPressSink,
            ghostProvider: ghostProvider,
            selectionProvider: { [weak self] in self?.inspectedTile },
            // The tool `handleTap` uses (Inspect once the game is over), and not while authoring a route.
            inspectingProvider: { [weak self] in self?.activeTool == .inspect && self?.routeAuthoring == nil },
            areaOfEffectProvider: { [weak self] in self?.areaOfEffect() },
            routeOverlayProvider: { [weak self] in self?.routeOverlay() },
            roadGapProvider: { [weak self] in self?.pendingRoadGap?.gap }
        )
    }
}
