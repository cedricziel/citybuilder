import CoreGraphics
import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// The placement bar's picture opens the tray over a waiting building. Spec: `platform-shells` /
// Changing the building while placing.

private let site = TileCoordinate(x: 3, y: 4)

@MainActor
private func makeSession() -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    return session
}

/// A house picked from the tray and waiting on `site`.
@MainActor
private func housePending(in session: GameSession) -> BuildRailModel {
    var rail = BuildRailModel()
    rail.showTray(at: .town, in: session)
    rail.arm(.house, in: session, keepsOpen: true)
    session.handleTap(at: site)
    return rail
}

/// A house waiting on `site` as the long-press tile menu leaves it: no tool, no tray.
@MainActor
private func houseFromTileMenu(in session: GameSession) -> BuildRailModel {
    session.beginPendingPlacement(kind: .house, at: site)
    return BuildRailModel()
}

@MainActor
@Test("scenario: another kind takes the ghost's tile")
func anotherKindTakesTheGhostsTile() {
    let session = makeSession()
    var rail = housePending(in: session)

    rail.chooseAnother(in: session)
    #expect(session.isChoosingBuilding)
    #expect(!session.showsPendingBar)
    #expect(rail.openDrawer != nil)
    rail.arm(.farm, in: session, keepsOpen: true)

    #expect(session.pendingPlacement?.kind == .farm)
    #expect(session.pendingPlacement?.anchor == site)
    #expect(session.selectedTool == .place(.farm))
    #expect(session.showsPendingBar)
    #expect(rail.openDrawer != nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: closing the tray keeps the ghost")
func closingTheTrayKeepsTheGhost() {
    let session = makeSession()
    var rail = housePending(in: session)
    let scrolledTo = rail.leadingTile

    rail.chooseAnother(in: session)
    rail.closeTray(in: session)

    #expect(session.pendingPlacement?.kind == .house)
    #expect(session.pendingPlacement?.anchor == site)
    #expect(session.showsPendingBar)
    #expect(session.selectedTool == .place(.house))
    // The tray that was open before still comes back after the check.
    #expect(rail.openDrawer != nil)
    #expect(rail.leadingTile == scrolledTo)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("done closes the reopened tray")
func doneClosesTheReopenedTray() {
    let session = makeSession()
    session.buildRail = housePending(in: session)

    session.withBuildRail { $0.chooseAnother(in: session) }
    let later = Date().addingTimeInterval(1)
    session.tapThumbBar(.category(.craft), at: later)
    #expect(session.isChoosingBuilding)
    session.tapThumbBar(.done, at: later)

    #expect(session.showsPendingBar)
    #expect(session.pendingPlacement?.anchor == site)
}

@MainActor
@Test("scenario: a map tap returns to the bar")
func mapTapMovesTheGhostAndBringsTheBarBack() {
    let session = makeSession()
    var rail = housePending(in: session)
    let other = TileCoordinate(x: 7, y: 8)

    rail.chooseAnother(in: session)
    session.handleTap(at: other)
    rail.choosingEnded(in: session)

    #expect(session.showsPendingBar)
    #expect(session.pendingPlacement?.anchor == other)
    #expect(rail.openDrawer != nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: a placement from the tile menu leaves no tray behind", arguments: [false, true])
func trayOpenedByThePictureClosesAgain(byMapTap: Bool) {
    let session = makeSession()
    var rail = houseFromTileMenu(in: session)

    rail.chooseAnother(in: session)
    #expect(rail.openDrawer == .town)
    if byMapTap {
        session.handleTap(at: TileCoordinate(x: 7, y: 8))
        rail.choosingEnded(in: session)
    } else {
        rail.closeTray(in: session)
    }

    #expect(rail.openDrawer == nil)
    #expect(session.showsPendingBar)
    #expect(session.selectedTool == .inspect)
}

@MainActor
@Test("picking the waiting kind from a tile menu placement arms it")
func pickingTheWaitingKindArmsIt() {
    let session = makeSession()
    var rail = houseFromTileMenu(in: session)

    rail.chooseAnother(in: session)
    rail.arm(.house, in: session, keepsOpen: true)
    rail.choosingEnded(in: session)

    #expect(session.selectedTool == .place(.house))
    #expect(session.pendingPlacement?.anchor == site)
    #expect(session.showsPendingBar)
    #expect(rail.openDrawer != nil)
}

@MainActor
@Test("a locked building keeps the tray open over the ghost")
func lockedBuildingKeepsTheTrayOpen() {
    let session = GameSession(world: .newGame())
    session.confirmsBuildingPlacement = true
    var rail = houseFromTileMenu(in: session)
    #expect(session.isLocked(.mine))

    rail.chooseAnother(in: session)
    rail.arm(.mine, in: session, keepsOpen: true)

    #expect(session.isChoosingBuilding)
    #expect(session.pendingPlacement?.kind == .house)
}

@MainActor
@Test("road ends the choice and drops the ghost")
func roadEndsTheChoice() {
    let session = makeSession()
    var rail = housePending(in: session)

    rail.chooseAnother(in: session)
    rail.armPathTool(.place(.road), in: session)

    #expect(session.pendingPlacement == nil)
    #expect(!session.isChoosingBuilding)
}

@MainActor
@Test("the arrows step aside while the tray is reopened")
func arrowsStepAsideWhileChoosing() {
    let session = makeSession()
    var rail = housePending(in: session)
    #expect(session.placementHUD?.arrows.count == 4)

    rail.chooseAnother(in: session)
    #expect(session.placementHUD?.arrows.isEmpty == true)
    rail.closeTray(in: session)
    #expect(session.placementHUD?.arrows.count == 4)
}

private let portrait = CGSize(width: 402, height: 874)
private let landscape = CGSize(width: 874, height: 402)

private func phoneScreen(_ size: CGSize) -> HUDScreen {
    HUDScreen(size: size, insets: .init(), layout: HUDLayout.make(size: size, idiom: .phone))
}

/// The bar is not up, so nothing is moved out of its way, but a turn still brings the ghost back and
/// the drag keeps reading the screen it is on.
@MainActor
@Test("while choosing, only a turn of the phone moves the map")
func onlyATurnMovesTheMapWhileChoosing() {
    let session = makeSession()
    var rail = housePending(in: session)
    session.hud.placementBarHeight = 80
    session.keepGhostClearOfBar(on: phoneScreen(portrait), animated: false)
    rail.chooseAnother(in: session)

    // The map is dragged until the ghost is behind where the bar would be.
    session.centerCamera(onX: 3, y: -6, animated: false)
    let panned = session.world.camera
    session.keepGhostClearOfBar(on: phoneScreen(portrait), animated: false)
    #expect(session.world.camera == panned)

    session.keepGhostClearOfBar(on: phoneScreen(landscape), animated: false)
    #expect(session.hud.placementScreen == phoneScreen(landscape))
    #expect(session.world.camera != panned)
}

/// The tray stands higher than the band the swap shields, and a second tap on a tile would reach the
/// map and move the new ghost.
@MainActor
@Test("leaving the tray shields the whole screen, opening it does not")
func leavingTheTrayShieldsTheWholeScreen() {
    let session = makeSession()
    var rail = housePending(in: session)

    rail.chooseAnother(in: session)
    #expect(!session.hud.swapShieldsScreen)
    rail.arm(.farm, in: session, keepsOpen: true)
    #expect(session.hud.swapShieldsScreen)

    rail.chooseAnother(in: session)
    #expect(!session.hud.swapShieldsScreen)
    rail.arm(.farm, in: session, keepsOpen: true)
    #expect(session.hud.swapShieldsScreen)

    session.cancelPendingPlacement()
    #expect(!session.hud.swapShieldsScreen)
}

@MainActor
@Test("picking a kind forgets the tile the menu was opened on")
func pickingAKindForgetsTheSelectedTile() {
    let session = makeSession()
    session.selectedTile = site
    var rail = houseFromTileMenu(in: session)

    rail.chooseAnother(in: session)
    rail.arm(.farm, in: session, keepsOpen: true)

    #expect(session.selectedTile == nil)
}

/// The tray lets the map move, so the building may be out of sight when the bar comes back, and the
/// player must not build what they cannot see.
@MainActor
@Test("scenario: a hidden building comes into view with the bar")
func hiddenBuildingComesIntoViewWithTheBar() {
    let session = makeSession()
    var rail = housePending(in: session)
    session.hud.placementBarHeight = 80
    session.keepGhostClearOfBar(on: phoneScreen(portrait), animated: false)

    rail.chooseAnother(in: session)
    session.centerCamera(onX: 22, y: 22, animated: false)
    #expect(session.isPlotHidden)
    // The tray is up: nothing moves yet.
    let panned = session.world.camera
    session.showPendingBuildingWithBar(animated: false)
    #expect(session.world.camera == panned)

    rail.arm(.farm, in: session, keepsOpen: true)
    session.showPendingBuildingWithBar(animated: false)

    #expect(!session.isPlotHidden)
    #expect(session.pendingPlacement?.anchor == site)
    #expect(session.world.pendingCommands.isEmpty)
}

/// A double tap on the picture must not pick the tray tile that slides under the finger, and the
/// bar that returns must not act on the tap that brought it.
@MainActor
@Test("opening and leaving the tray count as bar swaps")
func openingAndLeavingTheTrayCountAsBarSwaps() throws {
    let session = makeSession()
    var rail = housePending(in: session)
    let size = CGSize(width: 402, height: 874)
    let screen = HUDScreen(size: size, insets: .init(), layout: HUDLayout.make(size: size, idiom: .phone))
    session.hud.placementScreen = screen

    session.hud.barsSwappedAt = nil
    rail.chooseAnother(in: session)
    #expect(session.hud.barsSwappedAt != nil)
    // The bar's buttons are not gone for good, so no spot is shielded.
    #expect(session.hud.spotShield.spots.isEmpty)
    #expect(session.hud.placementScreen == screen)

    session.hud.barsSwappedAt = nil
    rail.arm(.farm, in: session, keepsOpen: true)
    let returned = try #require(session.hud.barsSwappedAt)
    #expect(!BarSwapGuard.accepts(tapAt: returned.addingTimeInterval(0.1), swappedAt: returned))
    #expect(session.hud.spotShield.spots.isEmpty)
    #expect(session.hud.placementScreen == screen)
}

@Test("the bar's picture is a big enough target")
func pictureIsABigEnoughTarget() {
    #expect(PlacementBarLayout.pictureSize.width >= 44)
    #expect(PlacementBarLayout.pictureSize.height >= 44)
}
