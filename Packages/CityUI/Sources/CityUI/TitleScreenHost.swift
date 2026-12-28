import CityCore
import CityRender2D
import SwiftUI

/// App-shell entry point. Hosts the title screen on launch and swaps in
/// `CityRootView` once the player commits a world. The host owns the
/// `TitleScreenViewModel` lifetime so its `committedSession` survives
/// SwiftUI view rebuilds. Spec: `add-title-screen-and-new-game` /
/// `title-screen` Requirement: App boot path.
public struct TitleScreenHost: View {
    @State private var viewModel: TitleScreenViewModel
    @State private var titleTopInset = HeldTopInset()
    private let pauseMenuFactory: @MainActor (GameSession) -> PauseMenuConfig?
    private let inGameSettingsContent: (() -> AnyView)?
    private let titleSettingsContent: (() -> AnyView)?

    /// The title over a view-model the caller drives, for tests.
    init(viewModel: TitleScreenViewModel) {
        _viewModel = State(initialValue: viewModel)
        self.pauseMenuFactory = { _ in nil }
        self.inGameSettingsContent = nil
        self.titleSettingsContent = nil
    }

    /// No settings surfaces. Useful when the platform reaches settings
    /// some other way (e.g. macOS's `Settings` scene via Cmd-,).
    public init(
        saveStore: SaveStoreFacade,
        sessionFactory: @escaping GameSessionFactory,
        pauseMenuFactory: @escaping @MainActor (GameSession) -> PauseMenuConfig? = { _ in nil },
        campaignProgress: CampaignProgressModel = CampaignProgressModel()
    ) {
        _viewModel = State(initialValue: Self.makeViewModel(
            saveStore: saveStore, sessionFactory: sessionFactory, pauseMenuFactory: pauseMenuFactory,
            cloudSync: nil, campaignProgress: campaignProgress
        ))
        self.pauseMenuFactory = pauseMenuFactory
        self.inGameSettingsContent = nil
        self.titleSettingsContent = nil
    }

    /// Title-screen settings sheet only (no in-game gear). Mirrors
    /// macOS where in-game settings ride the standard `Settings` scene.
    public init(
        saveStore: SaveStoreFacade,
        sessionFactory: @escaping GameSessionFactory,
        pauseMenuFactory: @escaping @MainActor (GameSession) -> PauseMenuConfig? = { _ in nil },
        campaignProgress: CampaignProgressModel = CampaignProgressModel(),
        @ViewBuilder titleSettings: @escaping () -> some View
    ) {
        _viewModel = State(initialValue: Self.makeViewModel(
            saveStore: saveStore, sessionFactory: sessionFactory, pauseMenuFactory: pauseMenuFactory,
            cloudSync: nil, campaignProgress: campaignProgress
        ))
        self.pauseMenuFactory = pauseMenuFactory
        self.inGameSettingsContent = nil
        self.titleSettingsContent = { AnyView(titleSettings()) }
    }

    /// Both surfaces — the iOS and Apple TV path. Apple TV also passes
    /// `cloudSync`, since its saves need iCloud to survive. With `testTown`,
    /// the title screen's settings can open it.
    public init(
        saveStore: SaveStoreFacade,
        sessionFactory: @escaping GameSessionFactory,
        pauseMenuFactory: @escaping @MainActor (GameSession) -> PauseMenuConfig? = { _ in nil },
        cloudSync: TitleScreenCloudSync? = nil,
        campaignProgress: CampaignProgressModel = CampaignProgressModel(),
        testTown: TestTownSource? = nil,
        @ViewBuilder inGameSettings: @escaping () -> some View,
        @ViewBuilder titleSettings: @escaping () -> some View
    ) {
        let viewModel = Self.makeViewModel(
            saveStore: saveStore, sessionFactory: sessionFactory, pauseMenuFactory: pauseMenuFactory,
            cloudSync: cloudSync, campaignProgress: campaignProgress
        )
        viewModel.testTown = testTown
        _viewModel = State(initialValue: viewModel)
        self.pauseMenuFactory = pauseMenuFactory
        self.inGameSettingsContent = { AnyView(inGameSettings()) }
        self.titleSettingsContent = { AnyView(titleSettings()) }
    }

    /// The view-model, saving through the pause menu's Save Game when a
    /// chapter card leaves a game.
    static func makeViewModel(
        saveStore: SaveStoreFacade,
        sessionFactory: @escaping GameSessionFactory,
        pauseMenuFactory: @escaping @MainActor (GameSession) -> PauseMenuConfig?,
        cloudSync: TitleScreenCloudSync?,
        campaignProgress: CampaignProgressModel
    ) -> TitleScreenViewModel {
        let viewModel = TitleScreenViewModel(
            saveStore: saveStore, sessionFactory: sessionFactory, cloudSync: cloudSync, campaignProgress: campaignProgress
        )
        viewModel.saveGame = { session in try pauseMenuFactory(session)?.onSaveGame() }
        viewModel.holdsGameUnderTitle = true
        return viewModel
    }

    public var body: some View {
        // The game mounts under the title, which leaves once the map is drawn.
        ZStack {
            if let session = viewModel.committedSession {
                gameView(session: session)
                    .environment(\.onMapDrawn) { [weak viewModel, weak session] in
                        if let session { viewModel?.reveal(session) }
                    }
                    .task { await viewModel.revealAfterTimeout(session) }
                    .disabled(session.isUnderTitle)
                    .allowsHitTesting(!session.isUnderTitle)
                    .accessibilityHidden(session.isUnderTitle)
                    // Each game gets its own map view, so no figure of another game carries over.
                    .id(session.instanceID)
            }
            if viewModel.committedSession == nil || viewModel.isOpeningGame {
                titleView
                    #if os(iOS)
                    .holdingTopInset($titleTopInset)
                    #endif
                    .allowsHitTesting(!viewModel.isOpeningGame)
            }
        }
        #if os(iOS)
        .statusBarHidden(viewModel.hidesStatusBar)
        #endif
    }

    private var titleView: some View {
        Group {
            if let titleSettings = titleSettingsContent {
                TitleScreenView(viewModel: viewModel) {
                    titleSettings()
                        .environment(\.titleScreen, viewModel)
                }
            } else {
                TitleScreenView(viewModel: viewModel)
            }
        }
        .onAppear { viewModel.titleAppeared() }
        .task {
            #if DEBUG
            viewModel.startGameIfRequested(arguments: ProcessInfo.processInfo.arguments)
            #endif
            await viewModel.prepareCloudSaves()
        }
        .task { await viewModel.checkTestTown() }
    }

    @ViewBuilder
    private func gameView(session: GameSession) -> some View {
        let wrappedConfig = pauseMenuFactory(session).map { config in
            Self.injectQuitToTitle(into: config, viewModel: viewModel)
        }
        if let inGameSettings = inGameSettingsContent {
            CityRootView(
                session: session,
                pauseMenu: wrappedConfig
            ) {
                inGameSettings()
            }
        } else {
            CityRootView(
                session: session,
                pauseMenu: wrappedConfig
            )
        }
    }

    /// Rebuild a `PauseMenuConfig` with `onQuitToTitle` bound to the
    /// view-model's `returnToTitle()`. Every other field is preserved.
    /// The pause-menu view-model runs `try? onSaveGame()` before this
    /// closure fires (spec `pause-menu` D7), so the title screen's
    /// `Continue` row picks up the just-written save when
    /// `returnToTitle()` refreshes `mostRecentSave`. Spec:
    /// `wire-quit-to-title` / `title-screen` Requirement: Host bridges
    /// pause-menu Quit to Title back to the title.
    @MainActor
    static func injectQuitToTitle(
        into config: PauseMenuConfig,
        viewModel: TitleScreenViewModel
    ) -> PauseMenuConfig {
        PauseMenuConfig(
            platform: config.platform,
            onSaveGame: config.onSaveGame,
            onQuitToTitle: { [weak viewModel] in
                viewModel?.returnToTitle()
            },
            onQuit: config.onQuit
        )
    }
}
