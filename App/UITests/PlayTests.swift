import XCTest

/// Plays a turn by touch in a prepared position: tap to move, drag to move, undo, and Done.
final class PlayTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // The player has 4-2 to play, with four checkers on the 13 point and three on the 8 point.
        // English, whatever the simulator is set to: the test finds things by their English names.
        app.launchArguments = ["-demo", "midgame", "-demoFrozen", "YES", "-AppleLanguages", "(en)"]
        app.launch()
    }

    private func point(_ number: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Point \(number),")).firstMatch
    }

    private func waitForLabel(_ element: XCUIElement, containing text: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = expectation(for: NSPredicate(format: "label CONTAINS %@", text), evaluatedWith: element)
        XCTAssertEqual(XCTWaiter().wait(for: [found], timeout: 5), .completed, "\"\(element.label)\" does not contain \"\(text)\"", file: file, line: line)
    }

    func testTapDragUndoAndFinish() {
        XCTAssertTrue(point(13).waitForExistence(timeout: 10))
        waitForLabel(point(13), containing: "4 of yours")
        XCTAssertFalse(app.buttons["Done"].isEnabled)

        // Taps on the wooden frame and in the middle of the board do nothing (the frame once crashed the app).
        point(13).coordinate(withNormalizedOffset: CGVector(dx: -0.15, dy: 0.5)).tap()
        point(13).coordinate(withNormalizedOffset: CGVector(dx: -0.15, dy: 0.01)).tap()
        point(1).coordinate(withNormalizedOffset: CGVector(dx: 2.6, dy: 0.99)).tap()
        point(18).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)).tap()
        waitForLabel(point(13), containing: "4 of yours")

        // Tap a checker, then the marker four points on. The taps are a little off target on purpose.

        point(13).coordinate(withNormalizedOffset: CGVector(dx: -0.1, dy: 0.2)).tap()
        waitForLabel(point(13), containing: "selected")
        waitForLabel(point(9), containing: "can move here")
        point(9).coordinate(withNormalizedOffset: CGVector(dx: -0.3, dy: 0.5)).tap()
        waitForLabel(point(9), containing: "1 of yours")
        waitForLabel(point(13), containing: "3 of yours")

        // Take it back.
        app.buttons["Undo"].tap()
        waitForLabel(point(13), containing: "4 of yours")
        waitForLabel(point(9), containing: "empty")

        // A move with both dice comes back in one go, not half way.
        point(13).tap()
        waitForLabel(point(7), containing: "can move here")
        point(7).tap()
        waitForLabel(point(13), containing: "3 of yours")
        app.buttons["Undo"].tap()
        waitForLabel(point(13), containing: "4 of yours")
        XCTAssertFalse(app.buttons["Undo"].isEnabled)

        // Drag a checker from the 8 point to the 6 point with the 2.
        let from = point(8).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        // Dropped a little short, between the 7 and 6 points.
        let to = point(6).coordinate(withNormalizedOffset: CGVector(dx: -0.3, dy: 0.7))
        from.press(forDuration: 0.2, thenDragTo: to)
        waitForLabel(point(6), containing: "5 of yours")
        waitForLabel(point(8), containing: "2 of yours")

        // A drag to somewhere the checker cannot go leaves everything where it was.
        point(13).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).press(forDuration: 0.2, thenDragTo: point(1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)))
        waitForLabel(point(13), containing: "4 of yours")

        // The checker is still picked up after the failed drag. Play the 4 with it and end the turn;
        // the computer replies and it is the player's roll again.
        waitForLabel(point(13), containing: "selected")
        point(9).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        waitForLabel(point(9), containing: "1 of yours")
        XCTAssertTrue(app.buttons["Done"].isEnabled)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Roll"].firstMatch.waitForExistence(timeout: 20))
    }
}
