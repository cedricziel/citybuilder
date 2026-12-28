import XCTest

/// Up and Down between the build rail and the top bar. Spec: `tv-remote-controls` / Play/Pause
/// moves focus between map and HUD.
extension TVWalkthroughTests {
    func testUpFromTheBuildRailReachesTheTopBarAndDownComesBack() {
        startGame()
        walkTheTopBarAndComeBack()
    }

    /// The First steps card stands in the right column, under the far end of the bar.
    func testDownFromTheTopBarSkipsTheFirstStepsCard() {
        startGame(seed: ["-uiTestFirstSteps"])
        walkTheTopBarAndComeBack()
    }

    func testDownFromTheTopBarStillReturnsAfterAPanel() {
        startGame(seed: ["-uiTestFirstSteps"])
        let research = app.buttons["Research"]
        remote.press(.up)
        for _ in 0 ..< 10 where !research.hasFocus {
            remote.press(.right)
        }
        XCTAssertTrue(research.hasFocus, "Right should walk the bar to Research")
        openAndGoBack(research, expecting: app.buttons["Done"].firstMatch, snapshot: "panel-from-bar")
        waitForFocus(research)
        remote.press(.down)
        waitForFocus(app.buttons["Town"])
    }

    func testUpFromAnOpenDrawerReachesTheTopBarAndDownComesBack() {
        startGame()
        remote.press(.select)
        let house = app.buttons["House"].firstMatch
        XCTAssertTrue(house.waitForExistence(timeout: 5), "the Town drawer should open")
        // Let the drawer finish opening; a press mid-animation can be lost.
        Thread.sleep(forTimeInterval: 1)
        focus(house)
        upIntoTheTopBarAndBack(to: house)
    }

    func testUpFromABuildingCardReachesTheTopBarAndDownComesBack() {
        startGame(inHUD: false)
        openTownCenterCallout()
        remote.press(.select)
        let market = app.buttons["market.button"]
        focus(market)
        Thread.sleep(forTimeInterval: 1)
        upIntoTheTopBarAndBack(to: market)
        remote.press(.menu)
        let reticle = app.descendants(matching: .any)["tv.reticle"]
        XCTAssertTrue(reticle.waitForExistence(timeout: 5), "Back should return to the map")
    }

    /// The card's Market button takes the focus as it appears. A card that only refreshes, as at a
    /// new season, leaves the focus where the player put it.
    func testANewSeasonLeavesTheFocusOnTheCardsDemolish() {
        startGame(inHUD: false)
        let callout = openTownCenterCallout()
        remote.press(.select)
        // The build rail has a Demolish too.
        let demolish = callout.buttons["Demolish"]
        focus(demolish)
        let date = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Date: '")).firstMatch
        XCTAssertTrue(date.exists, "the top bar should show the date")
        let season = date.label
        // A season lasts a minute of game time, and on a hosted runner one
        // look at the date can take 30 seconds or more.
        wait(for: [expectation(for: NSPredicate(format: "label != %@", season), evaluatedWith: date)], timeout: 300)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(demolish.hasFocus, "the new season moved the focus to \(focusedElement.label)")
        snapshot("card-after-a-new-season")
    }

    private func upIntoTheTopBarAndBack(to start: XCUIElement) {
        let bar = app.buttons["Pause"].frame
        remote.press(.up)
        XCTAssertLessThan(focusedElement.frame.midY, bar.maxY, "Up should reach the top bar")
        remote.press(.down)
        waitForFocus(start)
    }

    private func walkTheTopBarAndComeBack() {
        let town = app.buttons["Town"]
        let settings = app.buttons["Settings"]
        remote.press(.up)
        XCTAssertLessThan(focusedElement.frame.maxY, town.frame.minY, "Up from the rail should reach the top bar")
        snapshot("top-bar-from-rail")
        remote.press(.down)
        XCTAssertTrue(town.hasFocus, "Down should undo that Up, not go to \(focusedElement.label)")

        remote.press(.up)
        for _ in 0 ..< 12 where !settings.hasFocus {
            remote.press(.right)
        }
        XCTAssertTrue(settings.hasFocus, "Right should walk the bar to Settings")
        remote.press(.down)
        snapshot("back-from-top-bar")
        XCTAssertTrue(town.hasFocus, "Down from the bar should go back to the rail, not to \(focusedElement.label)")
    }

    private var focusedElement: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).firstMatch
    }
}
