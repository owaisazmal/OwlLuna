import XCTest

/// What the navigator's bars do while pages are selected: Select All, Done, and Move, Duplicate, Tags and Delete for several pages.
@MainActor
final class PageSelectionActionsUITests: XCTestCase {
    private var app: XCUIApplication!
    private var pages = 0

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ name: String) {
        let place = app.windows.firstMatch.frame.width < 700 ? "narrow" : "ipad"
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "bars-\(place)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Opens a seeded notebook at the navigator's grid: Physics II 3 has three pages, Field Journal 5 five.
    private func openGrid(_ title: String, pages: Int, seed: Int, _ extra: [String] = ["-appearance", "light"], bookmarkingFirstPage: Bool = false) {
        XCUIDevice.shared.orientation = .portrait
        self.pages = pages
        app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "pagebars", "-resetStorage", "-seedLibrary", "\(seed)"] + extra
        app.launch()
        let notebook = app.buttons["notebook.\(title)"]
        XCTAssertTrue(app.element("library.scroll").waitForExistence(timeout: 60))
        // At the largest text sizes the library lists only the rows near the screen.
        for _ in 0..<8 where !notebook.waitForExistence(timeout: 3) { app.element("library.scroll").swipeUp() }
        XCTAssertTrue(notebook.waitForExistence(timeout: 5))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        if bookmarkingFirstPage { app.buttons["editor.bookmark"].tap() }
        ribbon.tap()
        XCTAssertTrue(tile(1).waitForExistence(timeout: 10))
    }

    /// The tile or row at a place in the grid. The editor's ribbon, under the sheet, reads the same and is left out.
    private func tile(_ number: Int, of total: Int? = nil) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "Page \(number) of \(total ?? pages)", "editor.ribbon")).firstMatch
    }

    private var count: XCUIElement { app.element("navigator.selection.count") }
    private var done: XCUIElement { app.buttons["navigator.selection.done"] }
    private var actions: [XCUIElement] { ["move", "duplicate", "tags", "delete"].map { app.buttons["navigator.selection.\($0)"] } }

    private func wait(_ element: XCUIElement, _ format: String, _ value: String, _ message: String = "") {
        let predicate = NSPredicate(format: format, value)
        let met = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: 10)
        XCTAssertEqual(met, .completed, "\(message) (\(element.label), \(element.value as? String ?? ""))")
    }

    private func startSelecting(at number: Int) {
        tile(number).press(forDuration: 1.2)
        let select = app.buttons["navigator.page.select"]
        XCTAssertTrue(select.waitForExistence(timeout: 5), "a held page's card has a Select row")
        select.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5), "selecting puts Done in the bar")
        wait(count, "label == %@", "1 selected")
    }

    func testSelectAllDeselectAllAndDoneKeepTheSheetOpen() throws {
        openGrid("Physics II 3", pages: 3, seed: 3)
        XCTAssertTrue(app.element("navigator.tabs").exists)
        let addPage = app.buttons.matching(NSPredicate(format: "label == %@", "Add Page"))
        let addPages = addPage.count
        startSelecting(at: 1)
        XCTAssertFalse(app.element("navigator.tabs").exists, "the tabs make way for the count")
        XCTAssertEqual(addPage.count, addPages - 1, "and so does Add Page")
        let all = app.buttons["navigator.selection.all"]
        XCTAssertEqual(all.label, "Select All")
        XCTAssertEqual(done.label, "1 selected, done")
        XCTAssertTrue(actions.allSatisfy(\.isEnabled))

        tile(2).tap()
        wait(count, "label == %@", "2 selected")
        attach("light")
        all.tap()
        wait(count, "label == %@", "3 selected")
        wait(all, "label == %@", "Deselect All", "every page is ticked")
        all.tap()
        wait(count, "label == %@", "0 selected")
        XCTAssertEqual(all.label, "Select All")
        XCTAssertTrue(actions.allSatisfy { !$0.isEnabled }, "nothing ticked, nothing to act on")
        XCTAssertEqual(done.label, "Done")

        tile(3).tap()
        wait(count, "label == %@", "1 selected", "selecting goes on with nothing ticked")
        let start = count.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 600)), withVelocity: 1500, thenHoldForDuration: 0)
        sleep(1)
        XCTAssertTrue(count.exists, "a swipe down doesn't throw the ticks away")

        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Done stops selecting")
        XCTAssertTrue(app.element("navigator.tabs").waitForExistence(timeout: 5), "the tabs come back")
        XCTAssertTrue(tile(1).exists, "and the sheet stays open")
        XCTAssertFalse(tile(3).isSelected)

        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(tile(1).waitForNonExistence(timeout: 5), "outside selecting, Done closes the sheet")
        app.buttons["editor.ribbon"].tap()
        XCTAssertTrue(tile(1).waitForExistence(timeout: 10))
        XCTAssertFalse(done.exists, "the navigator opens again not selecting")
        XCTAssertTrue(app.element("navigator.tabs").exists)
    }

    func testMoveToTheEndAfterAPageAndToTheStartKeepsThemSelected() throws {
        openGrid("Field Journal 5", pages: 5, seed: 5, bookmarkingFirstPage: true)
        wait(tile(1), "value CONTAINS %@", "Bookmarked")
        startSelecting(at: 1)
        tile(2).tap()
        wait(count, "label == %@", "2 selected")

        let move = app.buttons["navigator.selection.move"]
        move.tap()
        let end = app.buttons["navigator.move.end"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Move 2 Pages"].exists, "the card is named for what it moves")
        attach("move-card")
        end.tap()
        wait(tile(4), "value CONTAINS %@", "Bookmarked", "page 1 went to the end, with page 2 after it")
        wait(count, "label == %@", "2 selected", "the pages stay selected")
        XCTAssertTrue(tile(4).isSelected && tile(5).isSelected)

        move.tap()
        let after = app.buttons["navigator.move.after"]
        XCTAssertTrue(after.waitForExistence(timeout: 5))
        after.tap()
        let field = app.textFields["navigator.move.page"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let confirm = app.buttons["navigator.move.confirm"]
        XCTAssertFalse(confirm.isEnabled, "nothing typed yet")
        field.tap()
        field.typeText("9")
        field.waitUntilStill()
        XCTAssertFalse(confirm.isEnabled, "the notebook has no page 9")
        attach("move-after")
        field.typeText(XCUIKeyboardKey.delete.rawValue + "1")
        field.waitUntilStill()
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        wait(tile(2), "value CONTAINS %@", "Bookmarked", "after page 1")
        XCTAssertTrue(tile(2).isSelected && tile(3).isSelected)

        move.tap()
        let start = app.buttons["navigator.move.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        wait(tile(1), "value CONTAINS %@", "Bookmarked", "to the start")
        move.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Something went wrong"].exists, "moving pages to where they are isn't a failure")
        wait(count, "label == %@", "2 selected")
        XCTAssertTrue(tile(1).isSelected && tile(2).isSelected && !tile(3).isSelected)
    }

    func testDeleteAsksFirstAndOneUndoBringsThePagesBack() throws {
        openGrid("Field Journal 5", pages: 5, seed: 5)
        startSelecting(at: 2)
        tile(3).tap()
        tile(4).tap()
        wait(count, "label == %@", "3 selected")
        app.buttons["navigator.selection.delete"].tap()
        let title = app.staticTexts["Delete 3 pages?"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["You can undo this."].exists)
        attach("delete-notice")
        app.buttons["Delete Pages"].tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "deleting ends selecting")
        XCTAssertTrue(tile(2, of: 2).waitForExistence(timeout: 5))
        XCTAssertFalse(tile(3, of: 2).exists)

        app.buttons["Done"].firstMatch.tap()
        let ribbon = app.buttons["editor.ribbon"]
        wait(ribbon, "label ENDSWITH %@", "of 2")
        app.buttons["editor.undo"].tap()
        wait(ribbon, "label ENDSWITH %@", "of 5", "one undo brings all three back")

        ribbon.tap()
        XCTAssertTrue(tile(1).waitForExistence(timeout: 10))
        startSelecting(at: 1)
        app.buttons["navigator.selection.all"].tap()
        wait(count, "label == %@", "5 selected")
        app.buttons["navigator.selection.delete"].tap()
        XCTAssertTrue(app.staticTexts["Delete all 5 pages?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["The notebook will keep one blank page. You can undo this."].exists, "and says what is left")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Delete all 5 pages?"].waitForNonExistence(timeout: 5))
        wait(count, "label == %@", "5 selected", "Cancel keeps the pages selected")
        XCTAssertTrue(tile(5).exists)
    }

    func testDuplicateSetsTheCopiesTogetherAfterTheLastSelectedPage() throws {
        openGrid("Physics II 3", pages: 3, seed: 3)
        tile(3).press(forDuration: 1.2)
        let bookmark = app.buttons["Bookmark"].firstMatch
        XCTAssertTrue(bookmark.waitForExistence(timeout: 5))
        bookmark.tap()
        wait(tile(3), "value CONTAINS %@", "Bookmarked")
        startSelecting(at: 1)
        tile(2).tap()
        wait(count, "label == %@", "2 selected")
        app.buttons["navigator.selection.duplicate"].tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 10), "duplicating ends selecting")
        XCTAssertTrue(tile(5, of: 5).waitForExistence(timeout: 10))
        wait(tile(5, of: 5), "value CONTAINS %@", "Bookmarked", "the copies sit together after page 2, before page 3")
        attach("duplicated")

        app.buttons["Done"].firstMatch.tap()
        let ribbon = app.buttons["editor.ribbon"]
        wait(ribbon, "label ENDSWITH %@", "of 5")
        app.buttons["editor.undo"].tap()
        wait(ribbon, "label ENDSWITH %@", "of 3", "one undo takes both copies away")
    }

    func testTagsOnTwoPagesThenSelectingEnds() throws {
        openGrid("Physics II 3", pages: 3, seed: 3)
        startSelecting(at: 1)
        tile(3).tap()
        wait(count, "label == %@", "2 selected")
        app.buttons["navigator.selection.tags"].tap()
        let field = app.textFields["tags.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("#Exam ")
        let add = app.buttons["tags.add"]
        add.waitUntilStill()
        add.tap()
        XCTAssertTrue(app.buttons["tags.chip.Exam"].waitForExistence(timeout: 5))
        attach("tags-sheet")
        app.buttons["tags.done"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10))
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "tagging ends selecting")
        wait(tile(1), "value CONTAINS %@", "tagged Exam")
        wait(tile(3), "value CONTAINS %@", "tagged Exam")
        XCTAssertFalse((tile(2).value as? String ?? "").contains("Exam"), "the page left out keeps its tags")
    }

    func testTheBarsInDark() throws {
        openGrid("Field Journal 5", pages: 5, seed: 5, ["-appearance", "dark"])
        startSelecting(at: 2)
        tile(4).tap()
        wait(count, "label == %@", "2 selected")
        attach("dark")
        app.buttons["navigator.selection.move"].tap()
        XCTAssertTrue(app.buttons["navigator.move.end"].waitForExistence(timeout: 5))
        attach("move-card-dark")
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["navigator.move.end"].waitForNonExistence(timeout: 5))
        app.buttons["navigator.selection.delete"].tap()
        XCTAssertTrue(app.staticTexts["Delete 2 pages?"].waitForExistence(timeout: 5))
        attach("delete-notice-dark")
        app.buttons["Cancel"].firstMatch.tap()
        wait(count, "label == %@", "2 selected")
    }

    func testTheBarsAtTheLargestTextSize() throws {
        openGrid("Physics II 3", pages: 3, seed: 3,
                 ["-appearance", "light", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        startSelecting(at: 1)
        app.buttons["navigator.selection.all"].tap()
        wait(count, "label == %@", "3 selected")
        for button in actions + [app.buttons["navigator.selection.all"], done] {
            XCTAssertTrue(button.isHittable, "\(button.identifier) is in reach")
        }
        XCTAssertEqual(app.buttons["navigator.selection.tags"].label, "Tags…", "a symbol still says what it does")
        attach("largest-text")
    }
}
