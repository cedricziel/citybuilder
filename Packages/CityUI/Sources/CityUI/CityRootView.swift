import CityCore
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
        session.bodyProbe?(.root)
        @Bindable var sessionBinding = session
        return handlingBuildPanels(rootContent(isPaused: $sessionBinding.isPaused))
            .task { await BuildingIconLoader.prepare() }
    }

    private func rootContent(isPaused isPausedBinding: Binding<Bool>) -> some View {
        ZStack(alignment: .top) {
            withMapGestures(session.worldView.ignoresSafeArea())
            inspectorCallout
                #if os(tvOS)
                .modifier(TVHUDCommands(root: self, isInspector: true))
                #endif
            AreaCountCapsule(session: session, idiom: HUDMetrics.idiom, showsMinimap: showsCornerMinimap)
            GeometryReader { proxy in
                // A view builder takes no plain `_ =`.
                // swiftlint:disable:next redundant_discardable_let
                let _ = session.bodyProbe?(.hud)
                let layout = HUDMetrics.layout(for: proxy.size)
                let insets = proxy.safeAreaInsets
                let hudInsets = proxy.hudInsets(for: layout)
                let screen = CGSize(
                    width: proxy.size.width + insets.leading + insets.trailing,
                    height: proxy.size.height + insets.top + insets.bottom
                )
                hudLayer(layout: layout, hudWidth: proxy.size.width - layout.margin * 2, worldViewSize: screen, insets: hudInsets)
                    .padding(layout.margin)
                    .padding(.top, hudInsets.top - insets.top)
                    .onChange(of: layout, initial: true) {
                        session.adopt(layout)
                        session.undoIdiom = layout.idiom
                    }
                    .ordersSheet(
                        session: session,
                        presentation: OrderBoardLayout.presentation(
                            in: screen, insets: hudInsets, layout: layout, showsMinimap: showsCornerMinimap,
                            showsFirstSteps: session.guideCard != nil
                        )
                    )
                    #if os(tvOS)
                    .modifier(TVHUDCommands(root: self))
                    #endif
            }
            .coveringMapControls(touchPlacementHUD)
            RoadGapCameraKeeper(session: session, showsMinimap: showsCornerMinimap)
            #if os(tvOS)
            TVMapOverviewView(session: session)
                .zIndex(2)
            #endif
        }
        .demolishConfirmation(session: session)
        .bindsUndo(to: session)
        .researchSheet(isPresented: $researchPresented, session: session)
        .goalsSheets(session: session, goalsPresented: $goalsPresented, pauseMenu: pauseMenuConfig)
        .standingsSheet(session: session, isPresented: $standingsPresented)
        .statisticsSheet(session: session)
        .marketSheet(session: session)
        .chapterCardSheet(session: session)
        .routesSheet(session: session, isPresented: routesBinding)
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
        // Outside the sheets, so that they inherit it.
        .environment(\.hudSheetIdiom, session.panelIdiom)
    }

    var isAnySheetPresented: Bool {
        settingsPresented || researchPresented || goalsPresented || standingsPresented || session.isRoutesPresented
            || session.isStatisticsPresented || session.isPaused || session.isWinSheetPresented || session.chapterCard != nil
            || session.showsMarketSheet
    }
}
