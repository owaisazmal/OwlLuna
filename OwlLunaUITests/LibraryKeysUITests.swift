import XCTest

/// The library's keyboard shortcuts straight after a launch, before anything on screen has been touched.
@MainActor
final class LibraryKeysUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCommandFReachesTheSearchFieldStraightAfterLaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "librarykeys", "-resetStorage", "-seedLibrary", "3"]
        app.launch()
        XCTAssertTrue(app.buttons["notebook.Cell Biology 1"].waitForExistence(timeout: 30))
        let field = app.element("library.search")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value(forKey: "hasKeyboardFocus") as? Bool, false)
        // The shortcut is taken up a moment after the library shows, out of the way of its first frame.
        let focused = NSPredicate(format: "hasKeyboardFocus == true")
        var tries = 0
        repeat {
            app.typeKey("f", modifierFlags: .command)
            tries += 1
        } while XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: focused, object: field)], timeout: 1) != .completed && tries < 4
        XCTAssertEqual(field.value(forKey: "hasKeyboardFocus") as? Bool, true, "⌘F reaches the search field within a few seconds of launch")
    }
}
