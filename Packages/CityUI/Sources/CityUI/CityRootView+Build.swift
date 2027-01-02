import CityCore
import SwiftUI

/// The map-first HUD layer: status pill and menus on top, build rail or
/// dock, tool strip with the rejection banner, and the inspector callout.
/// Split out of `CityRootView` to keep the main file under SwiftLint's
/// 500-line ceiling. Spec: `platform-shells` / Adaptive HUD per idiom.
extension CityRootView {
    func hudLayer(layout hudLayout: HUDLayout, hudWidth: CGFloat, worldViewSize: CGSize, insets: EdgeInsets) -> some View {
        // The open board takes the right column, so the first-steps card
        // shows as its capsule (`Order board layout`).
        let boardFrame = session.isOrdersPresented
            ? OrderBoardLayout.frame(
                in: worldViewSize, insets: insets, layout: hudLayout, showsMinimap: showsCornerMinimap,
                showsFirstSteps: session.guideCard != nil, holdsToolStripRow: session.selectedTool != .inspect
            )
            : nil
        let layout = session.hudLayout(hudLayout, showsBoard: boardFrame != nil)
        let railInset = layout.railInset
        let guideCard = session.guideCard
        // The iPhone's tray stands beside the rail: what the left column shows moves over.
        let trayInset = trayInset(layout: layout, screenWidth: worldViewSize.width)
        let bannerGoesUnder = boardFrame == nil
            && noticeGoesUnderGuide(layout: layout)
        let bannerFitsColumn = bannerFitsColumn(layout: layout, hudWidth: hudWidth - trayInset)
        let row = { (showsGuide: Bool, showsBanner: Bool) in
            topRow(
                layout: layout, hudWidth: hudWidth, worldViewSize: worldViewSize, boardFrame: boardFrame,
                shows: (showsGuide, showsBanner)
            )
        }
        return ZStack {
            VStack(spacing: 8) {
                // The section includes the inset, so its frame spans the
                // rail too and Up from the rail reaches the top bar.
                topBar(layout: hudLayout, barWidth: hudWidth - railInset)
                    .padding(.leading, railInset)
                    .tvTopBarFocusSection()
                    // A banner slides in from behind the bar, not over it.
                    .zIndex(1)
                if bannerGoesUnder {
                    noticeUnderGuide(layout: layout) { row($0, false) }
                } else {
                    row(true, bannerFitsColumn)
                }
            }
            if !bannerGoesUnder, !bannerFitsColumn, showsWideBanner(layout: layout) {
                wideBanner.padding(.leading, trayInset > 0 ? railInset + trayInset : 0)
            }
            // A ghost keeps its bar over route mode, so it can still be cancelled.
            if let authoring = session.routeAuthoring, !replacesBuildControls(layout: layout) {
                VStack {
                    // Some map stays free above the panel for the next tap.
                    Spacer(minLength: layout.isCompactHeight ? 56 : 120)
                    RouteAuthoringOverlay(session: session, authoring: authoring, isCompactHeight: layout.isCompactHeight)
                        .tvFocusSection()
                }
                .panelTransition(.slide(.bottom))
            } else {
                bottomControls(screen: HUDScreen(size: worldViewSize, insets: insets, layout: layout), railInset: railInset)
                    .narrowPadBuildKeys(session: session, layout: layout)
                    // A drawer animates on its category; the tray only as it opens and closes.
                    .panelAnimation(value: layout.isPhone ? nil : session.buildRail.openDrawer)
                    .panelAnimation(value: layout.isPhone && session.buildRail.openDrawer != nil)
            }
        }
        .placementBarSwap(
            session.hud, layout: layout, isShowing: replacesBuildControls(layout: layout),
            controlsHeight: session.hud.bottomControlsHeight
        )
        .panelAnimation(value: session.routeAuthoring != nil)
        .panelAnimation(value: session.visibleUndoPill != nil)
        .recordingHUDMeasurements(in: session.hud)
        // VoiceOver would read it over the title.
        .announcingBanners(session.isUnderTitle ? nil : session.banner)
        .timingKeptNotice(of: session)
    }

    /// The HUD's top row with the session banner under its First steps card, or in the card's place.
    private func noticeUnderGuide(layout: HUDLayout, @ViewBuilder row: @escaping (_ showsGuide: Bool) -> some View) -> some View {
        // Over the gap between two banners the next one holds its room, unseen, so the card stays away.
        let coming = session.comingBanner
        let hasNotice = session.banner != nil || coming != nil
        let notice = NoticeUnderGuide(hasNotice: hasNotice, row: row) {
            sessionBanner
            if let coming { SessionBannerView(banner: coming).hidden() }
        }
        return notice
            .frame(maxHeight: .infinity, alignment: .top)
            .shieldingGuideCard(
                Bindable(session.hud).guideShield,
                isDue: session.banner != nil && session.guideCard != nil && !layout.showsGuideCapsule(session.hud)
            )
            .padding(.bottom, hasNotice ? SessionBannerLayout.bottomInset(controlsHeight: session.hud.bottomControlsHeight) : 0)
            .panelAnimation(presenceOf: session.banner)
    }

    /// What stands under the top bar: the left column beside the trailing one.
    private func topRow(
        layout: HUDLayout, hudWidth: CGFloat, worldViewSize: CGSize, boardFrame: CGRect?,
        shows: (guide: Bool, banner: Bool)
    ) -> some View {
        let trayInset = trayInset(layout: layout, screenWidth: worldViewSize.width)
        return HUDTopRow(isGuideFolded: shows.guide && layout.showsGuideCapsule(session.hud)) {
            leftColumn(
                layout: layout, hudWidth: hudWidth - trayInset, showsFirstSteps: session.guideCard != nil,
                showsBanner: shows.banner
            )
            // The event chip is the column's one control: Left and Right reach it, the section
            // being as tall as the screen. Under a building's card it ends with the column's
            // content: the remote cannot reach what a section lies over, such as the market.
            .frame(maxHeight: session.isBuildingCardOpen ? nil : .infinity, alignment: .top)
            .hudFocusSection(.leftColumn)
            .frame(maxHeight: .infinity, alignment: .top)
            .panelAnimation(presenceOf: session.banner)
        } right: {
            rightColumn(layout: layout, worldViewSize: worldViewSize, boardFrame: boardFrame, showsGuide: shows.guide)
        }
        .padding(.leading, layout.railInset + trayInset)
        .panelAnimation(value: trayInset)
    }

    /// The event chip, the stocks tray and, where it fits, the session banner.
    private func leftColumn(layout: HUDLayout, hudWidth: CGFloat, showsFirstSteps: Bool, showsBanner: Bool) -> some View {
        VStack(spacing: 8) {
            EventChipView(chip: session.hud.eventChip, layout: layout) {
                session.replaySeasonalWarning(animated: !reduceMotion)
            }
            // The iPhone shows its stocks in a panel at the bottom.
            if !layout.isPhone {
                StocksTrayView(
                    hud: session.hud,
                    layout: layout,
                    maxWidth: MinimapLayout.trayColumnWidth(
                        hudWidth: hudWidth, layout: layout, showsMinimap: showsCornerMinimap,
                        showsFirstSteps: showsFirstSteps
                    )
                )
            }
            if showsBanner {
                sessionBanner.padding(.top, 4)
            }
            PerfOverlayView(session: session)
        }
        .frame(maxWidth: .infinity)
    }

    /// On an upright iPhone the banner goes under the guide card.
    func noticeGoesUnderGuide(layout: HUDLayout) -> Bool {
        SessionBannerLayout.goesUnderGuide(layout: layout, showsFirstSteps: session.guideCard != nil)
    }

    /// On a short screen the opened guide card reaches the minimap's corner.
    func minimapStepsAside(layout: HUDLayout) -> Bool {
        MinimapLayout.stepsAside(
            for: layout, showsFirstSteps: session.guideCard != nil,
            isFirstStepsExpanded: session.hud.isFirstStepsExpanded
        )
    }

    /// Whether the left column is wide enough for a session banner.
    func bannerFitsColumn(layout: HUDLayout, hudWidth: CGFloat) -> Bool {
        SessionBannerLayout.fitsColumn(width: MinimapLayout.trayColumnWidth(
            hudWidth: hudWidth, layout: layout, showsMinimap: showsCornerMinimap,
            showsFirstSteps: session.guideCard != nil, isFirstStepsExpanded: session.hud.isFirstStepsExpanded
        ))
    }

    /// The left column is the HUD less the rail and whatever takes the right
    /// column (the open first-steps card or a top-right minimap). Under
    /// `SessionBannerLayout.minWidth` it would squeeze a banner over the
    /// inspector, so the banner spans the HUD above the build controls
    /// instead, as on an iPhone SE with the first-steps card open.
    private func showsWideBanner(layout: HUDLayout) -> Bool {
        SessionBannerLayout.showsWide(
            placement: layout.placement, drawerOpen: session.buildRail.openDrawer != nil, isPhone: layout.isPhone
        )
    }

    private func trayInset(layout: HUDLayout, screenWidth: CGFloat) -> CGFloat {
        let isShowing = session.buildRail.openDrawer != nil && !session.isGameOver && !replacesBuildControls(layout: layout)
        return BuildTrayLayout.columnInset(layout: layout, isOpen: isShowing, screenWidth: screenWidth)
    }

    /// What closes the drawer or the iPhone's tray, and the first hint that an open tray answers.
    func handlingBuildPanels(_ content: some View) -> some View {
        content
            .onChange(of: isAnySheetPresented) { _, presented in
                session.isUnderSheet = presented
                if presented { session.buildRail.sheetOpened(in: session, isPhone: session.showsPhonePanels) }
            }
            .onChange(of: session.isChoosingBuilding) { _, choosing in
                if !choosing { session.buildRail.choosingEnded(in: session) }
            }
            .touchPlacementDialogs(
                session: session,
                isTrayOpen: session.showsPhonePanels && session.buildRail.openDrawer != nil,
                hintInset: CoachmarkLayout.bottomInset(idiom: session.panelIdiom, controlsHeight: session.hud.bottomControlsHeight)
            )
    }

    /// The build rail or dock, or on iPhone the thumb bar.
    @ViewBuilder
    private func buildBar(layout: HUDLayout) -> some View {
        if layout.isPhone {
            ThumbBarView(session: session, layout: layout)
        } else {
            BuildRailView(session: session, rail: Bindable(session).buildRail, layout: layout)
        }
    }

    /// The open drawer, or on iPhone the tray.
    @ViewBuilder
    private func buildPanel(layout: HUDLayout, screenWidth: CGFloat, availableHeight: CGFloat = .infinity) -> some View {
        if layout.isPhone {
            BuildTrayView(session: session, rail: Bindable(session).buildRail, layout: layout, screenWidth: screenWidth)
        } else {
            BuildDrawerView(session: session, rail: Bindable(session).buildRail, layout: layout, availableHeight: availableHeight)
        }
    }

    private var wideBanner: some View {
        VStack {
            Spacer()
            sessionBanner
                .bannerStandsAlongBottom()
                .padding(.bottom, SessionBannerLayout.bottomInset(controlsHeight: session.hud.bottomControlsHeight))
        }
        .panelAnimation(presenceOf: session.banner)
    }

    private var sessionBanner: some View {
        SessionBannerView(
            banner: session.banner,
            onResume: session.heldCard == nil ? nil : { session.dismissHeldCard() },
            isLarge: session.isShowingKeptNotice
        )
    }

    /// The trailing column under the top bar: the minimap in the dock
    /// layout, the first-steps card and the order board.
    private func rightColumn(layout: HUDLayout, worldViewSize: CGSize, boardFrame: CGRect?, showsGuide: Bool) -> some View {
        let card = session.guideMakesWay(for: layout) ? nil : session.guideCard
        return VStack(alignment: .trailing, spacing: 8) {
            if MinimapLayout.corner(for: layout) == .topTrailing {
                minimap(layout: layout, worldViewSize: worldViewSize)
            }
            if showsGuide, let card {
                FirstStepsCardView(
                    guide: card, layout: layout, hud: session.hud, onExpand: session.expandFirstSteps,
                    onRow: { session.follow($0, animated: !reduceMotion) },
                    onFold: session.hud.foldFirstSteps
                )
                .measuringGuideCard()
                // Folded, the card shrinks toward its capsule's corner.
                .panelTransition(layout.showsGuideCapsule(session.hud) ? .fade : .fold)
                .id(layout.showsGuideCapsule(session.hud))
                .padding(.bottom, boardFrame == nil ? guideCardInset(layout: layout) : 0)
            }
            if let boardFrame {
                let isShort = OrderBoardLayout.isShort(layout)
                OrdersBoardColumn(session: session, frame: boardFrame, isTV: layout.idiom == .tv, isShort: isShort)
                    .panelTransition(.slide(.trailing))
            }
        }
        .tvFocusSection()
        .panelAnimation(value: card == nil)
        .panelAnimation(value: layout.showsGuideCapsule(session.hud))
        .panelAnimation(value: boardFrame != nil)
    }

    /// What the opened guide card leaves free below it, so its last line scrolls clear of the
    /// build controls. A notice under the card already stands clear of them.
    private func guideCardInset(layout: HUDLayout) -> CGFloat {
        guard layout.placement == .bottomDock, !layout.showsGuideCapsule(session.hud),
              !(noticeGoesUnderGuide(layout: layout) && session.banner != nil)
        else { return 0 }
        return SessionBannerLayout.bottomInset(controlsHeight: session.hud.bottomControlsHeight)
    }

    @ViewBuilder
    private func topBar(layout: HUDLayout, barWidth: CGFloat) -> some View {
        let pill = StatusPillView(hud: session.hud, session: session, layout: layout) { session.togglePause() }
        if layout.isPhone {
            PhoneTopBar(row: pill, menus: phoneMenus(layout: layout, barWidth: barWidth))
                .hudChromeTypeSize()
        } else {
            UnfoldedTopBar(idiom: layout.idiom, pill: pill, menus: menuButtons(layout: layout))
                .hudChromeTypeSize()
        }
    }

    /// The undo button sits directly above the tool strip, on every screen. The
    /// banners stand above it, so they move neither, and nothing along the
    /// bottom overlaps them.
    func bottomStack(layout: HUDLayout) -> some View {
        VStack(spacing: 8) {
            PlacementRejectionBanner(hud: session.hud)
            if let banner = session.routeBanner {
                RouteBannerView(banner: banner) { session.followShip() } onUndo: { session.undoHomeRoute() }
                    .panelTransition(.slide(.bottom))
            } else if let note = session.shownNote {
                SailingNoteView(note: note) { session.acceptNote(animated: !reduceMotion) } onDismiss: { session.dismissNote() }
                    .panelTransition(.slide(.bottom))
            }
            UndoPillView(session: session)
            #if os(tvOS)
            if let tvRemote { UndoHoldLabel(remote: tvRemote) }
            #endif
            if BuildTrayLayout.showsToolStrip(
                drawerOpen: session.buildRail.openDrawer != nil, isPhone: layout.isPhone,
                showsGuide: session.firstStepsGuide != nil
            ) {
                ToolStripView(session: session, idiom: layout.idiom)
            }
            // The iPhone's bar takes the build controls' place; elsewhere it stands above them.
            if !layout.isPhone, session.pendingRoadGap != nil {
                PlacementBarHost(session: session)
                    .frame(width: PlacementBarLayout.landscapeWidth)
                    .tvFocusSection()
            }
        }
        .panelAnimation(value: session.routeBanner != nil || session.shownNote != nil)
    }

    @ViewBuilder
    func buildControls(layout: HUDLayout, railInset: CGFloat, worldViewSize: CGSize) -> some View {
        switch layout.placement {
        case .leftRail:
            // A short landscape screen has no room for a tall drawer beside the rail under the
            // status pill: the drawer starts below the top bar and shortens to what is left.
            let topBand = layout.isCompactHeight ? layout.controlHeight + 8 : 0
            GeometryReader { proxy in
                HStack(alignment: .center, spacing: 8) {
                    buildBar(layout: layout)
                    buildPanel(layout: layout, screenWidth: worldViewSize.width, availableHeight: proxy.size.height - topBand)
                        .padding(.top, topBand)
                        .frame(maxHeight: layout.isCompactHeight ? .infinity : nil)
                }
                // Only as large as the rail and its drawer: a section that
                // reaches the top of the screen leaves no top bar above it for
                // Up to go to, and one that reaches across takes Up from the
                // building's card.
                .hudFocusSection(.buildRail)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            VStack {
                Spacer()
                // The minimap shares the bottom row, so the tool strip and
                // the rejection banner stay left of it.
                HStack(alignment: .bottom, spacing: 8) {
                    bottomStack(layout: layout).measuringPlacementControls().frame(maxWidth: .infinity)
                    if layout.isPhone {
                        StocksPanelView(session: session, layout: layout).padding(.top, topBand)
                    }
                    if !Self.minimapYields(to: session.phonePanel, layout: layout) {
                        minimap(layout: layout, worldViewSize: worldViewSize)
                    }
                }
                .measuringBottomControls()
            }
            .padding(.leading, railInset + trayInset(layout: layout, screenWidth: worldViewSize.width))
        case .bottomDock:
            VStack(spacing: 8) {
                Spacer()
                VStack(spacing: 8) {
                    // The iPhone's strip sits above the tray, so arming a tool does not move the tray.
                    if layout.isPhone {
                        bottomStack(layout: layout)
                        StocksPanelView(session: session, layout: layout)
                    }
                    buildPanel(layout: layout, screenWidth: worldViewSize.width)
                    VStack(spacing: 8) {
                        if !layout.isPhone { bottomStack(layout: layout) }
                        buildBar(layout: layout)
                            .tvFocusSection()
                    }
                    .measuringPlacementControls()
                }
                .measuringBottomControls()
            }
        }
    }

    /// Whether the corner minimap shows: never on Apple TV, which has the
    /// overview instead. Spec: `platform-shells` / Minimap toggle.
    var showsCornerMinimap: Bool {
        #if os(tvOS)
        false
        #else
        showsMinimap
        #endif
    }

    /// The stocks panel takes the minimap's corner beside the iPhone's rail; the player's choice to
    /// show the minimap stays. Spec: `platform-shells` / The corner minimap yields on iPhone.
    static func minimapYields(to panel: PhonePanelSlot, layout: HUDLayout) -> Bool {
        layout.isPhone && layout.placement == .leftRail && panel == .stocks
    }

    @ViewBuilder
    private func minimap(layout: HUDLayout, worldViewSize: CGSize) -> some View {
        #if !os(tvOS)
        if showsCornerMinimap {
            // Hidden in place, not removed, so the tool strip beside it does not move under the card.
            let isAside = minimapStepsAside(layout: layout)
            MinimapCard(session: session, layout: layout, worldViewSize: worldViewSize)
                .opacity(isAside ? 0 : 1)
                .allowsHitTesting(!isAside)
                .accessibilityHidden(isAside)
                .panelAnimation(value: isAside)
                .panelTransition(.fade)
        }
        #endif
    }

    /// The tile whose building the inspector callout shows.
    var inspectedTile: TileCoordinate? {
        session.selectedTool == .inspect ? session.selectedTile : nil
    }

    /// The inspector callout for the selected building, while inspecting.
    /// It rises in, and glides when another tile is inspected; its text swaps at once.
    var inspectorCallout: some View {
        ZStack { inspectorCalloutContent }
            .panelAnimation(value: inspectedTile)
    }

    @ViewBuilder
    private var inspectorCalloutContent: some View {
        if let tile = session.cardTile, session.selectsCard {
            let inspector = session.inspector
            GeometryReader { proxy in
                InspectorCalloutView(
                    session: session,
                    viewModel: inspector,
                    tile: tile,
                    layout: session.hudLayout(HUDMetrics.layout(for: proxy.size), showsBoard: false),
                    showsMinimap: showsCornerMinimap,
                    isExpanded: Bindable(session).inspectorExpanded
                )
                .tvFocusSection()
            }
            .panelTransition(.rise)
        }
    }
}
