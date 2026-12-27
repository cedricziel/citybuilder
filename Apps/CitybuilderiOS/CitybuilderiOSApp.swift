import CityAudio
import CityCore
import CityPersistence
import CityRender2D
import CityShell
import CityUI
import SwiftUI

@main
struct CitybuilderiOSApp: App {
    private let audio: AudioStack
    private let saveStore = SaveStore(baseDirectory: Self.uiTestSaveDirectory)
    private let campaignProgress = CampaignProgressStore.make()
    @Environment(\.scenePhase) private var scenePhase
    private let autosave: AutosaveHub

    init() {
        Language.adoptAtLaunch()
        autosave = AutosaveHub(store: saveStore, isEnabled: AutosaveHub.isEnabledForLaunch)
        let audio = AudioStack(cloudStore: UbiquitousAudioSettingsStore())
        self.audio = audio
        UISounds.sink = { [audio] sound in audio.playInterfaceSound(sound.rawValue) }
        SnapshotRendererRegistry.shared
            .factory = { [audio] provider, tapSink, dragSink, hover, longPress, ghost, selection, inspect, area, route, demolish, gap in
                AnyView(
                    IsoWorldView(
                        snapshotProvider: provider,
                        intentSink: { intent in
                            switch intent {
                            case .touchDown: dragSink(.touchDown)
                            case let .tapTile(coord): tapSink(coord)
                            case let .dragTile(coord): dragSink(.tile(coord))
                            case let .dragEnded(completed): dragSink(.ended(completed: completed))
                            case let .hoverTile(coord): hover(coord)
                            case let .longPressTile(coord): longPress(coord)
                            // The scene never emits these; the placement HUD drives
                            // the session directly.
                            case .panCamera, .pinchZoom, .confirmPlacement, .cancelPlacement, .nudgePlacement: break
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

    /// With `-uiTestSeedTown` (Debug only) a new game starts from `UITestSeed.townWorld()`: the
    /// default island with finished houses around the town center, for before/after art screenshots;
    /// `-uiTestSeason winter` starts it in that season and `-uiTestCulture mediterranean` in that culture.
    /// `-uiTestSeedShore` starts from
    /// `UITestSeed.shoreWorld()`: a port, a shipyard and a ship, for the shore family's shots.
    /// `-uiTestSeedLived` starts from `UITestSeed.livedTownWorld()`, an inhabited town at work.
    /// `-uiTestSeedBlight`, `-uiTestSeedFever` and `-uiTestSeedFestival` start from `UITestSeed.eventWorld(_:)`:
    /// that town with seasonal events on, a tick before the event is announced.
    /// Debug launches with a `-uiTest…` flag save into a folder of their own (`UITestSeed.saveDirectory`).
    private static var uiTestSaveDirectory: URL? {
        #if DEBUG
        UITestSeed.saveDirectory(fromArguments: ProcessInfo.processInfo.arguments)
        #else
        nil
        #endif
    }

    private static func uiTestWorld(replacing world: World) -> World {
        #if DEBUG
        if let seeded = UITestSeed.world(fromArguments: ProcessInfo.processInfo.arguments) {
            return seeded
        }
        #endif
        return world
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
                // TitleScreenHost adds onQuitToTitle — spec `wire-quit-to-title` D2.
                pauseMenuFactory: { [autosave] session in autosave.pauseMenu(.iOS, for: session) },
                campaignProgress: campaignProgress,
                testTown: autosave.testTown,
                inGameSettings: { AudioSettingsSheet(audio: audio) },
                titleSettings: { AudioSettingsSheet(audio: audio) }
            )
            .onChange(of: scenePhase) { _, phase in
                autosave.scenePhaseChanged(phase)
            }
        }
    }
}

/// Tab container hosting `AudioSettingsView`, the performance switch and `CreditsView`. Pushed onto
/// the iOS HUD's settings sheet — same surface from the title screen too.
private struct AudioSettingsSheet: View {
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
                PerformanceSettingsView()
                    .tabItem { Label(GameText.string("settings.performance"), systemImage: "gauge.with.dots.needle.67percent") }
                CreditsView(manifest: audio.manifest)
                    .tabItem { Label(GameText.string("settings.credits"), systemImage: "info.circle") }
            }
            .navigationTitle(GameText.string("common.settings"))
            .navigationBarTitleDisplayMode(.inline)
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
