import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// The Decor section. Spec: `platform-shells` / The Decor section, One piece at a time,
// One tap removes a piece, Undo for decorations.

private let spot = TileCoordinate(x: 3, y: 3)

@MainActor
private func makeSession(phone: Bool = true, funds: Int64 = 2000) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = funds
    let session = GameSession(world: world)
    session.showsPhonePanels = phone
    session.undoIdiom = phone ? .phone : .mac
    session.confirmsBuildingPlacement = phone
    return session
}

@MainActor
private func place(_ kind: DecorationKind, at tile: TileCoordinate = spot, in session: GameSession) {
    session.selectedTool = .decorate(kind)
    session.handleTap(at: tile)
    session.step()
}

@MainActor
@Test("scenario: the iPhone's tray opens at Decor, paving first")
func theTrayOpensAtDecor() {
    let session = makeSession()
    session.tapThumbBar(.build, at: Date())
    session.tapThumbBar(.category(.decor), holdsEarlyTaps: false)

    #expect(session.buildRail.leadingTile == .decoration(.paving))
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == .decor)
    let decor = session.buildTrayTiles.filter { $0.category == .decor }
    #expect(decor.map(\.item) == DecorationKind.allCases.map(BuildItem.decoration))
    #expect(decor.first?.startsCategory == true)
    #expect(decor.map(\.caption).prefix(2) == ["$10", "$25"])
    #expect(decor.allSatisfy { !$0.isLocked })
}

@MainActor
@Test("scenario: the open bar offers Done and four sections, the resting bar is as before")
func theBarHasDecorOnlyWhileTheTrayIsOpen() {
    let session = makeSession()
    #expect(session.thumbBarItems == [.build, .demolish, .road, .stocks, .pause, .speed])
    session.tapThumbBar(.build, at: Date())
    #expect(session.thumbBarItems == [
        .done, .category(.town), .category(.gather), .category(.craft), .category(.decor), .pause, .speed
    ])
}

@MainActor
@Test("scenario: key 4 opens and closes the Decor drawer")
func keyFourTogglesDecor() {
    let session = makeSession(phone: false)
    #expect(BuildCategory.decor.hotkey == "4")
    session.pressRailItem(.category(.decor))
    #expect(session.buildRail.openDrawer == .decor)
    session.pressRailItem(.category(.decor))
    #expect(session.buildRail.openDrawer == nil)
}

@MainActor
@Test("scenario: picking a hedge in the drawer arms it and closes the drawer")
func aDecorationArmsLikeABuilding() {
    let session = makeSession(phone: false)
    session.withBuildRail { $0.toggle(.decor) }
    session.withBuildRail { $0.arm(.decoration(.hedge), in: session) }

    #expect(session.selectedTool == .decorate(.hedge))
    #expect(session.buildRail.openDrawer == nil)
    #expect(session.buildRail.highlightedCategory(armed: session.selectedTool) == .decor)
}

@MainActor
@Test("scenario: three taps plant three trees and the tree stays picked")
func threeTrees() {
    let session = makeSession()
    session.selectedTool = .decorate(.tree)
    for x in 3 ..< 6 {
        session.handleTap(at: TileCoordinate(x: x, y: 3))
        session.step()
    }

    #expect(session.world.decorations?.anchors(of: .tree).count == 3)
    #expect(session.selectedTool == .decorate(.tree))
    #expect(session.world.economy.balance == 2000 - 75)
    #expect(!session.isPlacementPending)
}

@MainActor
@Test("scenario: a fountain waits for the tick on iPhone")
func aFountainWaits() {
    let session = makeSession()
    session.selectedTool = .decorate(.fountain)
    session.handleTap(at: spot)

    #expect(session.pendingPlacement?.item == .decoration(.fountain))
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.ghostState()?.item == .decoration(.fountain))
    #expect(session.placementBar?.price == "$400")
    #expect(session.placementBar?.materials.isEmpty == true)

    session.confirmPendingPlacement()
    session.step()
    #expect(session.world.decorations?.anchors(of: .fountain) == [spot])
}

@MainActor
@Test("on the Mac a statue stands at the click")
func aStatueStandsAtOnceOnTheMac() {
    let session = makeSession(phone: false)
    place(.statue, in: session)
    #expect(session.world.decorations?.anchors(of: .statue) == [spot])
}

@MainActor
@Test("scenario: a tree on paving is refused with the reason")
func aTreeOnPaving() {
    let session = makeSession()
    place(.paving, in: session)
    session.selectedTool = .decorate(.tree)
    session.handleTap(at: spot)

    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.hud.rejectionMessage(at: Date()) == "Trees need soil. Remove the paving first.")
    Language.$scoped.withValue(.de) {
        #expect(session.placementRefusal(.decoration(.tree), at: spot)?.message(in: session.world)
            == "Bäume brauchen Erde. Entferne zuerst das Pflaster.")
    }
}

@MainActor
@Test("a piece in the way is named, and an empty till says so")
func refusalsNameWhatIsInTheWay() {
    let session = makeSession(funds: 25)
    place(.tree, in: session)
    #expect(session.placementRefusal(.decoration(.hedge), at: spot)?.message(in: session.world) == "Already here: Tree")
    #expect(session.placementRefusal(.building(.house), at: spot) == .occupied(by: .decoration(.tree)))
    #expect(session.placementRefusal(.decoration(.tree), at: TileCoordinate(x: 8, y: 8)) == .noMoney)
}

@MainActor
@Test("scenario: one tap removes a tree and names the money")
func oneTapRemovesAPiece() {
    let session = makeSession()
    place(.tree, in: session)
    session.selectedTool = .demolish
    session.handleTap(at: spot)

    #expect(session.demolishRequest == nil)
    #expect(session.world.pendingCommands == [.clearDecorations(at: [spot], all: false)])
    #expect(session.hud.rejectionMessage(at: Date()) == "Tree removed · $25 back")
    #expect(session.hud.rejectionIsNote)

    // A second tap before the tick asks for nothing more.
    session.handleTap(at: spot)
    #expect(session.world.pendingCommands.count == 1)

    session.step()
    #expect(session.world.decorations == nil)
    #expect(session.world.economy.balance == 2000)
}

@MainActor
@Test("a lamp on paving goes first, the paving at the next tap")
func thePieceOnPavingGoesFirst() {
    let session = makeSession()
    place(.paving, in: session)
    place(.lamp, in: session)
    session.selectedTool = .demolish

    session.handleTap(at: spot)
    session.step()
    #expect(session.world.decorations?.pavedTiles == [spot])
    #expect(session.hud.rejectionMessage(at: Date()) == "Lamp removed · $30 back")

    session.handleTap(at: spot)
    session.step()
    #expect(session.world.decorations == nil)
    #expect(session.hud.rejectionMessage(at: Date()) == "Paving removed · $10 back")
}

@MainActor
@Test("a refusal after a removal is red again")
func aRefusalAfterANoteIsNoNote() {
    let session = makeSession()
    session.hud.showNote("note", now: Date())
    session.hud.showRejection("no", now: Date())
    #expect(!session.hud.rejectionIsNote)
}

@MainActor
@Test("scenario: the tile menu offers to remove a bench")
func theTileMenuRemovesABench() {
    let session = makeSession()
    place(.bench, in: session)

    let items = session.tileMenuViewModel(for: spot).items
    let row = TileMenuItem.demolishPaid("Remove Bench · $20 back")
    #expect(items.contains(row))

    session.applyMenuChoice(.demolish, at: spot)
    session.step()
    #expect(session.world.decorations == nil)
}

@MainActor
@Test("scenario: the pill offers the last piece, by name and price")
func thePillOffersTheLastPiece() {
    let session = makeSession()
    place(.tree, in: session)

    #expect(session.visibleUndoPill?.title == "Tree planted · $25")
    Language.$scoped.withValue(.de) {
        #expect(session.visibleUndoPill?.title == "Baum gepflanzt · $25")
    }

    session.undoLastPlacement()
    session.step()
    #expect(session.world.decorations == nil)
    #expect(session.world.economy.balance == 2000)
}

@MainActor
@Test("scenario: the pill counts six trees placed in one row, and takes them all back")
func thePillCountsTheRow() {
    let session = makeSession()
    let row = (0 ..< 6).map { TileCoordinate(x: 3 + $0, y: 3) }
    session.beginUndoStep()
    session.enqueue(.decorate(.tree, at: row))
    session.step()

    #expect(session.visibleUndoPill?.title == "6 trees planted · $150")
    Language.$scoped.withValue(.de) {
        #expect(session.visibleUndoPill?.title == "6 Bäume gepflanzt · $150")
    }

    session.undoLastPlacement()
    session.step()
    #expect(session.world.decorations == nil)
}

@MainActor
@Test("scenario: a house beside paving only is told that carts need a road")
func aHouseBesidePavingOnly() {
    let session = makeSession(phone: false)
    session.selectedTool = .place(.house)
    session.handleTap(at: spot)
    session.step()
    place(.paving, at: TileCoordinate(x: 5, y: 3), in: session)

    session.selectedTool = .inspect
    session.selectedTile = spot
    #expect(session.inspector.problem == "Carts need a road. Paving is for walking.")
}

@MainActor
@Test("a drag with the statue or the fountain moves the map and places nothing")
func aDragPans() {
    let session = makeSession()
    session.selectedTool = .decorate(.statue)
    #expect(session.allowsCameraPan)
    session.handleDrag(at: spot)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("Done and Road drop a picked decoration")
func closingTheTrayDropsTheDecoration() {
    let session = makeSession()
    session.tapThumbBar(.build, at: Date())
    session.withBuildRail { $0.arm(.decoration(.lamp), in: session, keepsOpen: true) }
    session.tapThumbBar(.done, holdsEarlyTaps: false)
    #expect(session.selectedTool == .inspect)
}

@MainActor
@Test("picking a cheap piece while a statue waits drops the ghost and arms it")
func pickingAnotherWhileAStatueWaits() {
    let session = makeSession()
    session.tapThumbBar(.build, at: Date())
    session.withBuildRail { $0.arm(.decoration(.statue), in: session, keepsOpen: true) }
    session.handleTap(at: spot)
    session.withBuildRail { $0.chooseAnother(in: session) }
    session.withBuildRail { $0.arm(.decoration(.tree), in: session, keepsOpen: true) }

    #expect(!session.isPlacementPending)
    #expect(session.selectedTool == .decorate(.tree))
}

@MainActor
@Test("on Apple TV a fountain from the rail waits at the reticle, a hedge stays picked for select")
func theRemoteChoosesDecorations() {
    let session = makeSession(phone: false)
    var mapper = RemoteInputMapper()

    #expect(mapper.chooseDecoration(.hedge, session: session) == [.focusMap])
    #expect(session.selectedTool == .decorate(.hedge))
    #expect(!session.isPlacementPending)

    #expect(mapper.chooseDecoration(.fountain, session: session) == [.focusMap])
    #expect(session.pendingPlacement?.item == .decoration(.fountain))
}

@MainActor
@Test("a piece is heard as it goes down, the cheap ones at the tap and the dear ones when confirmed")
func aPieceIsHeardGoingDown() {
    var heard: [UISound] = []
    UISounds.sink = { heard.append($0) }
    defer { UISounds.sink = nil }
    let session = makeSession()

    place(.tree, in: session)
    #expect(heard == [.place])

    session.selectedTool = .decorate(.statue)
    session.handleTap(at: TileCoordinate(x: 6, y: 6))
    #expect(heard == [.place])
    session.confirmPendingPlacement()
    #expect(heard == [.place, .place])
}
