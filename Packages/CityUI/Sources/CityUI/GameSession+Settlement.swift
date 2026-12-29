import CityCore
import Foundation
import QuartzCore

/// Spec: `platform-shells` / The offer stands on the island, The voyage can be called back in one
/// tap, The landing can be watched.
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
    /// selected, else when the player looks there. Their landing is told in a note.
    func noteSettlementEvents(in events: [WorldEvent]) {
        for event in events {
            switch event {
            case let .settlersReturned(island, refund, _):
                settlementNews = SettlementNews(island: island, paid: refund)
                if selectedTool == .inspect, selectedTile == nil {
                    selectedTile = world.settlementSite(on: island)
                }
            case let .settlersLanded(island, townCenter):
                // The voyage's card makes way for the note.
                if selectedTool == .inspect, let tile = selectedTile, world.islandID(at: tile) == island {
                    selectedTile = nil
                }
                notes.landings.append(Landing(island: island, townCenter: townCenter))
                tellFirst(.landed(island))
            default:
                continue
            }
        }
        followLandings()
    }

    /// "Watch", "Build a port", or "Show me" at a port built already.
    func acceptLandingNote(_ kind: SailingNote.Kind, animated: Bool) {
        if case let .landed(island) = kind {
            watchLanding(on: island, animated: animated)
        } else if case let .yours(island, port) = kind {
            if let port, let building = world.buildings[port] {
                selectAndCenter(building, animated: animated)
            } else {
                openPortTray(on: island, animated: animated)
            }
        }
    }

    /// The camera goes to the town center that is going up.
    private func watchLanding(on island: IslandID, animated: Bool) {
        guard let index = notes.landings.firstIndex(where: { $0.island == island }) else { return }
        notes.landings[index].isWatched = true
        guard let center = world.buildings[notes.landings[index].townCenter] else { return }
        centerCamera(on: center, animated: animated)
    }

    /// The build tray at the port, over a free plot of the island.
    func openPortTray(on island: IslandID, animated: Bool) {
        guard let site = world.harbour(on: island) else { return }
        openTray(at: .port, over: site, animated: animated)
    }

    /// "… is yours" follows once the town center stands: at once for a player who
    /// watched or looks there, else when they do.
    private func followLandings() {
        for landing in notes.landings {
            let center = world.buildings[landing.townCenter]
            guard center?.state != .constructing,
                  center == nil || landing.isWatched || isLooking(at: landing.island)
            else { continue }
            notes.landings.removeAll { $0.townCenter == landing.townCenter }
            forget(.landed(landing.island))
            if center != nil { tellFirst(.yours(landing.island, townCenter: landing.townCenter)) }
        }
    }

    /// The island is selected, or in the middle of the screen.
    private func isLooking(at island: IslandID) -> Bool {
        let camera = world.camera
        let middle = TileCoordinate(x: Int(camera.centerX.rounded()), y: Int(camera.centerY.rounded()))
        return [selectedTile, middle].contains { tile in tile.flatMap { world.islandID(at: $0) } == island }
    }

    /// Forgets the news of a return once its card was left.
    func leaveSettlementNews(at oldTile: TileCoordinate?) {
        guard let news = settlementNews, let oldTile, world.islandID(at: oldTile) == news.island,
              selectedTile.flatMap({ world.islandID(at: $0) }) != news.island
        else { return }
        settlementNews = nil
    }
}
