// Which banner has the slot, and which wait for it.

extension GameSession {
    /// A banner shows, or waits while one shows: one at a time, each once.
    /// An urgent one ("Fire!") goes ahead of the others, and a newer urgent
    /// one with the same title takes the place of the one waiting.
    /// A banner that goes stale at `expiringAt` (an order offer that lapses)
    /// is dropped if it is still waiting then.
    func show(expiringAt expiry: UInt64? = nil, _ banner: SessionBanner, isUrgent: Bool = false) {
        guard bannerState?.banner != banner || !isBannerShowing, !bannerQueue.contains(where: { $0.banner == banner }) else { return }
        if isUrgent {
            bannerQueue.removeAll { $0.isUrgent && $0.banner.title == banner.title }
        }
        let place = isUrgent ? bannerQueue.firstIndex { !$0.isUrgent } ?? bannerQueue.endIndex : bannerQueue.endIndex
        bannerQueue.insert(QueuedBanner(banner: banner, isUrgent: isUrgent, expiresAtTick: expiry), at: place)
        if bannerQueue.count > Self.bannerQueueLimit, let oldest = bannerQueue.firstIndex(where: { !$0.isUrgent }) {
            bannerQueue.remove(at: oldest)
        }
        if !isQueueingTickBanners {
            showNextBanner()
        }
    }

    /// The next waiting banner, once the one before has hidden and the gap passed.
    func showNextBanner() {
        let free = bannerState.map { world.tickCount >= $0.hidesAtTick + Self.bannerGapTicks } ?? true
        bannerQueue.removeAll { $0.expiresAtTick.map { world.tickCount >= $0 } ?? false }
        guard free, let next = nextBannerIndex(at: world.tickCount) else { return }
        present(bannerQueue.remove(at: next))
    }

    /// The banner that takes the slot once the gap after the last one has passed; nil when none is
    /// about to, and in a paused game, where the gap never ends. Spec: `platform-shells` /
    /// The First steps card stays away between two banners.
    var comingBanner: SessionBanner? {
        guard banner == nil, !isPaused, !isBannerShowing, let shown = bannerState else { return nil }
        let free = shown.hidesAtTick + Self.bannerGapTicks
        guard world.tickCount < free else { return nil }
        return nextBannerIndex(at: free).map { bannerQueue[$0].banner }
    }

    /// The first waiting banner that may take the slot at `tick`.
    private func nextBannerIndex(at tick: UInt64) -> Int? {
        bannerQueue.firstIndex { !holds($0) && ($0.expiresAtTick.map { $0 > tick } ?? true) }
    }

    /// Whether `banner` waits. The kept-twice banner has the slot until it was read. On iPhone a
    /// timed banner would also cover the ground a building is being placed on, but one that goes
    /// stale can't wait for that. Behind a sheet it would run out unread; only the market's sheet
    /// shows an urgent one itself. Spec: `platform-shells` / Banners wait while a building is
    /// placed, Banners wait behind sheets.
    func holds(_ banner: QueuedBanner) -> Bool {
        if keptNotice != nil || showsPhonePanels && isPlacementPending && banner.expiresAtTick == nil { return true }
        if banner.isUrgent, showsMarketSheet { return false }
        return isCovered || showsMarketSheet
    }

    /// A placement, a visit to the market or a sheet began or ended.
    func holdOrShowBanners() {
        if let shown = bannerState?.queued, holds(shown) { requeueShownBanner() }
        if !isQueueingTickBanners { showNextBanner() }
    }

    /// Puts the banner on screen back at the front of the queue.
    func requeueShownBanner() {
        guard let shown = bannerState?.queued, isBannerShowing else { return }
        bannerQueue.insert(shown, at: 0)
        bannerState = nil
    }

    func present(_ next: QueuedBanner) {
        bannerState = ShownBanner(queued: next, hidesAtTick: world.tickCount + Self.bannerTicks)
    }

    var isBannerShowing: Bool {
        bannerState.map { world.tickCount < $0.hidesAtTick } ?? false
    }

    /// A banner shows or waits, so a hint should hold back.
    var isBannerBusy: Bool {
        isBannerShowing || !bannerQueue.isEmpty
    }
}

/// A banner waiting for the slot.
struct QueuedBanner {
    let banner: SessionBanner
    /// "Fire!" goes ahead of the others.
    let isUrgent: Bool
    /// The tick it goes stale at, such as an order offer's end; nil for never.
    let expiresAtTick: UInt64?
}

/// The banner in the slot.
struct ShownBanner {
    let queued: QueuedBanner
    let hidesAtTick: UInt64

    var banner: SessionBanner {
        queued.banner
    }
}
