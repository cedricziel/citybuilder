import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// The iPhone's thumb bar. Spec: `platform-shells` / Thumb bar on iPhone, Category buttons under
// Done, Road and Demolish on the thumb bar and Swapped thumb bar items ignore early taps.

@MainActor
private func makeSession() -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.showsPhonePanels = true
    return session
}

/// A tap once the items have settled after a swap.
@MainActor
private func tap(_ item: ThumbBarItem, in session: GameSession) {
    session.tapThumbBar(item, at: Date().addingTimeInterval(1))
}

@MainActor
@Test("scenario: the bar at rest")
func barAtRest() {
    #expect(makeSession().thumbBarItems == [.build, .demolish, .road, .stocks, .pause, .speed])
}

@MainActor
@Test("scenario: the bar while building")
func barWhileBuilding() {
    let session = makeSession()
    tap(.build, in: session)
    #expect(session.phonePanel == .tray)
    #expect(session.buildRail.leadingTile.flatMap(BuildCategory.of) == .town)
    #expect(session.thumbBarItems == [.done, .category(.town), .category(.gather), .category(.craft), .category(.decor), .pause, .speed])
}

@MainActor
@Test("scenario: Gather and Craft do not turn into Demolish")
func gatherAndCraftDoNotTurnIntoDemolish() throws {
    let session = makeSession()
    let place = try #require(session.thumbBarItems.firstIndex(of: .demolish))
    tap(.build, in: session)
    // Build opens the tray at Town, the one category that needs no tap.
    #expect(session.thumbBarItems[place] == .category(.town))
}

@MainActor
@Test("scenario: done returns to rest")
func doneReturnsToRest() {
    let session = makeSession()
    tap(.build, in: session)
    session.withBuildRail { $0.arm(.house, in: session, keepsOpen: true) }
    tap(.done, in: session)
    #expect(session.phonePanel == .none)
    #expect(session.selectedTool == .inspect)
    #expect(session.thumbBarItems.first == .build)
}

@MainActor
@Test("scenario: the highlighted category keeps the tray")
func highlightedCategoryKeepsTheTray() {
    let session = makeSession()
    tap(.build, in: session)
    tap(.category(.town), in: session)
    #expect(session.phonePanel == .tray)
}

@MainActor
@Test("scenario: road toggles")
func roadToggles() {
    let session = makeSession()
    session.tapThumbBar(.road)
    #expect(session.selectedTool == .place(.road))
    session.tapThumbBar(.road)
    #expect(session.selectedTool == .inspect)
    session.tapThumbBar(.demolish)
    #expect(session.selectedTool == .demolish)
}

@MainActor
@Test("the bar opens the stocks, pauses and changes speed")
func barOpensStocksPausesAndChangesSpeed() {
    let session = makeSession()
    session.tapThumbBar(.stocks)
    #expect(session.phonePanel == .stocks)
    session.tapThumbBar(.stocks)
    #expect(session.phonePanel == .none)

    session.tapThumbBar(.pause)
    #expect(session.isPaused)
    session.tapThumbBar(.pause)
    #expect(!session.isPaused)

    let speed = session.speed
    session.tapThumbBar(.speed)
    #expect(session.speed == speed.next)
}

@MainActor
@Test("scenario: a double tap on build does nothing more")
func doubleTapOnBuildDoesNothingMore() {
    let session = makeSession()
    session.tapThumbBar(.build)
    // Done is where Build was.
    session.tapThumbBar(.done)
    #expect(session.phonePanel == .tray)
}

@MainActor
@Test("pause and speed take taps right after a swap")
func pauseTakesTapsRightAfterASwap() {
    let session = makeSession()
    session.tapThumbBar(.build)
    session.tapThumbBar(.pause)
    #expect(session.isPaused)
}

@MainActor
@Test("VoiceOver is not held back after a swap")
func voiceOverIsNotHeldBack() {
    let session = makeSession()
    session.tapThumbBar(.build)
    session.tapThumbBar(.done, holdsEarlyTaps: false)
    #expect(session.buildRail.openDrawer == nil)
}

@Test("the first hint names Build on iPhone")
func firstHintNamesBuild() {
    let phone = CoachmarkLayout.hintKey(idiom: .phone)
    #expect(GameText.string(phone) == "Tap Build and pick a house.")
    #expect(GameText.string(phone, in: .de) == "Tippe auf „Bauen“ und wähle ein Haus.")
    #expect(GameText.string(CoachmarkLayout.hintKey(idiom: .pad)) == "Long-press a tile to build")
}
