import XCTest

/// The top of the library gives each tap to what is under the finger: the search field, Sort and Select, and above them the tap that scrolls to the top.
@MainActor
final class LibraryTopTapUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// A fresh library scrolled down, with how far up its first notebook stood before.
    private func scrolledLibrary() -> (app: XCUIApplication, notebook: XCUIElement, top: CGFloat) {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "librarytop", "-resetStorage", "-seedLibrary", "3", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["library.select"].firstMatch.waitForExistence(timeout: 30), "the library is up")
        let notebook = app.buttons["notebook.Cell Biology 1"].firstMatch
        let top = notebook.frame.minY
        app.swipeUp(velocity: .slow)
        sleep(1)
        XCTAssertLessThan(notebook.frame.minY, top - 100, "the library has scrolled")
        return (app, notebook, top)
    }

    /// A folded iPhone Duo keeps the screen's top 16 points for the tap that scrolls to the top, so the library's row there starts under them.
    func testSearchSortAndSelectAnswerATapOnTheirTopEdgeWhileTheLibraryIsScrolled() {
        XCUIDevice.shared.orientation = .portrait
        for control in ["select", "sort", "search"] {
            let (app, notebook, _) = scrolledLibrary()
            let select = app.buttons["library.select"].firstMatch, search = app.element("library.search")
            let target = control == "select" ? select : control == "sort" ? app.buttons["Sort"].firstMatch : search
            let scrolled = notebook.frame.minY
            // The field's plate is as tall as Select beside it; the field itself is only the line of text.
            let edge = (control == "search" && abs(search.frame.midY - select.frame.midY) < 22 ? select : target).frame.minY + 1
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: target.frame.midX, dy: edge)).tap()
            switch control {
            case "select":
                XCTAssertTrue(app.buttons["library.done"].firstMatch.waitForExistence(timeout: 5), "a tap on Select's top edge starts a selection")
            case "sort":
                XCTAssertTrue(app.buttons["Date Created"].firstMatch.waitForExistence(timeout: 5), "a tap on Sort's top edge opens its menu")
                XCTAssertEqual(notebook.frame.minY, scrolled, accuracy: 1, "and the library stays where it was")
            default:
                wait(for: [expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: search)], timeout: 5)
                XCTAssertEqual(notebook.frame.minY, scrolled, accuracy: 1, "a tap on the search field's top edge leaves the library where it was")
            }
            app.terminate()
        }
    }

    func testATapOnTheTopOfTheScreenScrollsTheLibraryToItsTop() {
        XCUIDevice.shared.orientation = .portrait
        let (app, notebook, top) = scrolledLibrary()
        // Over the library's own column, since the tap scrolls what is under it, and clear of an iPhone's rounded corner and its camera.
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: notebook.frame.midX, dy: 12)).tap()
        let deadline = Date().addingTimeInterval(10)
        while abs(notebook.frame.minY - top) >= 1, Date() < deadline { usleep(300_000) }
        XCTAssertEqual(notebook.frame.minY, top, accuracy: 1, "the library is back where it opened, no higher and no lower")
    }

    /// The row's paper stops a tap: none goes on to the notebook that has scrolled underneath.
    func testATapOnThePaperUnderTheSearchFieldStopsThere() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "an iPad's bar holds the search field, with the bar's own ground under it")
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "librarytop", "-resetStorage", "-seedLibrary", "14", "-libraryLayout", "list", "-AppleLanguages", "(en)"]
        app.launch()
        let select = app.buttons["library.select"].firstMatch
        XCTAssertTrue(select.waitForExistence(timeout: 30), "the library is up")
        select.tap()
        XCTAssertTrue(app.buttons["library.done"].firstMatch.waitForExistence(timeout: 5), "Select starts a selection")
        // The field's plate is 44 points tall round its line of text, and the row's paper ends 8 points below the plate.
        let search = app.element("library.search")
        let paper = CGPoint(x: search.frame.midX, y: search.frame.midY + 26), below = CGPoint(x: paper.x, y: paper.y + 16)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'notebook.'"))
        app.swipeUp(velocity: .slow)
        var under: String?
        for _ in 0..<8 {
            // A tap on a list still coasting only stops it.
            sleep(1)
            under = rows.allElementsBoundByIndex.first { $0.frame.minY + 8 < paper.y && $0.frame.maxY - 8 > below.y }?.identifier
            if under != nil { break }
            let middle = origin.withOffset(CGVector(dx: paper.x, dy: app.windows.firstMatch.frame.midY))
            middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -30)), withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        // By name from here on: the list drops rows that have scrolled away, and a row's place in the count moves with them.
        let notebook = app.buttons[try XCTUnwrap(under, "a notebook lies half under the search field's row")].firstMatch
        origin.withOffset(CGVector(dx: paper.x, dy: paper.y)).tap()
        sleep(1)
        XCTAssertFalse(notebook.isSelected, "a tap on the row's paper stops there, and the notebook under it stays unticked")
        origin.withOffset(CGVector(dx: below.x, dy: below.y)).tap()
        wait(for: [expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: notebook)], timeout: 5)
        XCTAssertTrue(app.buttons["library.done"].firstMatch.exists, "the selection goes on")
    }
}
