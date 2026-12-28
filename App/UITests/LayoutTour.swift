import XCTest

/// Walks through the screens in portrait and landscape and saves a picture of each, to check layouts by eye on a
/// device the command line cannot rotate. Runs only when a folder is given:
///
///     TEST_RUNNER_TOUR_DIR=/tmp/tour xcodebuild test -only-testing:BackgammonUITests/LayoutTour …
final class LayoutTour: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard let path = ProcessInfo.processInfo.environment["TOUR_DIR"] else { throw XCTSkip("no TOUR_DIR") }
        folder = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    private func launch(_ arguments: String...) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(en)"]
        app.launch()
        return app
    }

    private func snap(_ name: String) {
        Thread.sleep(forTimeInterval: 1.2)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }

    /// The game screen alone, both ways up, in the language given by TEST_RUNNER_TOUR_LANGUAGE (French if none).
    func testGameInAnotherLanguage() {
        let language = ProcessInfo.processInfo.environment["TOUR_LANGUAGE"] ?? "fr"
        for (orientation, tag) in [(UIDeviceOrientation.portrait, "portrait"), (.landscapeLeft, "landscape")] {
            XCUIDevice.shared.orientation = orientation
            for demo in ["midgame", "double"] {
                let app = XCUIApplication()
                app.launchArguments = ["-demo", demo, "-demoFrozen", "YES", "-AppleLanguages", "(\(language))"]
                app.launch()
                Thread.sleep(forTimeInterval: 3)
                snap("\(language)-\(tag)-\(demo)")
            }
        }
    }

    func testTour() {
        for (orientation, tag) in [(UIDeviceOrientation.portrait, "portrait"), (.landscapeLeft, "landscape")] {
            XCUIDevice.shared.orientation = orientation
            var app = launch("-demo", "midgame", "-demoFrozen", "YES")
            let thirteen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Point 13,")).firstMatch
            let nine = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Point 9,")).firstMatch
            XCTAssertTrue(thirteen.waitForExistence(timeout: 10))
            // A move by touch works in this orientation.
            thirteen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
            snap("\(tag)-1-game")
            nine.tap()
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(nine.label.contains("1 of yours"), "\(tag): \(nine.label)")
            app.buttons["Hint"].tap()
            snap("\(tag)-2-hint")
            app.buttons["Menu"].tap()
            snap("\(tag)-3-menu")
            app.buttons["Resign Game"].tap()
            snap("\(tag)-4-resign")

            app = launch("-demo", "double")
            snap("\(tag)-5-double")

            for (index, button) in ["New Match", "Stats", "Rules", "Settings"].enumerated() {
                app = launch("-demo", "none")
                if index == 0 { snap("\(tag)-6-home") }
                XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 10))
                app.buttons[button].tap()
                snap("\(tag)-7-\(button.lowercased().replacingOccurrences(of: " ", with: "-"))")
            }
        }
    }
}
