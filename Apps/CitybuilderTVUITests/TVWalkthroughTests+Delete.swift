import XCTest

/// Deleting towns from Your Towns, and leaving the app just after an autosave.
/// Spec: `safe-town-saves` (`saved-towns` / Delete a town). Both launch with
/// `-uiTestAutosave`, so that quitting a town saves it.
extension TVWalkthroughTests {
    func testDeletingTownsWithTheRemote() {
        startGame(seed: ["-uiTestAutosave"])
        quitToTitle()
        startAnotherGame()
        quitToTitle()

        let yourTowns = app.buttons["title.yourTowns"]
        focus(yourTowns)
        remote.press(.select)
        // The list's cell takes the focus, not the button in it.
        let rows = app.cells.containing(.button, identifier: "towns.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "Your Towns did not open")
        XCTAssertEqual(rows.count, 2)
        waitForFocus(rows.firstMatch)
        // The rest of a row's label says how long ago it was played.
        let other = rows.element(boundBy: 1).label.prefix { $0 != "," }

        deleteFocusedTown()
        wait(for: [expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: rows)], timeout: 5)
        waitForFocus(rows.firstMatch)
        XCTAssertEqual(rows.firstMatch.label.prefix { $0 != "," }, other, "the other town should remain")
        snapshot("towns-after-delete")

        deleteFocusedTown()
        // The last town is gone, so the sheet closes onto a first launch's title.
        XCTAssertTrue(waitUntilGone(rows.firstMatch), "the sheet should close")
        waitForFocus(app.buttons["title.newGame"])
        XCTAssertFalse(yourTowns.exists)
        XCTAssertFalse(app.buttons["title.continue"].exists)
        snapshot("title-after-deleting-all")
    }

    func testLeavingForTheHomeScreenAfterAnAutosave() {
        startGame(seed: ["-uiTestAutosave"])
        // A season change autosaves once the last attempt is two minutes old.
        Thread.sleep(forTimeInterval: 190)
        focus(app.buttons["Pause"])
        remote.press(.select)
        XCTAssertTrue(app.staticTexts["pause.autosaved"].waitForExistence(timeout: 5), "no autosave yet")
        snapshot("autosaved")
        remote.press(.menu)
        XCTAssertTrue(waitUntilGone(app.buttons["pause.resume"]))

        remote.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.state == .runningBackgroundSuspended)
        // Long enough for the background time to be given back.
        Thread.sleep(forTimeInterval: 40)
        app.activate()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 10), "the game should still be there")
        snapshot("back-from-home")
    }

    private func startAnotherGame() {
        let newGame = app.buttons["title.newGame"]
        focus(newGame)
        remote.press(.select)
        let start = app.buttons["newGame.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        waitForFocus(start)
        remote.press(.select)
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 10))
        remote.press(.playPause)
        waitForFocus(app.buttons["Town"])
    }

    private func quitToTitle() {
        focus(app.buttons["Pause"])
        remote.press(.select)
        let quit = app.buttons["pause.quitToTitle"]
        XCTAssertTrue(quit.waitForExistence(timeout: 5))
        focus(quit)
        remote.press(.select)
        XCTAssertTrue(app.buttons["title.newGame"].waitForExistence(timeout: 10), "Quit to Title did not")
    }

    /// Long press, Delete…, confirm. The alert opens with the focus on keeping the town.
    private func deleteFocusedTown() {
        remote.press(.select, forDuration: 1.5)
        // A menu item is a cell; its icon carries the label.
        let delete = app.cells.containing(.other, identifier: "trash").firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "a long press should open the town's menu")
        snapshot("town-menu")
        focus(delete)
        remote.press(.select)
        let confirm = app.buttons["Delete Town"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask first")
        // A stray select must not delete.
        XCTAssertTrue(focusedButton("Keep Town").waitForExistence(timeout: 5), "the alert should open on Keep Town")
        snapshot("delete-confirm")
        remote.press(.right)
        XCTAssertTrue(focusedButton("Delete Town").waitForExistence(timeout: 5))
        remote.press(.select)
        XCTAssertTrue(waitUntilGone(confirm))
    }

    /// An alert holds each button twice, and only one copy reports the focus.
    private func focusedButton(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND hasFocus == true", label)).firstMatch
    }
}
