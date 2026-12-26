import SwiftUI

/// An iPad window narrower than `HUDLayout.narrowPadWidth` takes the iPhone's layout, and gives it
/// back when widened. Spec: `platform-shells` / A narrow iPad window uses the iPhone layout.
extension GameSession {
    /// Follows the root view's layout. A resize keeps the tool, the open sheet and the waiting
    /// building, and places nothing.
    func adopt(_ layout: HUDLayout) {
        ordersReplaceInspector = OrderBoardLayout.replacesInspector(layout: layout)
        confirmsRoadDemolish = layout.isPhone
        ordersFoldIntoMore = layout.foldsMenus
        notes.guideFolds = layout.collapsesFirstSteps
        guard showsPhonePanels != layout.isPhone else { return }
        showsPhonePanels = layout.isPhone
        if layout.isPhone {
            adoptPhonePanels()
        } else {
            adoptPadPanels()
        }
        // What the other layout holds back waits, and what it doesn't shows.
        holdOrShowBanners()
    }

    /// The idiom whose panels, sheets and hints the HUD shows.
    var panelIdiom: HUDIdiom {
        showsPhonePanels ? .phone : HUDMetrics.idiom
    }

    /// The open drawer becomes the tray, and the rest keeps to one panel at a time.
    private func adoptPhonePanels() {
        if buildRail.openDrawer != nil {
            // An open board stays: on iPhone it is a sheet over the tray.
            let boardWasOpen = isOrdersPresented
            withBuildRail { $0.turnDrawerIntoTray(in: self) }
            isOrdersPresented = boardWasOpen
        }
        if selectsBuilding || selectedTool != .inspect { hud.closeStocksTray() }
        if phonePanel != .none || isPlacementPending { hud.collapseFirstSteps() }
        closeRivalStocks()
        noteStocksPanelGoods()
    }

    private func adoptPadPanels() {
        // The iPad has no bar to go back to, so choosing another building ends.
        if isChoosingBuilding {
            keepPendingBuilding()
            withBuildRail { $0.choosingEnded(in: self) }
        }
        // A drawer would open over a waiting building.
        if !isPlacementPending {
            withBuildRail { $0.turnTrayIntoDrawer() }
        } else {
            withBuildRail { $0.close() }
            hud.collapseFirstSteps()
        }
    }

    /// The layout the HUD draws in. The open board takes the card's column, and on touch a building
    /// that waits for confirmation may stand under the card: both leave First steps its capsule.
    func hudLayout(_ layout: HUDLayout, showsBoard: Bool) -> HUDLayout {
        let mayCoverBuilding = layout.idiom.isTouch && isPlacementPending
        return showsBoard || mayCoverBuilding || hud.isFirstStepsFolded ? layout.withFirstStepsCollapsed : layout
    }

    /// The orders sheet. A resize that turns it into the column takes it down, which is not a close.
    func ordersSheetBinding(presentation: OrderBoardLayout.Presentation) -> Binding<Bool> {
        Binding(
            get: { self.isOrdersPresented && presentation == .sheet },
            set: { if !$0, presentation == .sheet { self.isOrdersPresented = false } }
        )
    }

    /// The demolish alert. Narrowing hands its question to the card, which is not an answer.
    var demolishAlertBinding: Binding<Bool> {
        Binding(
            get: { self.demolishRequest != nil && !self.showsPhonePanels },
            set: { if !$0, !self.showsPhonePanels { self.cancelDemolish() } }
        )
    }
}

// MARK: - Build keys

extension GameSession {
    /// The rail's keys, for the thumb bar that stands in its place.
    static let buildKeys: [(key: Character, item: ThumbBarItem)] =
        BuildCategory.allCases.map { ($0.hotkey, ThumbBarItem.category($0)) }
            + [(BuildRailModel.roadHotkey, .road), (BuildRailModel.demolishHotkey, .demolish)]

    /// A category key opens the tray there or, pressed again, closes it. Over a waiting building it
    /// opens the tray as the bar's picture does.
    func pressBuildKey(_ item: ThumbBarItem) {
        guard !isThumbBarItemDisabled(item), demolishRequest == nil, routeAuthoring == nil else { return }
        guard case let .category(category) = item else {
            return tapThumbBar(item, holdsEarlyTaps: false)
        }
        if showsPendingBar {
            withBuildRail { $0.chooseAnother(in: self) }
        } else if buildRail.openDrawer != nil, buildRail.highlightedCategory(armed: selectedTool) == category {
            return tapThumbBar(.done, holdsEarlyTaps: false)
        }
        tapThumbBar(item, holdsEarlyTaps: false)
    }
}

/// Keeps the rail's keys working with a hardware keyboard while the thumb bar is up.
private struct BuildKeys: View {
    let session: GameSession

    var body: some View {
        ZStack {
            ForEach(GameSession.buildKeys, id: \.key) { entry in
                Button { session.pressBuildKey(entry.item) } label: { EmptyView() }
                    .hotkey(KeyEquivalent(entry.key))
            }
        }
        .opacity(0)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

extension View {
    /// Only in a narrow iPad window: an iPhone's layout is as it was.
    func narrowPadBuildKeys(session: GameSession, layout: HUDLayout) -> some View {
        background {
            if layout.isNarrowPad { BuildKeys(session: session) }
        }
    }
}
