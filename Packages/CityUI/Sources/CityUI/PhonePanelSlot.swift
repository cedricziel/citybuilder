import CityCore

/// The panel in the one place iPhone panels share. Spec: `platform-shells` / One panel at a time
/// on iPhone.
enum PhonePanelSlot: Equatable {
    case none, tray, stocks, callout, toolStrip
}

extension GameSession {
    var phonePanel: PhonePanelSlot {
        if buildRail.openDrawer != nil { return .tray }
        if hud.isStocksTrayOpen { return .stocks }
        if selectedTool != .inspect { return .toolStrip }
        return selectsCard ? .callout : .none
    }

    /// Changes the rail on a copy: the change calls back into the session, which may read it.
    func withBuildRail(_ change: (inout BuildRailModel) -> Void) {
        var rail = buildRail
        change(&rail)
        buildRail = rail
    }

    /// Empties the place for something that opens outside it, or for the stocks. A building
    /// waiting for confirmation keeps its tool.
    func closePhonePanel() {
        withBuildRail { $0.closeTray(in: self) }
        hud.closeStocksTray()
        selectedTile = nil
        if !isPlacementPending { clearTool() }
    }

    /// What a panel or a placement at the bottom puts away. Spec: `platform-shells` / First steps
    /// and orders yield to iPhone panels.
    func yieldToPhonePanel() {
        guard showsPhonePanels else { return }
        hud.collapseFirstSteps()
        isOrdersPresented = false
    }

    /// The island name in the status pill.
    func toggleStocks() {
        if showsPhonePanels, !hud.isStocksTrayOpen {
            closePhonePanel()
            yieldToPhonePanel()
        }
        hud.toggleStocksTray()
        noteStocksPanelGoods()
    }

    /// The iPhone's open panel marks what ran out, from its first frame on.
    func noteStocksPanelGoods() {
        if showsPhonePanels, hud.isStocksTrayOpen { hud.noteGoodsInUse(snapshot) }
    }

    /// The iPhone has no stocks panel on a rival's island.
    func closeRivalStocks() {
        if showsPhonePanels, hud.currentIslandRival != nil { hud.closeStocksTray() }
    }

    /// The First steps capsule.
    func expandFirstSteps() {
        if showsPhonePanels {
            closePhonePanel()
            isOrdersPresented = false
        }
        hud.expandFirstSteps()
    }

    /// The one-time touch hint waits while a building is pending, a route is planned or the
    /// bar asks about a demolish, as their buttons stand where it would, while an opened guide
    /// card or the phone's order board could be under it, and while a card waits for Resume.
    /// Spec: `rendering-2_5d` / First-run coach mark for touch placement.
    var hidesTouchHint: Bool {
        isPlacementPending || routeAuthoring != nil || asksDemolishInBar || heldCard != nil
            || (showsPhonePanels && isOrdersPresented)
            || (guideCard != nil && hud.isFirstStepsExpanded)
    }

    /// The selection a card may stand for: none while a tool is armed or a route is drawn.
    var cardTile: TileCoordinate? {
        routeAuthoring == nil ? inspectedTile : nil
    }

    /// A building or an island to settle is selected. A tap on other empty ground leaves a
    /// selection that no card, ring or button shows, so it must not count as an open panel.
    var selectsCard: Bool {
        selectedTile.flatMap { world.occupiedTiles[$0] }.flatMap { world.buildings[$0] } != nil
            || settlementCard != nil
    }

    /// The selection's card is up.
    var isBuildingCardOpen: Bool {
        cardTile != nil && selectsCard
    }

    /// A tile was selected: its callout takes the place.
    func giveThePlaceToTheCallout() {
        guard showsPhonePanels else { return }
        withBuildRail { $0.closeTray(in: self) }
        hud.closeStocksTray()
        yieldToPhonePanel()
    }
}
