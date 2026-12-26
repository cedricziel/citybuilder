import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Undo in the shell. Spec: `platform-shells` / Undo after placing.

private let site = TileCoordinate(x: 3, y: 3)
private let road = (0 ..< 3).map { TileCoordinate(x: 3 + $0, y: 10) }

@MainActor
private func makeSession(phone: Bool = true, pad: Bool = false) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 1000
    let session = GameSession(world: world)
    session.showsPhonePanels = phone
    session.undoIdiom = phone ? .phone : (pad ? .pad : .mac)
    session.confirmsBuildingPlacement = false
    return session
}

/// A lumberjack needs no materials, and with no trees it never produces.
@MainActor
private func build(in session: GameSession, at tile: TileCoordinate = site) {
    session.selectedTool = .place(.lumberjackHut)
    session.handleTap(at: tile)
    session.step()
}

@MainActor
private func swipe(_ tiles: [TileCoordinate], in session: GameSession) {
    session.selectedTool = .place(.road)
    for tile in tiles {
        session.handleDrag(at: tile)
        session.step()
    }
    session.handleDragEnd(completed: true)
    session.step()
}

/// Ten seconds of play are a hundred firings of the 10 Hz timer.
@MainActor
private func play(_ session: GameSession, firings: Int) {
    for _ in 0 ..< firings {
        session.timerFired()
    }
}

@MainActor
@Test("scenario: a placement offers an undo")
func aPlacementOffersAnUndo() {
    let session = makeSession()
    build(in: session)
    #expect(session.visibleUndoPill?.kind == .lumberjackHut)
    #expect(session.visibleUndoPill?.refund == 80)
    #expect(session.visibleUndoPill?.title == "Lumberjack placed · \(HUDViewModel.formatMoney(80))")
}

@MainActor
@Test("scenario: the button takes the placement back")
func theButtonTakesThePlacementBack() {
    let session = makeSession()
    build(in: session)

    session.undoLastPlacement()
    session.step()

    #expect(session.world.occupiedTiles[site] == nil)
    #expect(session.world.economy.balance == 1000)
    #expect(session.visibleUndoPill == nil)
}

@MainActor
@Test("scenario: a road swipe is one step")
func aRoadSwipeIsOneStep() {
    let session = makeSession()
    swipe(road, in: session)
    #expect(session.visibleUndoPill?.title == "Road built · 3 tiles · \(HUDViewModel.formatMoney(15))")
    Language.$scoped.withValue(.de) {
        #expect(session.visibleUndoPill?.title == "Straße gebaut · 3 Felder · \(HUDViewModel.formatMoney(15))")
    }

    session.undoLastPlacement()
    session.step()
    #expect(road.allSatisfy { session.world.occupiedTiles[$0] == nil })
}

@MainActor
@Test("a single road tile is not counted")
func aSingleRoadTileIsNotCounted() {
    let session = makeSession()
    swipe([road[0]], in: session)
    #expect(session.visibleUndoPill?.title == "Road built · \(HUDViewModel.formatMoney(5))")
}

@MainActor
@Test("scenario: the pill stays ten seconds of play")
func thePillStaysTenSecondsOfPlay() {
    let session = makeSession()
    build(in: session)

    play(session, firings: 99)
    #expect(session.visibleUndoPill != nil)
    play(session, firings: 1)
    #expect(session.visibleUndoPill == nil)
}

@MainActor
@Test("speed does not shorten the ten seconds")
func speedDoesNotShortenTheTenSeconds() {
    let session = makeSession()
    build(in: session)
    session.speed = .triple

    play(session, firings: 99)
    #expect(session.visibleUndoPill != nil)
    play(session, firings: 1)
    #expect(session.visibleUndoPill == nil)
}

@MainActor
@Test("scenario: paused time does not count")
func pausedTimeDoesNotCount() {
    let session = makeSession()
    build(in: session)

    session.isPaused = true
    play(session, firings: 500)
    #expect(session.visibleUndoPill != nil)

    session.isPaused = false
    play(session, firings: 100)
    #expect(session.visibleUndoPill == nil)
}

@MainActor
@Test("scenario: an undo tapped while paused waits for the resume")
func anUndoTappedWhilePausedWaitsForTheResume() {
    let session = makeSession()
    build(in: session)
    session.isPaused = true

    session.undoLastPlacement()

    #expect(session.visibleUndoPill?.isWaiting == true)
    #expect(session.visibleUndoPill?.title == "Lumberjack will be removed when you resume")
    #expect(session.world.occupiedTiles[site] != nil)
    session.undoLastPlacement()
    #expect(session.world.pendingCommands.count == 1)

    session.isPaused = false
    #expect(session.visibleUndoPill?.isWaiting == true, "no button again before the tick")
    session.step()
    #expect(session.world.occupiedTiles[site] == nil)
    #expect(session.visibleUndoPill == nil)
}

@MainActor
@Test("scenario: a placement queued while paused hides the older offer")
func aPlacementQueuedWhilePausedHidesTheOlderOffer() {
    let session = makeSession()
    build(in: session)
    session.isPaused = true

    session.handleTap(at: TileCoordinate(x: 8, y: 3))

    #expect(session.visibleUndoPill == nil)
}

@MainActor
@Test("scenario: the pill gives way")
func thePillGivesWay() {
    let session = makeSession()
    build(in: session)
    #expect(session.visibleUndoPill != nil)

    session.confirmsBuildingPlacement = true
    session.handleTap(at: TileCoordinate(x: 8, y: 3))
    #expect(session.visibleUndoPill == nil, "✓ and ✗ are up")
    session.cancelPendingPlacement()

    session.demolishRequest = DemolishRequest(tiles: [site], kind: .lumberjackHut, refund: 40)
    #expect(session.visibleUndoPill == nil, "the demolish question is up")
    session.cancelDemolish()

    session.toggleStocks()
    #expect(session.visibleUndoPill == nil, "the stocks are open")
    session.toggleStocks()

    session.isOrdersPresented = true
    #expect(session.visibleUndoPill == nil, "the order board is open")
    session.isOrdersPresented = false

    session.expandFirstSteps()
    #expect(session.visibleUndoPill == nil, "the first steps card is open")
}

@MainActor
@Test("scenario: voiceover hears the offer once")
func voiceOverHearsTheOfferOnce() {
    let session = makeSession()
    var heard: [String] = []
    session.undoClock.announce = { heard.append($0) }

    swipe(road, in: session)
    play(session, firings: 20)

    #expect(heard == [session.visibleUndoPill?.title])
}

@MainActor
@Test("scenario: ⌘z takes the placement back")
func commandZTakesThePlacementBack() {
    let session = makeSession(phone: false)
    let manager = UndoManager()
    session.bindUndo(manager)
    build(in: session)
    #expect(manager.canUndo)
    #expect(session.visibleUndoPill == nil, "no pill without the phone's panels")

    manager.undo()
    session.step()

    #expect(session.world.occupiedTiles[site] == nil)
    #expect(!manager.canUndo)
    #expect(!manager.canRedo)
}

/// The placement is registered from the game's timer, with no user event to
/// close AppKit's undo group, so no run loop turns here.
@MainActor
@Test("scenario: ⌘z ends with the offer")
func commandZEndsWithTheOffer() {
    let session = makeSession(phone: false)
    let manager = UndoManager()
    session.bindUndo(manager)
    build(in: session)
    #expect(manager.canUndo)
    #expect(manager.groupingLevel == 0)

    play(session, firings: 100)

    #expect(!manager.canUndo)
}

@MainActor
@Test("scenario: an ipad placement offers an undo")
func anIPadPlacementOffersAnUndo() {
    let session = makeSession(phone: false, pad: true)
    build(in: session)
    #expect(session.visibleUndoPill?.kind == .lumberjackHut)

    session.undoLastPlacement()
    session.step()

    #expect(session.world.occupiedTiles[site] == nil)
}

/// On iPad the card, the stocks and the callout are elsewhere on the screen.
@MainActor
@Test("scenario: the ipad pill stays beside panels elsewhere")
func theIPadPillStaysBesidePanelsElsewhere() {
    let session = makeSession(phone: false, pad: true)
    build(in: session)

    session.expandFirstSteps()
    #expect(session.visibleUndoPill != nil, "the first steps card is in the right column")
    session.toggleStocks()
    #expect(session.visibleUndoPill != nil, "the stocks are under the status pill")
    session.toggleStocks()
    session.selectedTool = .inspect
    session.selectedTile = site
    #expect(session.visibleUndoPill != nil, "the callout keeps clear of the pill")

    session.demolishRequest = DemolishRequest(tiles: [site], kind: .lumberjackHut, refund: 40)
    #expect(session.visibleUndoPill == nil, "the demolish question is up")
    session.cancelDemolish()
    session.isOrdersPresented = true
    #expect(session.visibleUndoPill == nil, "the order board takes the right column")
}
