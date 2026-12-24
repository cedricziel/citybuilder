import SwiftUI

/// Another device changed the town in play, so play went on in a copy. Spec:
/// `icloud-sync` / A conflict during play.
struct KeptNotice {
    let town: TownKeptTwice
    let banner: SessionBanner
    let seen: @MainActor (TownKeptTwice) -> Void
}

extension GameSession {
    static let keptNoticeSeconds: TimeInterval = 10

    /// The town's save is now `town.copy`, so the next one is written there.
    /// The banner says so until it has shown for its full time, when `seen`
    /// runs.
    public func townMoved(
        _ town: TownKeptTwice, in saveStore: any SaveStoreFacade, seen: @escaping @MainActor (TownKeptTwice) -> Void
    ) {
        gameID = town.copy
        var details: [UUID: TownDetails] = [:]
        for save in (try? saveStore.listSaves()) ?? [] {
            details[save.gameID] = saveStore.storedDetails(gameID: save.gameID)
        }
        let titles = TownTitles.titles(details, progress: campaignProgress ?? CampaignProgressModel())
        keptNotice = KeptNotice(
            town: town,
            banner: SessionBanner(
                title: GameText.string("title.keptTwice.title"),
                description: GameText.string("banner.keptTwice.text", titles[town.original] ?? "", titles[town.copy] ?? "")
            ),
            seen: seen
        )
        holdOrShowBanners()
    }

    var isShowingKeptNotice: Bool {
        keptNotice != nil && banner == keptNotice?.banner
    }

    /// The banner showed for its full time.
    func keptNoticeSeen() {
        guard let notice = keptNotice else { return }
        keptNotice = nil
        readKeptCopies.insert(notice.town.copy)
        notice.seen(notice.town)
        holdOrShowBanners()
    }
}

/// Counts the banner's time while it can be read: not while the game is
/// paused, covered or in the background.
private struct KeptNoticeTimer: ViewModifier {
    let session: GameSession
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        let isReadable = session.isShowingKeptNotice && !session.isPaused && !session.isUnderSheet && scenePhase == .active
        content.task(id: isReadable) {
            guard isReadable else { return }
            do { try await Task.sleep(for: .seconds(GameSession.keptNoticeSeconds)) } catch { return }
            session.keptNoticeSeen()
        }
    }
}

extension View {
    func timingKeptNotice(of session: GameSession) -> some View {
        modifier(KeptNoticeTimer(session: session))
    }
}
