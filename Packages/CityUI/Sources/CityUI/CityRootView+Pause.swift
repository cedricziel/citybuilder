import CityCore
import SwiftUI

/// Pause-menu view helpers split out of `CityRootView` so the main
/// file stays under SwiftLint's 500-line ceiling. Spec:
/// `add-game-pause-menu` / `pause-menu` (pause sheet + HUD button).
extension CityRootView {
    /// The menus that apply now, in the order of `HUDMenu`.
    var hudMenus: [HUDMenu] {
        HUDMenu.allCases.filter { menu in
            switch menu {
            case .orders: return session.ordersChip != nil
            case .goals: return !session.world.goals.isEmpty
            case .research, .statistics: return true
            case .standings: return StandingsPanelModel.isAvailable(in: session.world)
            case .routes: return session.showsRoutesButton
            case .minimap:
                #if os(tvOS)
                return false
                #else
                return true
                #endif
            case .firstSteps: return session.firstStepsMenu != nil
            case .settings: return settingsContent != nil
            }
        }
    }

    /// The menu buttons in one row at the top right. An iPad and a Mac show as
    /// many as fit the width they are offered, then More with the rest.
    @ViewBuilder
    func menuButtons(layout: HUDLayout) -> some View {
        let menus = hudMenus
        if layout.idiom == .pad || layout.idiom == .mac {
            ViewThatFits(in: .horizontal) {
                ForEach((0 ... menus.count).reversed(), id: \.self) { count in
                    menuRow(menus, showing: count, layout: layout)
                }
            }
        } else {
            menuRow(menus, showing: menus.count, layout: layout)
        }
    }

    func menuRow(_ menus: [HUDMenu], showing count: Int, layout: HUDLayout) -> some View {
        HStack(spacing: 6) {
            #if os(tvOS)
            TVZoomButtons(session: session)
            TVMapButton(session: session, remote: tvRemote)
            #endif
            ForEach(menus.prefix(count), id: \.self) { menuButton($0, layout: layout) }
            if count < menus.count {
                moreMenu(Array(menus.dropFirst(count)))
            }
        }
        #if !os(tvOS)
        .background {
            if menus.dropFirst(count).contains(.minimap) { foldedMinimapKey }
        }
        #endif
    }

    #if !os(tvOS)
    /// A shortcut belongs to a button, which the minimap's folded entry has not.
    private var foldedMinimapKey: some View {
        Button { showsMinimap.toggle() } label: { EmptyView() }
            .hotkey(KeyEquivalent(MinimapLayout.hotkey))
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
    }
    #endif

    /// The iPhone's menus: More in portrait; in landscape the buttons that fit
    /// beside the top row, then More with the rest.
    @ViewBuilder
    func phoneMenus(layout: HUDLayout, barWidth: CGFloat) -> some View {
        if layout.foldsMenus {
            // The island's name in the top row opens the list instead.
            moreMenu(hudMenus.filter { $0 != .routes || !session.islandNameOpensList })
        } else {
            let split = HUDMenuRow.split(hudMenus, width: HUDMenuRow.freeWidth(barWidth: barWidth))
            HStack(spacing: HUDMenuRow.spacing) {
                ForEach(split.row, id: \.self) { menuButton($0, layout: layout) }
                if !split.more.isEmpty {
                    moreMenu(split.more)
                }
            }
        }
    }

    @ViewBuilder
    func menuButton(_ menu: HUDMenu, layout: HUDLayout) -> some View {
        switch menu {
        case .orders: ordersChip(layout: layout)
        case .goals: goalsButton
        case .research: researchButton
        case .standings: standingsButton
        case .statistics: statisticsButton
        case .routes: routesButton
        case .minimap:
            #if !os(tvOS)
            minimapButton
            #endif
        case .firstSteps: firstStepsButton
        case .settings: settingsButton
        }
    }

    /// Shows and hides the corner minimap; M on the Mac. Spec:
    /// `platform-shells` / Minimap toggle.
    var minimapButton: some View {
        Button {
            showsMinimap.toggle()
        } label: {
            Image(systemName: showsMinimap ? "map.fill" : "map")
                .hudIconFont()
                .hudRoundButtonFace()
        }
        .buttonStyle(.plain)
        .hotkey(KeyEquivalent(MinimapLayout.hotkey))
        .accessibilityLabel(showsMinimap ? GameText.string("hud.hideMinimap") : GameText.string("hud.showMinimap"))
        .accessibilityIdentifier("hud.minimapToggle")
    }

    /// Whether an offer waits on an order board that is folded away.
    static func hidesOffer(_ folded: [HUDMenu], chip: OrdersChipModel?) -> Bool {
        folded.contains(.orders) && chip?.hasOffer == true
    }

    static func moreLabel(offerWaits: Bool) -> String {
        GameText.string("hud.more") + (offerWaits ? GameText.string("orders.chip.offerWaits") : "")
    }

    /// Menus folded into one More button. Spec: `platform-shells` / Adaptive
    /// HUD per idiom, Menus that do not fit fold into More.
    func moreMenu(_ menus: [HUDMenu]) -> some View {
        let offerWaits = Self.hidesOffer(menus, chip: session.ordersChip)
        return Menu {
            ForEach(menus, id: \.self) { moreEntry($0) }
        } label: {
            Image(systemName: "ellipsis.circle")
                .hudIconFont()
                .hudRoundButtonFace()
        }
        .buttonStyle(.plain)
        // Squeezed, the menu drops its face and leaves the symbol bare.
        .fixedSize()
        .accessibilityLabel(Self.moreLabel(offerWaits: offerWaits))
        // The dot and the label stand in for the folded orders button.
        .overlay(alignment: .topTrailing) {
            if offerWaits { OrdersOfferDot() }
        }
    }

    @ViewBuilder
    private func moreEntry(_ menu: HUDMenu) -> some View {
        switch menu {
        case .orders:
            if let chip = session.ordersChip {
                Button(chip.label, systemImage: "scroll.fill") { session.toggleOrdersBoard() }
            }
        case .goals:
            Button(GameText.string("goals.title"), systemImage: "flag.checkered") { goalsPresented = true }
        case .research:
            Button(GameText.string("research.title"), systemImage: "book.fill") { researchPresented = true }
                .disabled(!session.isResearchAvailable)
        case .standings:
            Button(GameText.string("standings.title"), systemImage: "trophy.fill") { standingsPresented = true }
        case .statistics:
            Button(GameText.string("stats.title"), systemImage: "chart.xyaxis.line") { session.isStatisticsPresented = true }
        case .routes:
            Button(GameText.string("ships.title"), systemImage: "ferry.fill") { session.isRoutesPresented = true }
        case .minimap:
            Button(showsMinimap ? GameText.string("hud.hideMinimap") : GameText.string("hud.showMinimap"), systemImage: "map") {
                showsMinimap.toggle()
            }
        case .firstSteps:
            if let entry = session.firstStepsMenu {
                Button(entry.title, systemImage: "checklist") { session.chooseFirstStepsMenu() }
            }
        case .settings:
            Button(GameText.string("common.settings"), systemImage: "gearshape.fill") { settingsPresented = true }
        }
    }

    /// Hides and shows the guide. Spec: `platform-shells` / The menu hides and shows the guide.
    @ViewBuilder
    var firstStepsButton: some View {
        if let entry = session.firstStepsMenu {
            Button {
                session.chooseFirstStepsMenu()
            } label: {
                Image(systemName: "checklist")
                    .hudIconFont()
                    .hudRoundButtonFace()
                    .opacity(entry == .show ? 0.5 : 1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.title)
            .accessibilityIdentifier("hud.firstStepsToggle")
        }
    }

    var researchButton: some View {
        Button {
            researchPresented = true
        } label: {
            Image(systemName: "book.fill")
                .hudIconFont()
                .hudRoundButtonFace()
        }
        .buttonStyle(.plain)
        .disabled(!session.isResearchAvailable)
        .opacity(session.isResearchAvailable ? 1 : 0.4)
        .accessibilityLabel(GameText.string("research.title"))
    }

    var settingsButton: some View {
        Button {
            settingsPresented = true
        } label: {
            Image(systemName: "gearshape.fill")
                .hudIconFont()
                .hudRoundButtonFace()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GameText.string("common.settings"))
    }

    @ViewBuilder
    func pauseMenuContent() -> some View {
        if let viewModel = ensurePauseMenuViewModel() {
            PauseMenuView(viewModel: viewModel)
        }
    }

    func dismissPause() {
        session.isPaused = false
    }

    func settingsBinding(whilePaused: Bool) -> Binding<Bool> {
        Binding(
            get: {
                Self.presentsSettings(
                    fromPauseSheet: whilePaused, settingsPresented: settingsPresented, isPaused: session.isPaused
                )
            },
            set: { settingsPresented = $0 }
        )
    }

    /// Settings opens from the root, or from the pause sheet while the
    /// game is paused, because a view presents one sheet at a time.
    /// Closing it from the pause sheet leaves the pause menu open.
    nonisolated static func presentsSettings(fromPauseSheet: Bool, settingsPresented: Bool, isPaused: Bool) -> Bool {
        settingsPresented && isPaused == fromPauseSheet
    }

    /// Shows the in-game Settings sheet. The Mac app passes none: its
    /// Settings live in the standard Settings scene, which opens instead.
    func showSettings() {
        switch Self.settingsDestination(hasInGameSettings: settingsContent != nil) {
        case .sheet:
            settingsPresented = true
        case .settingsScene:
            #if os(macOS)
            openSettingsScene()
            #endif
        }
    }

    enum SettingsDestination: Equatable {
        case sheet, settingsScene
    }

    nonisolated static func settingsDestination(hasInGameSettings: Bool) -> SettingsDestination {
        hasInGameSettings ? .sheet : .settingsScene
    }

    /// Lazily build the pause menu view-model from the configuration
    /// supplied at init time. Cached so transient view-rebuilds reuse
    /// the same status-message state.
    @MainActor
    func ensurePauseMenuViewModel() -> PauseMenuViewModel? {
        if let existing = pauseMenuViewModel { return existing }
        guard let config = pauseMenuConfig else { return nil }
        let viewModel = PauseMenuViewModel(
            session: session,
            platform: config.platform,
            onSaveGame: config.onSaveGame,
            onSettings: { showSettings() },
            onQuitToTitle: config.onQuitToTitle,
            onQuit: config.onQuit
        )
        pauseMenuViewModel = viewModel
        return viewModel
    }
}
