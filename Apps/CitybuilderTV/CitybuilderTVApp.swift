import CityAudio
import CityCore
import CityPersistence
import CityRender2D
import CityShell
import CityUI
import SwiftUI

@main
struct CitybuilderTVApp: App {
    private let audio: AudioStack
    private let saveStore: SaveStore
    private let saveSync: TVSaveSync
    /// The launch sync, which a Debug launch may seed with a conflict.
    private let launchSync: @Sendable () async -> TVLaunchSyncResult
    private let autosave: AutosaveHub
    private let campaignProgress = CampaignProgressStore.make()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Language.adoptAtLaunch()
        let saveStore = SaveStore(baseDirectory: Self.uiTestSaveDirectory)
        self.saveStore = saveStore
        let (saveSync, launchSync) = Self.makeSaveSync(store: saveStore)
        self.saveSync = saveSync
        self.launchSync = launchSync
        autosave = AutosaveHub(
            store: saveStore, isEnabled: AutosaveHub.isEnabledForLaunch,
            // tvOS suspends an app soon after it leaves the screen, and may delete its saves.
            didSave: { gameID in BackgroundTime.run { await saveSync.didSave(gameID: gameID) } },
            didAutosave: { gameID in Task { await saveSync.didAutosave(gameID: gameID) } },
            didDelete: { gameID in Task { await saveSync.didDelete(gameID: gameID) } }
        )
        let audio = AudioStack(cloudStore: UbiquitousAudioSettingsStore())
        self.audio = audio
        UISounds.sink = { [audio] sound in audio.playInterfaceSound(sound.rawValue) }
        SnapshotRendererRegistry.shared
            .factory = { [audio] provider, tapSink, _, hover, longPress, ghost, selection, inspect, area, route, demolish, gap in
                AnyView(
                    IsoWorldView(
                        snapshotProvider: provider,
                        intentSink: { intent in
                            switch intent {
                            case let .tapTile(coord): tapSink(coord)
                            case let .hoverTile(coord): hover(coord)
                            case let .longPressTile(coord): longPress(coord)
                            case .touchDown, .dragTile, .dragEnded, .panCamera, .pinchZoom,
                                 .confirmPlacement, .cancelPlacement, .nudgePlacement: break
                            }
                        },
                        ghostProvider: {
                            guard let state = ghost() else { return nil }
                            return IsoWorldScene.GhostState(kind: state.kind, tile: state.tile, valid: state.valid)
                        },
                        selectionProvider: selection,
                        inspectingProvider: inspect,
                        demolishingProvider: demolish,
                        areaOfEffectProvider: area,
                        routeOverlayProvider: {
                            route().map {
                                IsoWorldScene.RouteOverlay(waypoints: $0.waypoints, redSegments: $0.redSegments, flash: $0.flash)
                            }
                        },
                        roadGapProvider: gap,
                        cameraListener: { tile in audio.setListenerPosition(tile) },
                        showsStats: UITestSeed.showsStats(fromArguments: ProcessInfo.processInfo.arguments)
                    )
                )
            }
    }

    /// Debug launches with a `-uiTest…` flag save into a folder of their own (`UITestSeed.saveDirectory`).
    private static var uiTestSaveDirectory: URL? {
        #if DEBUG
        UITestSeed.saveDirectory(fromArguments: ProcessInfo.processInfo.arguments)
        #else
        nil
        #endif
    }

    /// Debug launches with any `-uiTest…` flag get an empty pending-upload list and a signed-out,
    /// in-memory iCloud, so saves from iCloud cannot move the title's focus to Continue and nothing
    /// the test plays reaches the player's. `-uiTestResetSaves`, which the walk-throughs pass, also
    /// empties their save folder; a relaunch without it finds what `-uiTestAutosave` saved there.
    private static func makeSaveSync(
        store: SaveStore
    ) -> (TVSaveSync, launch: @Sendable () async -> TVLaunchSyncResult) {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if UITestSeed.isActive(fromArguments: arguments) {
            let suite = "citybuilder.uiTests"
            if arguments.contains("-uiTestResetSaves") {
                try? FileManager.default.removeItem(at: store.baseDirectory)
            }
            UserDefaults().removePersistentDomain(forName: suite)
            let conflicts = arguments.contains(KeptTwiceSeed.flag) || arguments.contains(KeptTwiceSeed.inPlayFlag)
            let iCloud = InMemoryCloudKitClient(accountAvailable: conflicts)
            let sync = TVSaveSync(store: store, client: iCloud, deviceID: "Apple TV", defaultsSuite: suite)
            guard conflicts else { return (sync, launch: { await sync.launch() }) }
            return (sync, launch: {
                await KeptTwiceSeed.launch(store: store, sync: sync, iCloud: iCloud, arguments: arguments)
            })
        }
        #endif
        let sync = TVSaveSync(store: store, client: CloudKitDatabaseClient(), deviceID: "Apple TV")
        return (sync, launch: { await sync.launch() })
    }

    /// Debug builds start a new game from a `UITestSeed` world when launched with its flag
    /// (`-uiTestSeedTown`, `-uiTestSeedShore`, `-uiTestSeedPort`), for UI tests and art reviews.
    private static func uiTestWorld(replacing world: World) -> World {
        #if DEBUG
        return UITestSeed.world(fromArguments: ProcessInfo.processInfo.arguments) ?? world
        #else
        return world
        #endif
    }

    var body: some Scene {
        WindowGroup {
            TitleScreenHost(
                saveStore: autosave.titleStore,
                sessionFactory: autosave.sessionFactory { [audio] world in
                    let session = GameSession(
                        world: Self.uiTestWorld(replacing: world),
                        audioEventConsumer: { events in
                            audio.consume(events: events)
                        },
                        audioSnapshotConsumer: { snapshot in
                            audio.consumeSnapshot(snapshot)
                        }
                    )
                    #if DEBUG
                    if UITestSeed.hidesFirstSteps(fromArguments: ProcessInfo.processInfo.arguments) {
                        session.hideFirstSteps()
                    }
                    #endif
                    // Leaving the game silences its workshop loops.
                    session.onEnd = { audio.endSession() }
                    session.audioPauseConsumer = { audio.setGamePaused($0) }
                    session.onReveal = { audio.beginSession() }
                    return session
                },
                pauseMenuFactory: { [autosave] session in autosave.pauseMenu(.tvOS, for: session) },
                cloudSync: TitleScreenCloudSync(
                    restoreSaves: { [saveSync, launchSync, autosave] in
                        // Another device may change the town in play: it goes on in a copy.
                        await saveSync.onConflictInPlay { gameID in
                            autosave.moveTownInPlay(from: gameID) { town in
                                Task { await saveSync.keptTownsSeen([KeptTown(original: town.original, copy: town.copy)]) }
                            }
                        }
                        return await launchSync().keptTwice.map { TownKeptTwice(original: $0.original, copy: $0.copy) }
                    },
                    isAccountAvailable: { [saveSync] in await saveSync.isAccountAvailable() },
                    keptTownsSeen: { [saveSync] towns in
                        await saveSync.keptTownsSeen(towns.map { KeptTown(original: $0.original, copy: $0.copy) })
                    }
                ),
                campaignProgress: campaignProgress,
                inGameSettings: { SettingsSheet(audio: audio) },
                titleSettings: { SettingsSheet(audio: audio) }
            )
            .onChange(of: scenePhase) { _, phase in
                autosave.scenePhaseChanged(phase)
                guard phase == .active else { return }
                Task { [saveSync] in await saveSync.retryPendingUploads() }
            }
        }
    }
}

private struct SettingsSheet: View {
    let audio: AudioStack
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TabView {
                AudioSettingsView(
                    settings: audio.settings,
                    onSpatialEnabledChange: { [audio] enabled in
                        audio.engine.setSpatialEnabled(enabled)
                    },
                    onSpatialDistancesChange: { [audio] reference, maxDistance in
                        audio.engine.setSpatialDistances(reference: reference, max: maxDistance)
                    }
                )
                .tabItem { Label(GameText.string("settings.audio"), systemImage: "speaker.wave.2") }
                CreditsView(manifest: audio.manifest)
                    .tabItem { Label(GameText.string("settings.credits"), systemImage: "info.circle") }
            }
            .navigationTitle(GameText.string("common.settings"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(GameText.string("common.done")) {
                        Task {
                            await audio.syncSettingsToCloud()
                        }
                        dismiss()
                    }
                }
            }
        }
    }
}
