import XCTest

/// Selecting pages in the navigator's grid from a held page's card, and dragging the ticked pages as one stack.
@MainActor
final class PageSelectionUITests: XCTestCase {
    private var app: XCUIApplication!
    private var pages = 6

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Opens a seeded notebook at the navigator's grid: the one of six pages, or the one of three, which large text
    /// leaves within reach in the library.
    private func openGrid(_ extra: [String] = ["-appearance", "light"], pages: Int = 6) {
        XCUIDevice.shared.orientation = .portrait
        self.pages = pages
        app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "pageselection", "-resetStorage", "-seedLibrary", "\(pages)", "-drawingInput", "anyInput"] + extra
        app.launch()
        let notebook = app.buttons[pages == 6 ? "notebook.Ideas 6" : "notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 60))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        ribbon.tap()
        XCTAssertTrue(tile(1).waitForExistence(timeout: 10))
    }

    /// The tile or row at a place in the grid. The editor's ribbon, under the sheet, reads the same and is left out.
    private func tile(_ number: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "Page \(number) of \(pages)", "editor.ribbon")).firstMatch
    }

    private func waitUntil(_ element: XCUIElement, isTicked ticked: Bool, _ message: String) {
        let predicate = NSPredicate(format: "selected == %@", NSNumber(value: ticked))
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: 5), .completed, message)
    }

    /// The places that are ticked, read off the tiles.
    private var ticked: [Int] { (1...pages).filter { tile($0).exists && tile($0).isSelected } }

    private func startSelecting(at number: Int) {
        tile(number).press(forDuration: 1.2)
        let select = app.buttons["navigator.page.select"]
        XCTAssertTrue(select.waitForExistence(timeout: 5), "a held page's card has a Select row")
        select.tap()
        waitUntil(tile(number), isTicked: true, "Select ticks the page that was held")
    }

    /// A slow drag from one tile to another, held long enough at the start for the page to lift.
    private func drag(_ from: Int, onto target: Int) {
        tile(from).press(forDuration: 1, thenDragTo: tile(target), withVelocity: 220, thenHoldForDuration: 0.6)
    }

    func testSelectingStartsFromAHeldPagesCardAndATapTicks() throws {
        openGrid()
        XCTAssertEqual(ticked, [], "nothing is ticked until selecting starts")
        startSelecting(at: 2)
        XCTAssertEqual(ticked, [2], "the current page isn't ticked for being current")

        tile(1).tap()
        waitUntil(tile(1), isTicked: true, "a tap ticks the current page")
        XCTAssertTrue(app.buttons["Page 1 of 6, current"].isHittable, "and doesn't open it")
        tile(3).tap()
        waitUntil(tile(3), isTicked: true, "a tap ticks a page")
        XCTAssertEqual(ticked, [1, 2, 3])
        attach("grid-tiles-light")

        tile(2).tap()
        waitUntil(tile(2), isTicked: false, "a tap on a ticked page unticks it")
        XCTAssertEqual(ticked, [1, 3])

        tile(4).press(forDuration: 1.2)
        XCTAssertFalse(app.buttons["navigator.page.select"].waitForExistence(timeout: 2), "a held page has no card while selecting")
        XCTAssertEqual(ticked, [1, 3], "and holding it ticks nothing")
        tile(3).press(forDuration: 1.2)
        XCTAssertEqual(ticked, [1, 3], "a ticked page held and let go stays ticked")
        XCTAssertTrue(app.buttons["Page 1 of 6, current"].isHittable, "the grid is still open")
    }

    func testTickedPagesAreDraggedAsOneStack() throws {
        openGrid()
        startSelecting(at: 1)
        tile(2).tap()
        waitUntil(tile(2), isTicked: true, "the second page is ticked")

        // Pages 1 and 2 go after page 5 together: 3 4 5 1 2 6.
        drag(1, onto: 5)
        XCTAssertTrue(app.buttons["Page 4 of 6, current"].waitForExistence(timeout: 5), "the page the notebook is open at moved with the stack")
        XCTAssertEqual(ticked, [4, 5], "the pages that moved stay ticked, and stand together")
        attach("grid-stack-dropped")

        // A page that isn't ticked is dragged alone, onto a ticked one too: 4 5 1 3 2 6.
        drag(1, onto: 4)
        XCTAssertTrue(app.buttons["Page 3 of 6, current"].waitForExistence(timeout: 5), "one page took the place of the page it was dropped on")
        XCTAssertEqual(ticked, [3, 5])

        // A drop on one of the pages in the stack changes nothing.
        drag(3, onto: 5)
        XCTAssertTrue(app.buttons["Page 3 of 6, current"].waitForExistence(timeout: 5))
        XCTAssertEqual(ticked, [3, 5])

        // Apart, they are gathered where they are dropped: 4 5 1 3 2 6 becomes 1 2 4 5 3 6.
        drag(5, onto: 1)
        XCTAssertTrue(app.buttons["Page 1 of 6, current"].waitForExistence(timeout: 5), "the stack lands before an earlier page")
        XCTAssertEqual(ticked, [1, 2])
    }

    func testTickedTilesAtNightOnChalkboard() throws {
        openGrid(["-appearance", "dark"])
        app.buttons["Done"].firstMatch.tap()
        app.chooseFromMore("Change Paper…", in: "Page")
        let chalkboard = app.buttons["Chalkboard"].firstMatch
        XCTAssertTrue(chalkboard.waitForExistence(timeout: 10))
        chalkboard.tap()
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(chalkboard.waitForNonExistence(timeout: 10))
        app.buttons["editor.ribbon"].tap()
        XCTAssertTrue(tile(1).waitForExistence(timeout: 10))

        startSelecting(at: 1)
        tile(3).tap()
        waitUntil(tile(3), isTicked: true, "a page is ticked at night")
        XCTAssertEqual(ticked, [1, 3])
        attach("grid-tiles-dark")
    }

    func testTickedRowsAtAnAccessibilityTextSize() throws {
        openGrid(["-appearance", "light", "-increaseContrast", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"], pages: 3)
        startSelecting(at: 2)
        tile(1).tap()
        waitUntil(tile(1), isTicked: true, "a tap ticks a row")
        XCTAssertEqual(ticked, [1, 2])
        attach("grid-rows-accessibility")

        // Rows are dragged as tiles are: 1 and 2 go after 3.
        drag(1, onto: 3)
        XCTAssertTrue(app.buttons["Page 2 of 3, current"].waitForExistence(timeout: 5), "ticked rows move as one stack")
        XCTAssertEqual(ticked, [2, 3])
        tile(2).tap()
        waitUntil(tile(2), isTicked: false, "a tap unticks a row")
    }
}
