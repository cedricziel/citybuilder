import XCTest

/// Holding select takes the last placement back. Spec: `tv-remote-controls` / Hold select undoes
/// the last placement.
extension TVWalkthroughTests {
    func testHoldingSelectUndoesAPlacedHouse() {
        startGame()
        let before = money.label
        remote.press(.select)
        let house = app.buttons["House"].firstMatch
        XCTAssertTrue(house.waitForExistence(timeout: 5), "the Town drawer should open")
        focus(house)
        remote.press(.select)
        waitForFocus(map)

        walkToOpenGrass()
        remote.press(.select)
        XCTAssertTrue(undoLabel.waitForExistence(timeout: 5), "placing a house should offer to undo it")
        XCTAssertNotEqual(money.label, before, "the house should cost money")
        snapshot("undo-offer")

        holdSelectToUndo(restoring: before)
        snapshot("undo-done")
    }

    func testHoldingSelectUndoesAPaintedRoadInOneStep() {
        startGame()
        let before = money.label
        let road = app.buttons["Road"].firstMatch
        focus(road)
        remote.press(.select)
        waitForFocus(map)
        walkToOpenGrass()

        // Select starts painting, each click paints the next tile, and select stops.
        remote.press(.select)
        for _ in 0 ..< 3 {
            remote.press(.right)
        }
        remote.press(.select)
        XCTAssertTrue(undoLabel.waitForExistence(timeout: Self.patience), "a painted stretch should be on offer")
        // One undo takes back the stretch, so it has to be more than a tile.
        let tiles = undoLabel.label.firstMatch(of: /(\d+) tiles/).flatMap { Int($0.1) }
        XCTAssertGreaterThanOrEqual(tiles ?? 1, 3, "the road should be a stretch: \(undoLabel.label)")
        XCTAssertNotEqual(money.label, before, "the road should cost money")
        snapshot("undo-road-offer")

        holdSelectToUndo(restoring: before)
        snapshot("undo-road-done")
    }

    /// The tiles under and around the reticle are the town hall's at the start.
    private func walkToOpenGrass() {
        for button in [XCUIRemote.Button](repeating: .right, count: 4) + [XCUIRemote.Button](repeating: .down, count: 3) {
            remote.press(button)
        }
    }

    /// Holds select past the second that undoing takes. All of the money coming back shows that the
    /// whole step went, and its staying shows that letting go placed and painted nothing.
    private func holdSelectToUndo(restoring before: String) {
        remote.press(.select, forDuration: 1.5)
        XCTAssertTrue(waitUntilGone(undoLabel), "the offer should end with the undo")
        let restored = expectation(for: NSPredicate(format: "label == %@", before), evaluatedWith: money)
        wait(for: [restored], timeout: Self.patience)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(money.label, before, "letting go should build nothing")
        XCTAssertTrue(map.hasFocus, "holding select must not move focus")
    }

    private var map: XCUIElement {
        app.descendants(matching: .any)["tv.map"]
    }

    private var money: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] 'Money'")).firstMatch
    }

    private var undoLabel: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'hold to undo'")).firstMatch
    }
}
