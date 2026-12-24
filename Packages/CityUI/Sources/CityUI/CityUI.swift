import CityCore
import Foundation
import QuartzCore
import SwiftUI

/// The top-level view shown by every app shell. Composes a snapshot-driven
/// world background with a HUD frame, a build palette, and an inspector.
///
/// State plumbing follows design D1: this view holds the only mutable World
/// reference. Renderer and HUD receive snapshots, never the model itself.
public struct CityRootView: View {
    @State var session: GameSession
    @State var settingsPresented: Bool = false
    /// The build controls' measured height, which a full-width banner clears.
    @State var bottomControlsHeight: CGFloat = 0
    @State var researchPresented: Bool = false
    @State var goalsPresented: Bool = false
    @State var standingsPresented: Bool = false
    @State var routesPresented: Bool = false
    @State var pauseMenuViewModel: PauseMenuViewModel?
    @AppStorage var showsMinimap: Bool
    let settingsContent: (() -> AnyView)?
    let pauseMenuConfig: PauseMenuConfig?
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    #if os(macOS)
    @Environment(\.openSettings) var openSettingsScene
    #endif
    #if os(tvOS)
    @State var tvRemote: TVRemoteController?
    #endif

    public init(
        session: GameSession = GameSession(),
        pauseMenu: PauseMenuConfig? = nil,
        @ViewBuilder settings: @escaping () -> some View
    ) {
        _session = State(initialValue: session)
        _showsMinimap = MinimapPreference.storage(idiom: HUDMetrics.idiom)
        self.settingsContent = { AnyView(settings()) }
        self.pauseMenuConfig = pauseMenu
    }

    public init(session: GameSession = GameSession(), pauseMenu: PauseMenuConfig? = nil) {
        _session = State(initialValue: session)
        _showsMinimap = MinimapPreference.storage(idiom: HUDMetrics.idiom)
        self.settingsContent = nil
        self.pauseMenuConfig = pauseMenu
    }

    public var body: some View {
        @Bindable var sessionBinding = session
        return handlingBuildPanels(rootContent(isPaused: $sessionBinding.isPaused))
    }

    private func rootContent(isPaused isPausedBinding: Binding<Bool>) -> some View {
        ZStack(alignment: .top) {
            withMapGestures(session.worldView.ignoresSafeArea())
            inspectorCallout
                #if os(tvOS)
                .modifier(TVHUDCommands(root: self, isInspector: true))
                #endif
            AreaCountCapsule(session: session, idiom: HUDMetrics.idiom)
            GeometryReader { proxy in
                let layout = HUDMetrics.layout(for: proxy.size)
                let insets = proxy.safeAreaInsets
                hudLayer(layout: layout, hudWidth: proxy.size.width - layout.margin * 2, worldViewSize: CGSize(
                    width: proxy.size.width + insets.leading + insets.trailing,
                    height: proxy.size.height + insets.top + insets.bottom
                ), insets: insets)
                    .padding(layout.margin)
                    .onChange(of: layout, initial: true) {
                        session.ordersReplaceInspector = OrderBoardLayout.replacesInspector(layout: layout)
                        session.showsPhonePanels = layout.isPhone
                    }
                    .ordersSheet(
                        session: session,
                        presentation: OrderBoardLayout.presentation(
                            in: CGSize(
                                width: proxy.size.width + insets.leading + insets.trailing,
                                height: proxy.size.height + insets.top + insets.bottom
                            ),
                            insets: insets, layout: layout, showsMinimap: showsCornerMinimap,
                            showsFirstSteps: session.firstStepsGuide != nil
                        )
                    )
                    #if os(tvOS)
                    .modifier(TVHUDCommands(root: self))
                    #endif
            }
            touchPlacementHUD
                .zIndex(1)
            #if os(tvOS)
            TVMapOverviewView(session: session)
                .zIndex(2)
            #endif
        }
        .demolishConfirmation(session: session)
        .researchSheet(isPresented: $researchPresented, session: session)
        .goalsSheets(session: session, goalsPresented: $goalsPresented, pauseMenu: pauseMenuConfig)
        .standingsSheet(session: session, isPresented: $standingsPresented)
        .statisticsSheet(session: session)
        .chapterCardSheet(session: session)
        .routesSheet(session: session, isPresented: $routesPresented)
        .settingsSheet(isPresented: settingsBinding(whilePaused: false), content: settingsContent)
        .sheet(
            isPresented: isPausedBinding,
            onDismiss: dismissPause,
            content: {
                // Settings chosen in the pause menu opens over it, so
                // closing Settings returns to the menu.
                pauseMenuContent().hudSheetDetents()
                    .settingsSheet(isPresented: settingsBinding(whilePaused: true), content: settingsContent)
            }
        )
    }

    var isAnySheetPresented: Bool {
        settingsPresented || researchPresented || goalsPresented || standingsPresented || routesPresented
            || session.isStatisticsPresented || session.isPaused || session.isWinSheetPresented || session.chapterCard != nil
    }
}

/// Owns the live World and exposes snapshots + HUD bindings to the views.
/// Marked @Observable so SwiftUI rebinds when the HUD numbers move.
/// MainActor-isolated because the timer-driven `advance()` mutates state
/// that SwiftUI reads on the main thread.
@MainActor
@Observable
public final class GameSession {
    /// Every tick, command, camera move and load assigns it, which drops the snapshot taken of it.
    public var world: World {
        didSet { takenSnapshot = nil }
    }

    @ObservationIgnored private var takenSnapshot: WorldSnapshot?
    /// Snapshots taken of the world, which tests count.
    @ObservationIgnored private(set) var snapshotsTaken = 0
    /// `instanceID` tells views apart and is never reused. `gameID` names the save: new until a save is opened.
    public let instanceID = UUID()
    public internal(set) var gameID = UUID()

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
    /// Hard pause. While `true`, `step()` short-circuits: no tick, no
    /// snapshot, no event forwarding. The audio engine is untouched so
    /// music keeps playing. Spec: `add-game-pause-menu` / `pause-menu`
    /// Requirement: Paused session does not tick the world.
    public var isPaused: Bool = false

    /// Autosave hooks (`GameSession+Autosave.swift`); the shell owns the clock.
    public var onPlayStep: (@MainActor () -> Void)?
    public var onSeasonChange: (@MainActor () -> Void)?
    public var lastAutosave: Date?
    var autosaveFailureAnnounced: Date?

    /// Ticks per timer firing. Session state, never saved.
    public var speed: GameSpeed = .normal
    /// Route mode's view-model; non-nil while the player authors a route.
    public var routeAuthoring: RouteAuthoringViewModel?
    /// The route list; its selection drives the map's route overlay.
    public let routeList = RouteListViewModel()
    /// The minimap's terrain image and markers. Spec: `platform-shells` / Minimap.
    public let minimap = MinimapModel()
    /// A minimap tap's camera move in progress; a pan stops it.
    public internal(set) var cameraGlide: CameraGlide?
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
        minimap.apply(snapshot)
        minimap.camera = world.camera
        // A save in the red emits no warning on load (`deficit-hint` D2).
        if world.economy.balance < 0, !world.economy.gameOver {
            showDeficitHint()
        }
        refreshFirstSteps()
        self.tickTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.timerFired()
            }
        }
    }

    private var tickTimer: Timer?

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
    /// True while a tick's events queue their banners, so the slot goes to
    /// the most urgent of them, not the first.
    var isQueueingTickBanners = false
    /// True once this session showed the deficit hint (`deficit-hint` D2).
    var hasShownDeficitHint = false
    /// The deficit hint while it shows; the simulation waits for the
    /// player to dismiss it (`deficit-hint` D1).
    public internal(set) var deficitHint: SessionBanner?
    /// The player hid the first-hour guide, or met every step, this
    /// session (`first-hour-guidance` D2).
    var isFirstStepsDismissed = false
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
    public var isWinSheetPresented = false
    /// The chapter this game plays, its card, its progress record and the
    /// title screen's card actions (`GameSession+Chapter.swift`).
    public var chapter: Chapter?
    public internal(set) var chapterCard: ChapterCard?
    public var campaignProgress: CampaignProgressModel?
    public var onChapterAction: (@MainActor (ChapterAction) -> Void)?
    /// The Statistics sheet is open. Session state, never saved.
    public var isStatisticsPresented = false
    /// The order board is open. Session state, never saved.
    public var isOrdersPresented = false
    /// Where the board and the inspector callout cannot share the screen
    /// (a compact width), opening one closes the other. The root view sets
    /// it from the layout. Spec: `platform-shells` / Order board layout.
    public var ordersReplaceInspector = false
    /// The Statistics sheet's open tab, kept between openings.
    public var statisticsTab: StatisticsModel.Tab = .goods

    /// Advance the simulation one tick, then show and sound it. Reachable
    /// from tests. While `isPaused == true` the call is a no-op so the world,
    /// snapshot, and audio events stay frozen.
    public func step() {
        advance(ticks: 1)
    }

    /// One firing of the 10 Hz timer: `speed` ticks.
    public func timerFired() {
        advance(ticks: speed.rawValue)
    }

    /// Runs up to `ticks` ticks, then refreshes the HUD from one snapshot of
    /// the last and drains their events into the `audioEventConsumer`. No
    /// frame can draw between the ticks, so none needs a snapshot of its own.
    private func advance(ticks: Int) {
        var events: [WorldEvent] = []
        var ticked = false
        for _ in 0 ..< ticks {
            guard !isPaused, deficitHint == nil, chapterCard == nil else { break }
            let result = world.tick()
            noteBannerEvents(in: result.events)
            events += result.events
            ticked = true
        }
        guard ticked else { return }
        refreshFirstSteps()
        noteIdleGoods()
        let snapshot = snapshot
        noteDistantHouses(in: snapshot)
        noteBuildingProblems(in: snapshot)
        hud.apply(snapshot)
        routeList.snapshot = snapshot
        routeAuthoring?.snapshot = snapshot
        minimap.apply(snapshot)
        // Push the snapshot to audio before the matching events so the
        // coordinator's primaryEntityID → tile resolution sees these ticks'
        // building positions, not the prior ones'.
        audioSnapshotConsumer?(snapshot)
        audioEventConsumer?(events)
        notifyAutosaveHooks(after: events)
    }

    /// The build tool currently armed for placement / demolition. When `.inspect`,
    /// taps select the tile for the inspector. When `.place` or `.demolish`,
    /// taps enqueue the corresponding command and leave the tool armed so the
    /// player can place a run of roads or houses in a row without re-arming.
    public var selectedTool: BuildTool = .inspect {
        didSet {
            isPaintingRoad = false
            // A ghost belongs to the tool it was started with.
            pendingPlacement = nil
        }
    }

    /// Apple TV road painting: select toggles it while the road tool is
    /// armed. Design D6.
    public var isPaintingRoad = false

    /// The tool taps and drags act with: inspect once the game is over.
    var activeTool: BuildTool {
        isGameOver ? .inspect : selectedTool
    }

    /// Queues a player command, or drops it once the game is over. Spec:
    /// `platform-shells` / Game-over banner and tools.
    func enqueue(_ command: Command) {
        guard !isGameOver else { return }
        world.enqueue(command)
    }

    /// The player pauses or resumes: the pause button, the pause hotkeys,
    /// or the Apple TV Menu button. Only these make the toggle sound, not
    /// a pause the game makes itself. Spec: `platform-shells` / Interface
    /// actions make a sound.
    public func togglePause() {
        if deficitHint != nil {
            dismissDeficitHint()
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
            if (oldValue.openDrawer == nil) != (buildRail.openDrawer == nil) { hud.thumbBarSwappedAt = Date() }
        }
    }

    /// The layout is an iPhone's, where panels share one place. The root view sets it.
    var showsPhonePanels = false

    /// The inspector's Details are open; they stay open across selections.
    public var inspectorExpanded = false

    public var selectedTile: TileCoordinate? {
        didSet {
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
            if pendingPlacement != nil { yieldToPhonePanel() }
            holdOrShowBanners()
        }
    }

    /// The bar's picture opened the tray over the pending building, and the bar stands aside.
    var isChoosingBuilding = false

    /// Set by a long-press; the iOS shell shows the tile menu while non-nil.
    public var tileMenuRequest: TileMenuRequest?

    /// A demolish waiting for the player's yes, shown while non-nil.
    public var demolishRequest: DemolishRequest?

    /// Whether a demolish drag asks before it removes roads: on iPhone,
    /// where a swipe meant to move the map can cross them.
    public var confirmsRoadDemolish = HUDMetrics.idiom == .phone
    /// The roads the running demolish drag has crossed.
    @ObservationIgnored var markedRoads: [TileCoordinate] = []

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

    /// A map tap closes an open town market on touch; the Mac has Esc, Apple TV has Menu.
    public var collapsesMarketOnMapTap = HUDMetrics.idiom == .phone || HUDMetrics.idiom == .pad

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
            routeOverlayProvider: { [weak self] in self?.routeOverlay() }
        )
    }
}
