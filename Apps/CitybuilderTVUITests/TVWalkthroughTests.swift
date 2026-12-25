import XCTest

/// Drives the Apple TV app with the simulator's Siri Remote and saves a
/// screenshot at each step. Screenshots go to `WALKTHROUGH_DIR` when it is
/// set (pass `TEST_RUNNER_WALKTHROUGH_DIR=<dir>` to xcodebuild), and are
/// always attached to the test result. Used for the focus walk-throughs in
/// the verify skill.
@MainActor
final class TVWalkthroughTests: XCTestCase {
    let remote = XCUIRemote.shared
    let app = XCUIApplication()

    func testTitleScreenFocusesNewGameFirst() {
        launch()
        snapshot("title")
        XCTAssertTrue(app.buttons["title.newGame"].hasFocus, "New Game should hold the initial focus")
    }

    func testKeptTwiceBannerTakesFocusAndHandsItToContinue() {
        // In English whatever the simulator speaks: the button is found by its words.
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-uiTestResetSaves", "-uiTestKeptTwice"]
        app.launch()
        let ok = app.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 10), "the banner should say a town is kept twice")
        waitForFocus(ok)
        snapshot("title-kept-twice")
        // A press at once could have been meant for Continue, and leaves the banner up.
        sleep(1)
        remote.press(.select)
        XCTAssertTrue(waitUntilGone(ok), "OK should close the banner")
        waitForFocus(app.buttons["title.continue"])
        snapshot("title-kept-twice-closed")
    }

    func testKeptTwiceBannerInGerman() {
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE", "-uiTestResetSaves", "-uiTestKeptTwice"]
        app.launch()
        let ok = app.buttons["OK"]
        XCTAssertTrue(ok.waitForExistence(timeout: 10))
        waitForFocus(ok)
        snapshot("title-kept-twice-de")
    }

    func testAConflictDuringPlayShowsABannerThatGoesByItself() {
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-uiTestResetSaves", "-uiTestKeptInPlay"]
        app.launch()
        let continueGame = app.buttons["title.continue"]
        XCTAssertTrue(continueGame.waitForExistence(timeout: 10))
        waitForFocus(continueGame)
        remote.press(.select)
        // Back pauses once the map is up.
        XCTAssertTrue(app.descendants(matching: .any)["tv.reticle"].waitForExistence(timeout: 10))
        remote.press(.menu)
        let save = app.buttons["pause.saveGame"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        choose(save)
        focus(app.buttons["pause.resume"])
        remote.press(.select)
        let banner = app.staticTexts["Both towns are kept"]
        XCTAssertTrue(banner.waitForExistence(timeout: 10), "the save should find the town changed elsewhere")
        snapshot("in-game-kept-twice")
        XCTAssertTrue(banner.waitForNonExistence(timeout: 15), "the banner should go after 10 seconds")
    }

    func testNewGameDialogFocusesStartAndBackCancels() {
        launch()
        remote.press(.select)
        XCTAssertTrue(app.buttons["newGame.start"].waitForExistence(timeout: 5))
        snapshot("new-game")
        XCTAssertTrue(app.buttons["newGame.start"].hasFocus, "Start should hold the initial focus")
        remote.press(.menu)
        XCTAssertTrue(app.buttons["title.newGame"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntilGone(app.buttons["newGame.start"]), "Back should close New Game")
    }

    func testTitleSettingsOpenAndBackCloses() {
        launch()
        let settings = app.buttons["title.settings"]
        focus(settings)
        remote.press(.select)
        XCTAssertTrue(app.buttons["Audio"].waitForExistence(timeout: 5), "Settings did not open")
        snapshot("title-settings")
        let credits = app.buttons["Credits"]
        focus(credits)
        remote.press(.select)
        XCTAssertTrue(
            app.staticTexts["Audio assets used in this app:"].waitForExistence(timeout: 5),
            "Credits did not show"
        )
        snapshot("title-settings-credits")
        goBack(to: settings, name: "Settings")
    }

    func testScenarioShowsGoalsPanel() {
        startGame {
            // Start, Cancel, Sandbox, then Scenario: a segment is selected
            // as focus lands on it.
            for direction in [XCUIRemote.Button.left, .down, .right] {
                self.remote.press(direction)
            }
            self.snapshot("new-game-scenario")
            XCTAssertTrue(self.app.buttons["Scenario"].isSelected, "Scenario should be selected")
        }
        snapshot("in-game-scenario")
        openAndGoBack(app.buttons["Goals"], expecting: app.buttons["Done"].firstMatch, snapshot: "panel-goals")
    }

    func testRivalTownsShowStandingsPanel() {
        startGame {
            // Cancel, the mode picker, the World picker, then Islands on its left: the
            // button row is one focus section, so `focus` cannot find its way.
            for direction in [XCUIRemote.Button.left, .down, .down, .left] {
                self.remote.press(direction)
            }
            self.snapshot("new-game-islands")
            XCTAssertTrue(self.app.buttons["Islands"].isSelected, "Islands should be selected")
            // Back up to Cancel and across to Start: from Islands, `focus` would go
            // right, onto One island, and choose it.
            for direction in [XCUIRemote.Button.up, .up, .right] {
                self.remote.press(direction)
            }
        }
        openAndGoBack(app.buttons["Standings"], expecting: app.buttons["Done"].firstMatch, snapshot: "panel-standings")
    }

    func testInGamePanelsOpenAndBackCloses() {
        startGame()
        snapshot("in-game")
        XCTAssertTrue(app.buttons["Town"].exists, "the build rail should show")
        XCTAssertFalse(app.buttons["title.newGame"].exists, "the title screen should be gone")
        openAndGoBack(app.buttons["Research"], expecting: app.buttons["Done"].firstMatch, snapshot: "panel-research")
        openAndGoBack(app.buttons["Settings"], expecting: app.buttons["Audio"].firstMatch, snapshot: "panel-settings")
    }

    func testPauseMenuSettingsBackReturnsToMenu() {
        startGame()
        let pause = app.buttons["Pause"]
        focus(pause)
        remote.press(.select)
        let resume = app.buttons["pause.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        XCTAssertTrue(resume.hasFocus, "Resume should hold the initial focus")
        let settings = app.buttons["pause.settings"]
        focus(settings)
        remote.press(.select)
        XCTAssertTrue(app.buttons["Audio"].waitForExistence(timeout: 5), "pause Settings did not open")
        XCTAssertFalse(app.buttons["Pause"].exists, "the game should stay paused under Settings")
        snapshot("pause-settings")
        goBack(to: settings, name: "pause Settings")
        snapshot("pause-after-settings")
        goBack(to: pause, name: "pause menu")
    }

    func testSavedGameContinuesFromTheTitle() {
        // A test launch keeps its saves apart from the player's; this flag
        // makes the folder one that the relaunch finds again.
        startGame(seed: ["-uiTestAutosave"])
        focus(app.buttons["Pause"])
        remote.press(.select)
        let save = app.buttons["pause.saveGame"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        choose(save)
        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 5), "Save Game did not report Saved")
        app.terminate()

        app.launchArguments = Self.english + ["-uiTestAutosave"]
        app.launch()
        let continueGame = app.buttons["title.continue"]
        XCTAssertTrue(continueGame.waitForExistence(timeout: 10))
        waitForFocus(continueGame)
        snapshot("title-continue")
        remote.press(.select)
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 10), "Continue should open the saved game")
    }

    func testMapHoldsFocusAndClicksMoveTheReticle() {
        startGame(inHUD: false)
        let reticle = app.descendants(matching: .any)["tv.reticle"]
        XCTAssertTrue(reticle.waitForExistence(timeout: 5), "the reticle should show while the map has focus")
        let before = reticle.label
        remote.press(.right)
        let moved = NSPredicate(format: "label != %@", before)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation(for: moved, evaluatedWith: reticle)], timeout: 5),
            .completed,
            "a click should step the reticle"
        )
        XCTAssertTrue(app.descendants(matching: .any)["tv.map"].hasFocus, "a click on the map must not move focus")
        snapshot("map-reticle")
    }

    func testBackOnTheMapOpensThePauseMenu() {
        startGame(inHUD: false)
        remote.press(.menu)
        XCTAssertTrue(app.buttons["pause.resume"].waitForExistence(timeout: 5), "Back on an idle map should pause")
        snapshot("map-back-pause")
        remote.press(.menu)
        XCTAssertTrue(waitUntilGone(app.buttons["pause.resume"]), "Back on the pause menu should resume")
        XCTAssertTrue(app.descendants(matching: .any)["tv.reticle"].waitForExistence(timeout: 5), "the map should have focus again")
    }

    func testPlayPauseMovesFocusBetweenMapAndHUD() {
        startGame(inHUD: false)
        remote.press(.playPause)
        waitForFocus(app.buttons["Town"])
        XCTAssertTrue(waitUntilGone(app.descendants(matching: .any)["tv.reticle"]), "the reticle hides while the HUD has focus")
        remote.press(.playPause)
        XCTAssertTrue(app.descendants(matching: .any)["tv.reticle"].waitForExistence(timeout: 5), "Play/Pause should return to the map")
    }

    func testChoosingAHouseStartsPlacementOnTheMap() {
        startGame()
        remote.press(.select)
        let house = app.buttons["House"].firstMatch
        XCTAssertTrue(house.waitForExistence(timeout: 5), "the Town drawer should open")
        focus(house)
        remote.press(.select)
        waitForFocus(app.descendants(matching: .any)["tv.map"])
        let hint = app.staticTexts["Move, then click to place house. Back to cancel."]
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "the tool strip should show the Apple TV placement hint")
        snapshot("map-placing-house")
        remote.press(.menu)
        XCTAssertTrue(waitUntilGone(hint), "Back should cancel the placement")
    }

    func testZoomButtonsInTheTopBar() {
        startGame()
        let zoomIn = app.buttons["Zoom In"]
        XCTAssertTrue(zoomIn.exists, "the top bar should offer zoom on Apple TV")
        focus(zoomIn)
        remote.press(.select)
        snapshot("zoomed-in")
        XCTAssertTrue(app.buttons["Zoom Out"].exists)
    }

    func testBackFromADrawerClosesItThenReturnsToTheMap() {
        startGame()
        remote.press(.select)
        let house = app.buttons["House"].firstMatch
        XCTAssertTrue(house.waitForExistence(timeout: Self.patience), "the Town drawer should open")
        snapshot("drawer-open")
        remote.press(.menu)
        let closed = waitUntilGone(house)
        snapshot("drawer-after-back")
        XCTAssertTrue(closed, "Back should close the drawer")
        XCTAssertFalse(app.descendants(matching: .any)["tv.map"].hasFocus, "the first Back only closes the drawer")
        remote.press(.menu)
        waitForFocus(app.descendants(matching: .any)["tv.map"])
        XCTAssertFalse(app.buttons["pause.resume"].exists, "Back from the HUD returns to the map without pausing")
    }

    /// No query between the two presses, so Back arrives while the drawer is still sliding in.
    func testBackWhileADrawerOpensStillClosesIt() {
        startGame()
        remote.press(.select)
        remote.press(.menu)
        XCTAssertTrue(waitUntilGone(app.buttons["House"].firstMatch), "a Back during the drawer's animation was lost")
        snapshot("drawer-back-during-opening")
        XCTAssertFalse(app.descendants(matching: .any)["tv.map"].hasFocus, "that Back only closes the drawer")
        XCTAssertTrue(app.buttons["Town"].hasFocus, "focus stays on the drawer's button")
    }

    func testBackFromTheInspectorReturnsToTheMap() {
        startGame(inHUD: false)
        let callout = openTownCenterCallout()
        remote.press(.select)
        snapshot("inspector-focused")
        let focusedInCallout = callout.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).firstMatch
        XCTAssertTrue(focusedInCallout.waitForExistence(timeout: 5), "select on the selected building focuses its callout")
        remote.press(.menu)
        waitForFocus(app.descendants(matching: .any)["tv.map"])
        XCTAssertFalse(app.buttons["pause.resume"].exists, "Back from the callout returns to the map")
    }

    /// Spec: `platform-shells` / The market on Apple TV. Every row is a button, so the remote
    /// scrolls the whole list, and Back returns to the card's Market button.
    func testTownCenterMarketRowsTakeFocus() {
        startGame(inHUD: false)
        let market = openTownCenterMarket()
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'market.row.'"))
        let first = rows.element(boundBy: 0)
        XCTAssertTrue(first.waitForExistence(timeout: 5), "the market should open")
        waitForFocus(first)
        snapshot("market-open")
        let otherGoods = app.buttons["market.otherGoods"]
        XCTAssertTrue(otherGoods.exists, "goods the island cannot use should collapse under Other goods")
        press(.down, until: otherGoods)
        snapshot("market-last-row")
        let collapsed = rows.count
        remote.press(.select)
        XCTAssertTrue(rows.element(boundBy: collapsed).waitForExistence(timeout: 5), "Other goods should expand")
        snapshot("market-other-goods")
        press(.up, until: app.buttons["market.done"])
        snapshot("market-done")
        remote.press(.menu)
        XCTAssertTrue(first.waitForNonExistence(timeout: 5), "Back should close the market")
        waitForFocus(market)
        snapshot("market-back-on-card")
    }

    /// Spec: `platform-shells` / The market on Apple TV, Focus starts on Buy.
    func testTheMarketOpensWithTheFocusOnTheWantedBuy() {
        startGame(inHUD: false, seed: ["-uiTestSeedWish"])
        openTownCenterMarket()
        let buy = app.buttons["market.buy"]
        XCTAssertTrue(buy.waitForExistence(timeout: 5), "the wanted good should be open")
        waitForFocus(buy)
        snapshot("market-buy-focus")
    }

    /// Selects the town center and presses Market on its card, returning that button.
    @discardableResult
    private func openTownCenterMarket() -> XCUIElement {
        openTownCenterCallout()
        remote.press(.select)
        let market = app.buttons["market.button"]
        focus(market)
        remote.press(.select)
        return market
    }

    /// Presses `direction` until `element` holds focus, at most 60 times.
    private func press(_ direction: XCUIRemote.Button, until element: XCUIElement) {
        var presses = 0
        while !element.hasFocus, presses < 60 {
            remote.press(direction)
            presses += 1
        }
        XCTAssertTrue(element.hasFocus, "\(element.label) should take focus")
    }

    func testPlayPauseInTheHUDReturnsToTheMapOnce() {
        startGame()
        remote.press(.playPause)
        waitForFocus(app.descendants(matching: .any)["tv.map"])
        snapshot("map-after-hud-playpause")
    }

    func testRoutesAndTheManifestEditorWithTheRemote() {
        startGame(seed: ["-uiTestSeedPort"])
        let routes = app.buttons["Ships & islands"]
        XCTAssertTrue(routes.waitForExistence(timeout: 5), "a player port should show the Ships & islands button")
        openAndGoBack(routes, expecting: app.buttons["ships.plan"].firstMatch, snapshot: "panel-routes")

        focus(routes)
        remote.press(.select)
        let newRoute = app.buttons["ships.plan"].firstMatch
        XCTAssertTrue(newRoute.waitForExistence(timeout: 5))
        focus(newRoute)
        snapshot("routes-new-route-focus")
        remote.press(.select)
        let commit = app.buttons["Commit"]
        XCTAssertTrue(commit.waitForExistence(timeout: 5), "New Route should start route mode")

        // The seed puts the reticle on the port: Play/Pause to the map,
        // select adds it as the first stop.
        remote.press(.playPause)
        waitForFocus(app.descendants(matching: .any)["tv.map"])
        remote.press(.select)
        let stop = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "select on the port should add it as a stop")
        snapshot("route-mode-stop")
        let stopChip = app.buttons[stop.label]

        remote.press(.playPause)
        focus(stop)
        remote.press(.select)
        let manifestDone = app.buttons["Done"].firstMatch
        XCTAssertTrue(manifestDone.waitForExistence(timeout: 5), "the stop should open the manifest editor")
        snapshot("manifest-editor")
        goBack(to: stop, name: "manifest editor")

        // Back on the map removes the stop, then leaves route mode.
        remote.press(.playPause)
        waitForFocus(app.descendants(matching: .any)["tv.map"])
        remote.press(.menu)
        let removed = waitUntilGone(stopChip)
        snapshot("route-mode-after-back")
        XCTAssertTrue(removed, "Back in route mode should remove the last stop")
        remote.press(.menu)
        XCTAssertTrue(waitUntilGone(commit), "Back with no stops should leave route mode")
        XCTAssertFalse(app.buttons["pause.resume"].exists, "leaving route mode must not pause")
    }
}
