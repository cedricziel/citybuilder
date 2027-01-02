import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Undo with the Apple TV remote. Spec: `tv-remote-controls` / Hold select
// undoes the last placement. The mapper runs with an injected clock, so
// holds are exact.

private let site = TileCoordinate(x: 10, y: 10)
private let stretch = (0 ..< 3).map { TileCoordinate(x: 10 + $0, y: 10) }

@MainActor
private func makeSession() -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: Double(site.x) + 0.5, centerY: Double(site.y) + 0.5, zoom: 1)
    world.economy.balance = 1000
    let session = GameSession(world: world)
    session.useAppleTVInput()
    session.undoIdiom = .tv
    return session
}

/// The remote and a clock that only moves forward.
@MainActor
private struct Remote {
    let session: GameSession
    let controller: TVRemoteController
    var now: TimeInterval = 0

    init(_ session: GameSession) {
        self.session = session
        controller = TVRemoteController(session: session)
    }

    mutating func send(_ input: RemoteInput, after delay: TimeInterval = 0.1) {
        now += delay
        controller.send(input, at: now)
    }

    mutating func press(for duration: TimeInterval = 0.1) {
        send(.selectDown)
        send(.tick, after: duration)
        send(.selectUp, after: 0)
    }

    mutating func choose(_ kind: BuildingKind) {
        controller.focusMoved(toMap: false, at: now)
        session.selectTool(.place(kind))
        controller.toolChanged(to: .place(kind), at: now)
    }

    /// Places a lumberjack hut, which needs no materials, at the reticle.
    mutating func build() {
        choose(.lumberjackHut)
        press()
        session.step()
    }

    mutating func paint(tiles: Int) {
        choose(.road)
        press()
        session.step()
        for _ in 1 ..< tiles {
            send(.click(.right))
            session.step()
        }
    }
}

@MainActor
private func play(_ session: GameSession, firings: Int) {
    for _ in 0 ..< firings {
        session.timerFired()
    }
}

@MainActor
@Test("scenario: holding select takes the last placement back")
func holdingSelectTakesTheLastPlacementBack() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()
    #expect(remote.controller.undoHoldOffer?.title == "Lumberjack placed · \(HUDViewModel.formatMoney(80))")

    remote.press(for: 1)
    session.step()

    #expect(session.world.occupiedTiles[site] == nil)
    #expect(session.world.economy.balance == 1000)
    #expect(remote.controller.undoHoldOffer == nil)
    #expect(session.pendingPlacement?.kind == .lumberjackHut, "the tool stays armed")
}

@MainActor
@Test("scenario: letting go after a hold places nothing")
func lettingGoAfterAHoldPlacesNothing() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()
    remote.send(.click(.right))

    remote.send(.selectDown)
    remote.send(.tick, after: 1)
    remote.send(.tick, after: 1)
    remote.send(.selectUp)

    #expect(session.world.pendingCommands == [.undoPlacement(step: 1)])
    session.step()
    #expect(session.world.occupiedTiles.isEmpty)
    #expect(session.pendingPlacement?.kind == .lumberjackHut)
}

@MainActor
@Test("scenario: a slow click neither places nor undoes")
func aSlowClickNeitherPlacesNorUndoes() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()
    remote.send(.click(.right))

    remote.press(for: 0.9)

    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.world.occupiedTiles[site] != nil)
}

@MainActor
@Test("A hold is recognised at release even when no tick arrived in between")
func anUndoHoldIsRecognisedAtRelease() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()

    remote.send(.selectDown)
    remote.send(.selectUp, after: 1.2)

    #expect(session.world.pendingCommands == [.undoPlacement(step: 1)])
}

@MainActor
@Test("scenario: without an offer holding select does nothing new")
func withoutAnOfferHoldingSelectDoesNothingNew() {
    let session = makeSession()
    var remote = Remote(session)
    remote.choose(.lumberjackHut)

    remote.send(.selectDown)
    #expect(!remote.controller.isHoldingForUndo)
    remote.send(.tick, after: 1.5)
    remote.send(.selectUp)

    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.tileMenuRequest == nil)
    #expect(session.pendingPlacement?.kind == .lumberjackHut)
}

@MainActor
@Test("scenario: an offer that ends under a held select stays")
func anOfferThatEndsUnderAHeldSelectStays() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()

    remote.send(.selectDown)
    play(session, firings: 100)
    remote.send(.tick, after: 1)
    remote.send(.selectUp)

    #expect(session.world.occupiedTiles[site] != nil)
}

@MainActor
@Test("scenario: inspect keeps the tile menu hold")
func inspectKeepsTheTileMenuHold() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()
    session.clearTool()

    #expect(remote.controller.undoHoldOffer == nil)
    remote.press(for: 1.5)

    #expect(session.tileMenuRequest != nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: a cancelled press undoes nothing")
func aCancelledPressUndoesNothing() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()

    remote.send(.selectDown)
    remote.send(.selectCancelled)
    remote.send(.tick, after: 2)

    #expect(session.world.pendingCommands.isEmpty)
    #expect(!remote.controller.isHoldingForUndo)
}

@MainActor
@Test("scenario: the ring runs while select is held")
func theRingRunsWhileSelectIsHeld() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()

    remote.send(.selectDown)
    #expect(remote.controller.isHoldingForUndo)
    remote.send(.selectUp, after: 0.3)
    #expect(!remote.controller.isHoldingForUndo)
}

@MainActor
@Test("scenario: the label lives as long as the offer")
func theLabelLivesAsLongAsTheOffer() {
    let session = makeSession()
    var remote = Remote(session)
    remote.build()

    remote.send(.focusChanged(.hud))
    #expect(remote.controller.undoHoldOffer == nil, "select presses a button there")
    remote.send(.focusChanged(.map))
    #expect(remote.controller.undoHoldOffer != nil)

    play(session, firings: 100)
    #expect(remote.controller.undoHoldOffer == nil)
}

@MainActor
@Test("scenario: a painted road stretch is one step")
func aPaintedRoadStretchIsOneStep() {
    let session = makeSession()
    var remote = Remote(session)
    remote.paint(tiles: 3)
    remote.press()
    session.step()
    #expect(remote.controller.undoHoldOffer?.title == "Road built · 3 tiles · \(HUDViewModel.formatMoney(15))")

    remote.press(for: 1)
    session.step()

    #expect(stretch.allSatisfy { session.world.occupiedTiles[$0] == nil })
    #expect(session.world.economy.balance == 1000)
}

@MainActor
@Test("Back ends a painted stretch, and the next one is its own step")
func backEndsAPaintedStretch() {
    let session = makeSession()
    var remote = Remote(session)
    remote.paint(tiles: 2)
    remote.send(.back)
    session.step()
    remote.send(.click(.right))
    remote.press()
    session.step()
    remote.press()
    session.step()

    #expect(remote.controller.undoHoldOffer?.tiles == 1)
}

@MainActor
@Test("scenario: holding select while painting does nothing")
func holdingSelectWhilePaintingDoesNothing() {
    let session = makeSession()
    var remote = Remote(session)
    remote.paint(tiles: 2)
    #expect(remote.controller.undoHoldOffer == nil)

    remote.press(for: 1.5)

    #expect(session.isPaintingRoad)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: voiceover hears the hold once")
func voiceOverHearsTheHoldOnce() {
    let session = makeSession()
    var heard: [String] = []
    session.undoClock.announce = { heard.append($0) }
    var remote = Remote(session)

    remote.paint(tiles: 3)
    #expect(heard.isEmpty, "not while painting")
    remote.press()
    play(session, firings: 20)

    #expect(heard == ["Road built · 3 tiles · \(HUDViewModel.formatMoney(15)). Hold to undo"])
}

#if canImport(AppKit)
/// Apple TV's screen is 1920 points wide, and its safe area takes 80 at each side.
@MainActor
@Test("scenario: the undo label stays clear of the first steps card", arguments: Language.shipped)
private func undoLabelStaysClearOfTheCard(language: Language) {
    Language.$scoped.withValue(language) {
        let layout = HUDLayout.make(size: CGSize(width: 1920, height: 1080), idiom: .tv)
        let hudWidth: CGFloat = 1920 - 2 * 80
        // The label is centred right of the rail, and the card stands at the trailing edge.
        let center = layout.railInset + (hudWidth - layout.railInset) / 2
        let room = 2 * (hudWidth - FirstStepsCardView.width - 8 - center)
        let buildings = BuildingKind.allCases.flatMap { kind in
            [false, true].map { UndoPill(step: 1, item: .building(kind), tiles: 1, refund: 9999, isWaiting: $0) }
        }
        let longRoad = UndoPill(step: 1, item: .building(.road), tiles: 99, refund: 495, isWaiting: false)
        for offer in buildings + [longRoad] {
            // tvOS draws headline at 38 pt and subheadline at about 30.
            let label = UndoHoldCapsule(
                offer: offer, isHolding: false,
                titleFont: .system(size: 38, weight: .semibold), hintFont: .system(size: 31)
            )
            let width = NSHostingController(rootView: label).sizeThatFits(in: CGSize(width: 1920, height: 200)).width
            #expect(width <= room, "\(offer.title)")
        }
    }
}
#endif
