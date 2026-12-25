import XCTest

/// The shipyard's card with the remote. Spec: `platform-shells` / The
/// shipyard's card takes orders.
extension TVWalkthroughTests {
    func testOrderingAShipWithTheRemote() {
        // The shore seed's shipyard is under the reticle.
        startGame(inHUD: false, seed: ["-uiTestSeedShore", "-uiTestCamera", "24.5,73.5,1"])
        remote.press(.select)
        let callout = app.descendants(matching: .any)["inspector.callout"]
        XCTAssertTrue(callout.waitForExistence(timeout: 5), "select should show the shipyard's card")
        remote.press(.select)
        let cancel = app.buttons["Cancel the order"]
        focus(cancel)
        snapshot("shipyard-ordered")
        remote.press(.select)
        let order = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Order a ship'")).firstMatch
        XCTAssertTrue(order.waitForExistence(timeout: 5), "cancel should offer to order again")
        focus(order)
        snapshot("shipyard-no-order")
        remote.press(.select)
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "an order should offer to cancel it")
    }
}
