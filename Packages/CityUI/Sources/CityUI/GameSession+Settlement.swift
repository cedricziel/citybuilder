import CityCore
import Foundation
import QuartzCore

/// Spec: `platform-shells` / The offer stands on the island, The voyage can be called back in one
/// tap.
extension GameSession {
    /// The card of the selected island to settle, while inspecting.
    var settlementCard: SettlementCard? {
        guard let tile = cardTile, let island = world.islandID(at: tile) else { return nil }
        return SettlementCard.make(island: island, world: world, speed: speed, news: settlementNews)
    }

    /// On a low screen there is no room for the goal card beside an island's card.
    func guideMakesWay(for layout: HUDLayout) -> Bool {
        layout.isCompactHeight && settlementCard != nil
    }

    /// The card's button. It does nothing while the order waits or the till is short.
    func sendSettlers() {
        guard let card = settlementCard, case let .offer(offer) = card.content, offer.canSend else { return }
        enqueue(.settleIsland(card.island))
    }

    /// From the voyage's card or the ship's row.
    func recallSettlers() {
        guard world.settlerVoyage != nil, !world.pendingCommands.contains(.recallSettlers) else { return }
        enqueue(.recallSettlers)
        refreshShipsList()
    }

    /// The goal card's line and "Ships & islands" lead here: the island comes into view with its card.
    func showOffer(of island: IslandID, animated: Bool) {
        guard let site = world.settlementSite(on: island) else { return }
        isRoutesPresented = false
        clearTool()
        selectedTile = site
        showSelectedIsland(animated: animated)
    }

    func followSettlers(now: TimeInterval = CACurrentMediaTime()) {
        guard let ship = world.settlerVoyage?.shipID else { return }
        selectedTile = nil
        follow(ship, now: now)
    }

    /// The card's cross, and "Good" on the settlers' return.
    func dismissSettlementCard() {
        if case .back = settlementCard?.content { settlementNews = nil }
        selectedTile = nil
    }

    /// A selected island to settle comes into view.
    func showSelectedIsland(animated: Bool) {
        guard let card = settlementCard, let site = world.settlementSite(on: card.island) else { return }
        centerCamera(onX: Double(site.x), y: Double(site.y), animated: animated)
    }

    /// The return of the settlers is told on their island: at once when nothing else is
    /// selected, else when the player looks there.
    func noteSettlementEvents(in events: [WorldEvent]) {
        for event in events {
            guard case let .settlersReturned(island, refund, _) = event else { continue }
            settlementNews = SettlementNews(island: island, paid: refund)
            if selectedTool == .inspect, selectedTile == nil {
                selectedTile = world.settlementSite(on: island)
            }
        }
    }

    /// Forgets the news of a return once its card was left.
    func leaveSettlementNews(at oldTile: TileCoordinate?) {
        guard let news = settlementNews, let oldTile, world.islandID(at: oldTile) == news.island,
              selectedTile.flatMap({ world.islandID(at: $0) }) != news.island
        else { return }
        settlementNews = nil
    }
}
