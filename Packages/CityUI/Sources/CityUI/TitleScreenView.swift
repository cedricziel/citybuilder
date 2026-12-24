import CityCore
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Title screen shown at app launch. Owns the pre-simulation flow:
/// Continue, New Game…, Settings, and (macOS) Quit. Once the player
/// commits a world, the view-model exposes a `GameSession` and the
/// hosting app shell replaces the title screen with `CityRootView`.
/// Spec: `add-title-screen-and-new-game` / `title-screen`.
public struct TitleScreenView: View {
    @Bindable private var viewModel: TitleScreenViewModel
    private let settingsContent: (() -> AnyView)?
    @FocusState private var focusedButton: TitleButton?
    @State private var entered = false

    private enum TitleButton: Hashable {
        case continueGame, newGame
    }

    public init(
        viewModel: TitleScreenViewModel,
        @ViewBuilder settings: @escaping () -> some View
    ) {
        self.viewModel = viewModel
        self.settingsContent = { AnyView(settings()) }
    }

    public init(viewModel: TitleScreenViewModel) {
        self.viewModel = viewModel
        self.settingsContent = nil
    }

    private var primaryButton: TitleButton {
        viewModel.mostRecentSave == nil ? .newGame : .continueGame
    }

    private var isSheetPresented: Bool {
        viewModel.presentingNewGameDialog || viewModel.presentingSettings || viewModel.chapterSelect != nil
            || viewModel.savedTowns != nil
    }

    public var body: some View {
        ZStack {
            TitleBackdrop(active: !isSheetPresented)
            scrim
            menu
                // The menu sits on a dark scrim in either appearance.
                .environment(\.colorScheme, .dark)
        }
        .onAppear { entered = true }
        #if os(tvOS)
        // tvOS sheets are translucent; hide the title behind them.
        .opacity(isSheetPresented ? 0 : 1)
        #endif
        // Continue and New Game are disabled while iCloud is checked.
        .tvDefaultFocus($focusedButton, primaryButton, enabled: !viewModel.isPreparingCloudSaves)
        .sheet(isPresented: $viewModel.presentingNewGameDialog) {
            NewGameDialogView(
                viewModel: NewGameDialogViewModel(),
                onStart: { world, scenario in
                    viewModel.commit(world: world, isNewGame: true, scenario: scenario)
                },
                onCancel: {
                    viewModel.presentingNewGameDialog = false
                }
            )
        }
        .alert(
            SaveLoadFailure.title,
            isPresented: Binding(
                get: { viewModel.loadFailure != nil },
                set: { if !$0 { viewModel.dismissLoadFailure() } }
            )
        ) {
            if viewModel.offersSavedTowns {
                Button(GameText.string("title.yourTowns")) { viewModel.savedTownsRequested() }
            }
            Button(GameText.string("common.ok"), role: .cancel) {}
        } message: {
            Text(viewModel.loadFailureMessage)
        }
        .alert(
            GameText.string("title.conflictTitle"),
            isPresented: Binding(
                get: { !viewModel.saveConflicts.isEmpty && !viewModel.isResolvingSaveConflict },
                set: { _ in }
            )
        ) {
            Button(GameText.string("title.loadCloudSave")) {
                Task { await viewModel.resolveSaveConflict(keepICloud: true) }
            }
            Button(GameText.string("title.keepThisSave")) {
                Task { await viewModel.resolveSaveConflict(keepICloud: false) }
            }
        } message: {
            Text((viewModel.saveConflictFailure.map { $0 + "\n\n" } ?? "")
                + GameText.string("title.conflictMessage"))
        }
        .sheet(isPresented: Binding(
            get: { viewModel.chapterSelect != nil },
            set: { if !$0 { viewModel.dismissCampaigns() } }
        )) {
            if let model = viewModel.chapterSelect {
                ChapterSelectView(
                    model: model,
                    onStart: { chapter, world in
                        viewModel.startChapter(chapter, world: world, pickedCulture: chapter.culture == nil ? model.culture : nil)
                    },
                    onClose: { viewModel.dismissCampaigns() }
                )
                #if os(macOS)
                // A Mac sheet sizes to its content; give the split view room.
                .frame(minWidth: 720, minHeight: 520)
                #endif
            }
        }
        .sheet(item: $viewModel.savedTowns) { model in
            SavedTownsView(model: model) { viewModel.savedTowns = nil }
        }
        .sheet(isPresented: $viewModel.presentingSettings) {
            if let content = settingsContent {
                content().tvSheetWidth()
            }
        }
    }

    /// Darkens the top behind the title and the bottom behind the
    /// notices, leaving the island clear in the middle.
    private var scrim: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(0.5), location: 0),
                .init(color: .black.opacity(0.05), location: 0.4),
                .init(color: .black.opacity(0.05), location: 0.6),
                .init(color: .black.opacity(0.55), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    /// Scrolls where the buttons don't all fit, as on an iPhone in landscape.
    private var menu: some View {
        ViewThatFits(in: .vertical) {
            menuColumn
            ScrollView { menuColumn }
        }
    }

    private var menuColumn: some View {
        // Title at the top, buttons in the lower third: the town shows between.
        VStack(spacing: 32) {
            Text(verbatim: "Citybuilder")
                .font(.system(size: 56, weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.6), radius: 8, y: 3)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 40)
                .menuEntrance(0, entered: entered)
            Spacer()
            VStack(spacing: 16) {
                if let summary = viewModel.mostRecentSave {
                    Button {
                        viewModel.continueRequested()
                    } label: {
                        VStack(spacing: 2) {
                            Text(l10n: "title.continue").font(.title3.bold())
                            Text(viewModel.continueTown ?? summary.displayName)
                                .font(.caption)
                                .multilineTextAlignment(.center)
                                .opacity(0.8)
                        }
                        #if os(tvOS)
                        // The system style hugs the label; keep the second line whole.
                        .frame(minWidth: 280)
                        .padding(.vertical, 10)
                        #endif
                    }
                    .titleMenuButtonStyle(prominent: true)
                    .disabled(viewModel.isPreparingCloudSaves)
                    .focused($focusedButton, equals: .continueGame)
                    .accessibilityIdentifier("title.continue")
                    .task(id: summary) { await viewModel.loadContinueTown() }
                    .menuEntrance(1, entered: entered)
                }
                if viewModel.offersSavedTowns {
                    Button(GameText.string("title.yourTowns")) {
                        viewModel.savedTownsRequested()
                    }
                    .titleMenuButtonStyle()
                    .disabled(viewModel.isPreparingCloudSaves)
                    .accessibilityIdentifier("title.yourTowns")
                    .menuEntrance(2, entered: entered)
                }
                Button(GameText.string("title.newGame")) {
                    viewModel.newGameRequested()
                }
                .titleMenuButtonStyle(prominent: viewModel.mostRecentSave == nil)
                .disabled(viewModel.isPreparingCloudSaves)
                .focused($focusedButton, equals: .newGame)
                .accessibilityIdentifier("title.newGame")
                .menuEntrance(3, entered: entered)

                if viewModel.offersCampaigns {
                    Button(GameText.string("campaigns.title")) {
                        viewModel.campaignsRequested()
                    }
                    .titleMenuButtonStyle()
                    .disabled(viewModel.isPreparingCloudSaves)
                    .accessibilityIdentifier("title.campaigns")
                    .menuEntrance(4, entered: entered)
                }

                Button(GameText.string("common.settings")) {
                    viewModel.settingsRequested()
                }
                .titleMenuButtonStyle()
                .accessibilityIdentifier("title.settings")
                .menuEntrance(5, entered: entered)

                #if os(macOS)
                Button(GameText.string("common.quit")) {
                    NSApplication.shared.terminate(nil)
                }
                .titleMenuButtonStyle()
                .accessibilityIdentifier("title.quit")
                .menuEntrance(6, entered: entered)
                #endif
            }
            .padding(.bottom, 40)
            if viewModel.isPreparingCloudSaves {
                ProgressView(GameText.string("title.checkingCloud"))
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("title.preparingCloudSaves")
            }
            if let notice = viewModel.iCloudNotice {
                Label(notice, systemImage: "icloud.slash")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("title.iCloudNotice")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
