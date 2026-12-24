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
                showsFirstSteps: session.firstStepsGuide != nil
            )
            : nil
        let layout = boardFrame == nil ? hudLayout : hudLayout.withFirstStepsCollapsed
        let railInset = layout.railInset
        let firstStepsGuide = session.firstStepsGuide
        let bannerFitsColumn = bannerFitsColumn(layout: layout, hudWidth: hudWidth)
        return ZStack {
            VStack(spacing: 8) {
                // The section includes the inset, so its frame spans the
                // rail too and Up from the rail reaches the top bar.
                topBar(layout: hudLayout)
                    .padding(.leading, railInset)
                    .tvFocusSection()
                HStack(alignment: .top, spacing: 8) {
                    VStack(spacing: 8) {
                        DateChipView(
                            hud: session.hud, layout: layout, hudWidth: hudWidth, showsFirstSteps: firstStepsGuide != nil
                        )
                        EventChipView(chip: session.hud.eventChip, layout: layout) {
                            session.replaySeasonalWarning(animated: !reduceMotion)
                        }
                        StocksTrayView(
                            hud: session.hud,
                            layout: layout,
                            maxWidth: MinimapLayout.trayColumnWidth(
                                hudWidth: hudWidth, layout: layout, showsMinimap: showsCornerMinimap,
                                showsFirstSteps: firstStepsGuide != nil
                            )
                        )
                        if bannerFitsColumn {
                            sessionBanner.padding(.top, 4)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity)
                    // The event chip is the column's one control: Left and Right reach it.
                    .tvFocusSection()
                    .panelAnimation(presenceOf: session.banner)
                    rightColumn(layout: layout, worldViewSize: worldViewSize, boardFrame: boardFrame)
                }
                .padding(.leading, railInset)
            }
            if !bannerFitsColumn, showsWideBanner(layout: layout) { wideBanner }
            // A ghost keeps its bar over route mode, so it can still be cancelled.
            if let authoring = session.routeAuthoring, !showsPlacementBar(layout: layout) {
                VStack {
                    Spacer()
                    RouteAuthoringOverlay(session: session, authoring: authoring)
                        .tvFocusSection()
                }
                .panelTransition(.slide(.bottom))
            } else {
                bottomControls(layout: layout, railInset: railInset, worldViewSize: worldViewSize)
                    .panelAnimation(value: buildRail.openDrawer)
            }
        }
        .placementBarSwap(session.hud, layout: layout, isShowing: showsPlacementBar(layout: layout), controlsHeight: bottomControlsHeight)
        .panelAnimation(value: session.routeAuthoring != nil)
        .onPreferenceChange(BottomControlsHeightKey.self) { bottomControlsHeight = $0 }
        .recordingHUDMeasurements(in: session.hud)
    }

    /// Whether the left column is wide enough for a session banner.
    private func bannerFitsColumn(layout: HUDLayout, hudWidth: CGFloat) -> Bool {
        SessionBannerLayout.fitsColumn(width: MinimapLayout.trayColumnWidth(
            hudWidth: hudWidth, layout: layout, showsMinimap: showsCornerMinimap, showsFirstSteps: session.firstStepsGuide != nil
        ))
    }

    /// The left column is the HUD less the rail and whatever takes the right
    /// column (the open first-steps card or a top-right minimap). Under
    /// `SessionBannerLayout.minWidth` it would squeeze a banner over the
    /// inspector, so the banner spans the HUD above the build controls
    /// instead, as on an iPhone SE with the first-steps card open.
    private func showsWideBanner(layout: HUDLayout) -> Bool {
        SessionBannerLayout.showsWide(placement: layout.placement, drawerOpen: buildRail.openDrawer != nil)
    }

    private var wideBanner: some View {
        VStack {
            Spacer()
            sessionBanner
                .padding(.bottom, SessionBannerLayout.bottomInset(controlsHeight: bottomControlsHeight))
        }
        .panelAnimation(presenceOf: session.banner)
    }

    private var sessionBanner: some View {
        SessionBannerView(
            banner: session.banner,
            onResume: session.deficitHint == nil || session.isGameOver ? nil : { session.dismissDeficitHint() }
        )
    }

    /// The trailing column under the top bar: the minimap in the dock
    /// layout, the first-steps card and the order board.
    private func rightColumn(layout: HUDLayout, worldViewSize: CGSize, boardFrame: CGRect?) -> some View {
        let guide = session.firstStepsGuide
        return VStack(alignment: .trailing, spacing: 8) {
            if MinimapLayout.corner(for: layout) == .topTrailing {
                minimap(layout: layout, worldViewSize: worldViewSize)
            }
            if let guide {
                FirstStepsCardView(guide: guide, layout: layout) { session.hideFirstSteps() }
                    .panelTransition(.fade)
            }
            if let boardFrame {
                OrdersBoardColumn(session: session, frame: boardFrame, isTV: layout.idiom == .tv)
                    .panelTransition(.slide(.trailing))
            }
        }
        .tvFocusSection()
        .panelAnimation(value: guide == nil)
        .panelAnimation(value: boardFrame != nil)
    }

    @ViewBuilder
    private func topBar(layout: HUDLayout) -> some View {
        let pill = StatusPillView(hud: session.hud, session: session, layout: layout) { session.togglePause() }
            .fixedSize()
        if layout.foldsMenus {
            HStack(alignment: .top, spacing: 8) {
                pill
                Spacer(minLength: 0)
                moreMenu
            }
            .hudChromeTypeSize()
        } else {
            HStack(alignment: .top, spacing: 8) {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                pill
                menuButtons(layout: layout).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .hudChromeTypeSize()
        }
    }

    /// The rejection banner sits directly above the tool strip.
    private func bottomStack(layout: HUDLayout) -> some View {
        VStack(spacing: 8) {
            PlacementRejectionBanner(hud: session.hud)
            if buildRail.openDrawer == nil {
                ToolStripView(session: session, idiom: layout.idiom)
            }
        }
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
                    BuildRailView(session: session, rail: $buildRail, layout: layout)
                    BuildDrawerView(
                        session: session, rail: $buildRail, layout: layout,
                        availableHeight: proxy.size.height - topBand
                    )
                    .padding(.top, topBand)
                    .frame(maxHeight: .infinity)
                    Spacer(minLength: 0)
                }
                .frame(maxHeight: .infinity)
            }
            .tvFocusSection()
            VStack {
                Spacer()
                // The minimap shares the bottom row, so the tool strip and
                // the rejection banner stay left of it.
                HStack(alignment: .bottom, spacing: 8) {
                    bottomStack(layout: layout).measuringPlacementControls().frame(maxWidth: .infinity)
                    minimap(layout: layout, worldViewSize: worldViewSize)
                }
                .measuringBottomControls()
            }
            .padding(.leading, railInset)
        case .bottomDock:
            VStack(spacing: 8) {
                Spacer()
                VStack(spacing: 8) {
                    BuildDrawerView(session: session, rail: $buildRail, layout: layout)
                    VStack(spacing: 8) {
                        bottomStack(layout: layout)
                        BuildRailView(session: session, rail: $buildRail, layout: layout)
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

    @ViewBuilder
    private func minimap(layout: HUDLayout, worldViewSize: CGSize) -> some View {
        #if !os(tvOS)
        if showsCornerMinimap {
            MinimapCard(session: session, layout: layout, worldViewSize: worldViewSize)
                .panelTransition(.fade)
        }
        #endif
    }

    /// The inspector callout for the selected building, while inspecting.
    /// It rises in, and glides when another tile is inspected; its text swaps at once.
    var inspectorCallout: some View {
        ZStack { inspectorCalloutContent }
            .panelAnimation(value: session.selectedTool == .inspect ? session.selectedTile : nil)
    }

    @ViewBuilder
    private var inspectorCalloutContent: some View {
        if session.routeAuthoring == nil, session.selectedTool == .inspect, let tile = session.selectedTile {
            let inspector = session.inspector
            if !inspector.bullets.isEmpty {
                GeometryReader { proxy in
                    InspectorCalloutView(
                        session: session,
                        viewModel: inspector,
                        tile: tile,
                        layout: HUDMetrics.layout(for: proxy.size),
                        showsMinimap: showsCornerMinimap,
                        isExpanded: Bindable(session).inspectorExpanded
                    ) {
                        inspectorActionsButton
                    }
                    .tvFocusSection()
                }
                .panelTransition(.rise)
            }
        }
    }
}

/// The height of the controls along the bottom edge, which a full-width
/// session banner sits above.
struct BottomControlsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    func measuringBottomControls() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: BottomControlsHeightKey.self, value: proxy.size.height)
        })
    }
}

/// The controls under the map that the placement buttons stay above.
struct PlacementControlsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The frames of the panels that the inspector callout stays clear of.
struct HUDPanelFramesKey: PreferenceKey {
    static let defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value += nextValue()
    }
}

extension View {
    /// Keeps what the HUD layer measured, for the views drawn over the map.
    func recordingHUDMeasurements(in hud: HUDViewModel) -> some View {
        onPreferenceChange(PlacementControlsHeightKey.self) { height in
            MainActor.assumeIsolated { hud.placementControlsHeight = height }
        }
        .onPreferenceChange(HUDPanelFramesKey.self) { frames in
            MainActor.assumeIsolated { hud.panelFrames = frames }
        }
    }

    func measuringPlacementControls() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: PlacementControlsHeightKey.self, value: proxy.size.height)
        })
    }

    func measuringHUDPanel() -> some View {
        background(GeometryReader { proxy in
            Color.clear.preference(key: HUDPanelFramesKey.self, value: [proxy.frame(in: .global)])
        })
    }
}
