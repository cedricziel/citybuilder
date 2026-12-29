import CityCore

public extension GameSession {
    /// Advance the simulation one tick, then show and sound it. Reachable
    /// from tests. While `isPaused == true` the call is a no-op so the world,
    /// snapshot, and audio events stay frozen.
    func step() {
        advance(ticks: 1)
    }

    /// One firing of the 10 Hz timer: `speed` ticks. The undo offer counts
    /// firings, so speed does not shorten it.
    func timerFired() {
        guard !isUnderTitle, !isOutOfSight else { return }
        ageRouteBanner()
        ageSailingNote()
        audioPauseConsumer?(isStandingStill)
        advance(ticks: speed.rawValue)
        advanceUndoClock()
    }

    /// Runs up to `ticks` ticks, then refreshes the HUD from one snapshot of
    /// the last and drains their events into the `audioEventConsumer`. No
    /// frame can draw between the ticks, so none needs a snapshot of its own.
    private func advance(ticks: Int) {
        var events: [WorldEvent] = []
        var ticked = false
        for _ in 0 ..< ticks {
            guard !isStandingStill else { break }
            let result = world.tick()
            lastTickNanos = result.metrics.wallClockNanoseconds
            noteBannerEvents(in: result.events)
            events += result.events
            ticked = true
        }
        guard ticked else { return }
        noteHomeRouteOrder()
        boardPlaces?.follow(world)
        noteSailingEvents(in: events)
        noteSettlementEvents(in: events)
        noteCommittedRoute()
        refreshSailingCard()
        refreshFirstSteps()
        offerRoad()
        refreshRoadGap()
        refreshMarket()
        noteIdleGoods()
        let snapshot = snapshot
        noteDistantHouses(in: snapshot)
        noteBuildingProblems(in: snapshot)
        hud.apply(snapshot)
        closeRivalStocks()
        noteStocksPanelGoods()
        presentSailingNote(in: snapshot)
        routeList.snapshot = snapshot
        refreshShipsList()
        routeAuthoring?.snapshot = snapshot
        refreshRoutePorts()
        minimap.apply(snapshot)
        // Push the snapshot to audio before the matching events so the
        // coordinator's primaryEntityID → tile resolution sees these ticks'
        // building positions, not the prior ones'.
        audioSnapshotConsumer?(snapshot)
        audioEventConsumer?(events)
        refreshUndoPill()
        notifyAutosaveHooks(after: events)
    }
}
