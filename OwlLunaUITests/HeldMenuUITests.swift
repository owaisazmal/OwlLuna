import XCTest

/// Holding something with a menu of its own opens the menu, and letting go doesn't also tap it.
@MainActor
final class HeldMenuUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testHoldingADeskCardOpensItsMenuWithoutOpeningIt() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "heldmenu", "-resetStorage", "-seedLibrary", "2"]
        app.launch()
        let start = app.buttons["Start a daily journal"]
        XCTAssertTrue(start.waitForExistence(timeout: 30))
        start.press(forDuration: 1.2)
        XCTAssertFalse(app.buttons["editor.ribbon"].waitForExistence(timeout: 3), "holding the card doesn't start the journal")
        let hide = app.buttons["Don't Show Again"]
        XCTAssertTrue(hide.waitForExistence(timeout: 5), "it opens the card's menu")
        hide.tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
    }

    func testTheChevronBesideNewOpensItsCardWithoutStartingANotebook() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .phone, "an iPhone's bar is too narrow for the chevron")
        // Upright with the sidebar open the bar is under 600 points, where New stands alone.
        XCUIDevice.shared.orientation = .landscapeLeft
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "heldmenu", "-resetStorage", "-seedLibrary", "2"]
        app.launch()
        let chevron = app.buttons["New Menu"].firstMatch
        XCTAssertTrue(chevron.waitForExistence(timeout: 30), "the chevron stands beside New once the library has notebooks")
        chevron.tap()
        let importPDF = app.buttons["Import PDF…"].firstMatch
        XCTAssertTrue(importPDF.waitForExistence(timeout: 5), "a tap on the chevron opens the New card")
        XCTAssertFalse(app.textFields["Title"].exists, "the chevron doesn't start a notebook")
        app.buttons["New Notebook"].firstMatch.tap()
        XCTAssertTrue(app.textFields["Title"].waitForExistence(timeout: 10), "the card's rows still work")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(app.textFields["Title"].waitForNonExistence(timeout: 5))
        app.buttons["New"].firstMatch.press(forDuration: 1)
        XCTAssertTrue(importPDF.waitForExistence(timeout: 5), "holding New still opens the card")
        XCTAssertFalse(app.textFields["Title"].exists, "letting go of a held New doesn't start a notebook")
    }

    func testHoldingNewOpensItsCardWithoutStartingANotebook() throws {
        try holdNew(textSize: nil)
    }

    /// A held bar button shows the Large Content Viewer at these sizes, and New's card still has to open.
    func testHoldingNewOpensItsCardAtAnAccessibilityTextSize() throws {
        try holdNew(textSize: "UICTContentSizeCategoryAccessibilityL")
    }

    /// Upright beside the sidebar New stands alone on an 11-inch iPad, and turned it has its chevron: a hold opens the card from both.
    private func holdNew(textSize: String?) throws {
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        XCUIDevice.shared.orientation = .portrait
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "heldmenu", "-resetStorage", "-seedLibrary", "2"]
            + (textSize.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? [])
        app.launch()
        let new = app.buttons["New"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout: 30), "New is in the bar")
        let importPDF = app.buttons["Import PDF…"].firstMatch, title = app.textFields["Title"], cancel = app.buttons["Cancel"].firstMatch
        new.press(forDuration: 1)
        XCTAssertTrue(importPDF.waitForExistence(timeout: 5), "holding New opens its card")
        XCTAssertFalse(title.exists, "letting go of a held New doesn't start a notebook")
        // At this size a folded Duo's keyboard pushes the sheet's Cancel off the top of the screen, so the iPad checks the rest.
        if phone, textSize != nil { return }
        app.buttons["New Notebook"].firstMatch.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 10), "the card's rows work")
        cancel.waitUntilStill()
        cancel.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
        new.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 10), "a tap on New still starts a notebook")
        cancel.waitUntilStill()
        cancel.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
        if phone { return }
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["New Menu"].firstMatch.waitForExistence(timeout: 10), "turned, the bar has room for the chevron")
        new.press(forDuration: 1)
        XCTAssertTrue(importPDF.waitForExistence(timeout: 5), "holding New beside its chevron opens the card")
        XCTAssertFalse(title.exists, "and doesn't start a notebook")
    }

    func testHoldingThePageRibbonOpensOnlyGoToPageAndATapOnlyTheNavigator() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "heldmenu", "-resetStorage", "-seedLibrary", "2", "-seedHandwriting"]
        app.launch()
        let notebook = app.buttons["notebook.Study Notes"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"], number = app.textFields["Page"], navigator = app.element("navigator.goto")
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        var holds: [(by: String, page: Int, hold: () -> Void)] = [("a finger", 2, { ribbon.press(forDuration: 1) })]
        if XCUIDevice.shared.supportsPointerInteraction {
            holds += [("the pointer", 1, { ribbon.click(forDuration: 1, thenDragTo: ribbon) }), ("a right-click", 2, { ribbon.rightClick() })]
        }
        for (by, page, hold) in holds {
            hold()
            XCTAssertTrue(number.waitForExistence(timeout: 5), "held by \(by), the ribbon opens Go to Page")
            // Return is Go too.
            number.typeText(by == "the pointer" ? "\(page)\n" : "\(page)")
            if by != "the pointer" { app.buttons["Go"].tapWhenStill() }
            wait(for: ribbon, until: NSPredicate(format: "label == 'Page \(page) of 2'"), timeout: 10, "Go, after \(by)")
            // A navigator that was asked for too would have waited for the card to go.
            XCTAssertFalse(navigator.waitForExistence(timeout: 3), "letting go after \(by) doesn't open the navigator")
        }
        ribbon.press(forDuration: 1)
        XCTAssertTrue(number.waitForExistence(timeout: 5))
        number.typeText("-1")
        app.buttons["Go"].tapWhenStill()
        XCTAssertTrue(number.waitForNonExistence(timeout: 5))
        XCTAssertEqual(ribbon.label, "Page 2 of 2", "no page has that number")
        ribbon.waitUntilStill()
        ribbon.tap()
        XCTAssertTrue(navigator.waitForExistence(timeout: 10), "a tap opens the navigator")
        XCTAssertFalse(number.exists, "and not Go to Page")
    }

    func testHoldingYourOwnStickerOpensItsMenuWithoutPlacingIt() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "heldmenu", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.canvas.1"].waitForExistence(timeout: 20))
        app.buttons["Add"].firstMatch.tap()
        app.buttons["Sticker…"].firstMatch.tap()
        let new = app.buttons["sticker.new"]
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        new.tap()
        let photo = try app.firstPhotoInPicker()
        sleep(1)
        photo.tap()
        let mine = app.buttons["sticker.mine.1"]
        let whole = app.buttons["Use Whole Photo"]
        let deadline = Date().addingTimeInterval(40)
        while !mine.exists, !whole.exists, Date() < deadline { usleep(500_000) }
        if whole.exists { whole.tap() }
        XCTAssertTrue(mine.waitForExistence(timeout: 20))
        sleep(1)
        mine.press(forDuration: 1.2)
        XCTAssertFalse(app.images["Sticker"].waitForExistence(timeout: 3), "holding your sticker doesn't put it on the page")
        let delete = app.buttons["Delete Sticker"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "it opens the sticker's menu")
        delete.tap()
        XCTAssertTrue(mine.waitForNonExistence(timeout: 5))
        XCTAssertTrue(new.exists, "the drawer stays open")
    }
}
