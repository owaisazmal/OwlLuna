import XCTest

/// Pulling past the last page adds a page like it, in the stack and one page at a time; on an iPhone the card under
/// the last page still adds one.
@MainActor
final class AddPageAtEndUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Opens a notebook of three ruled Letter pages where only the Pencil draws, so a finger scrolls.
    private func openNotebook(_ app: XCUIApplication, flow: String = "continuous") -> XCUIElement {
        app.launchArguments = ["-storageRoot", "pullToAdd", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "pencilOnly", "-pageFlow", flow]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        XCTAssertTrue(app.element("page.canvas.1").waitForExistence(timeout: 20))
        XCTAssertEqual(ribbon.label, "Page 1 of 3")
        return ribbon
    }

    private func fling(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: 3000, thenHoldForDuration: 0)
    }

    /// Flings down until the last page has been current for two flings. A fling at the foot only bounces.
    private func scrollToEnd(_ app: XCUIApplication, ribbon: XCUIElement) {
        var atLast = 0
        for _ in 0..<6 where atLast < 2 {
            fling(app)
            sleep(1)
            if ribbon.label == "Page 3 of 3" { atLast += 1 }
        }
        XCTAssertEqual(ribbon.label, "Page 3 of 3")
    }

    /// A slow drag up from the middle of the screen, held at the end. A synthesized hold sends no events, so the lift
    /// is as fast as the drag: slow enough to stay well under a fling.
    private func pullUp(_ app: XCUIApplication, by share: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55 - share)), withVelocity: 300, thenHoldForDuration: 0.4)
    }

    func testAFullPullAddsOnePageLikeTheLastAndAShortOneAddsNone() throws {
        let app = XCUIApplication()
        let ribbon = openNotebook(app)
        scrollToEnd(app, ribbon: ribbon)

        pullUp(app, by: 0.05)
        sleep(1)
        XCTAssertEqual(ribbon.label, "Page 3 of 3", "a short pull falls back")
        XCTAssertFalse(app.element("page.canvas.4").exists)
        XCTAssertFalse(app.element("editor.pullToAdd").exists, "and its view goes")

        pullUp(app, by: 0.4)
        wait(for: ribbon, until: NSPredicate(format: "label == 'Page 4 of 4'"), timeout: 10)
        let added = app.element("page.canvas.4"), last = app.element("page.canvas.3")
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        XCTAssertTrue(last.exists)
        XCTAssertEqual(added.frame.width, last.frame.width, accuracy: 1, "the new page is the size of the last")
        sleep(1)
        XCTAssertGreaterThan(added.frame.height, 0)
        XCTAssertFalse(app.element("editor.pullToAdd").exists)
        attach(app, "pulled-page-added")

        app.buttons["Undo"].firstMatch.tap()
        wait(for: ribbon, until: NSPredicate(format: "label == 'Page 3 of 3'"), timeout: 10)
    }

    func testAFastFlingFromTheFootAddsNothing() throws {
        let app = XCUIApplication()
        let ribbon = openNotebook(app)
        scrollToEnd(app, ribbon: ribbon)
        for _ in 0..<2 {
            fling(app)
            sleep(1)
        }
        XCTAssertEqual(ribbon.label, "Page 3 of 3", "people flick twice to reach the end")
        XCTAssertFalse(app.element("page.canvas.4").exists)
        XCTAssertFalse(app.element("editor.pullToAdd").exists)
    }

    func testOnePageAtATimeASwipePastTheLastPageAddsOneAndTurnsToIt() throws {
        let app = XCUIApplication()
        let ribbon = openNotebook(app, flow: "single")
        XCTAssertFalse(app.element("page.canvas.2").exists, "one page at a time")
        // Held at the end: on a slow machine a quick swipe is over before the page has moved far enough, and it springs back.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)), far = app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5))
        for page in 2...3 {
            start.press(forDuration: 0.1, thenDragTo: far, withVelocity: 600, thenHoldForDuration: 0.4)
            wait(for: ribbon, until: NSPredicate(format: "label == 'Page \(page) of 3'"), timeout: 10)
            sleep(1)
        }
        start.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)), withVelocity: 300, thenHoldForDuration: 0.4)
        sleep(1)
        XCTAssertEqual(ribbon.label, "Page 3 of 3", "a short swipe past the last page falls back")

        start.press(forDuration: 0.1, thenDragTo: far, withVelocity: 300, thenHoldForDuration: 0.4)
        wait(for: ribbon, until: NSPredicate(format: "label == 'Page 4 of 4'"), timeout: 10)
        XCTAssertTrue(app.element("page.canvas.4").waitForExistence(timeout: 5), "the new page is turned to")
        XCTAssertTrue(app.element("page.canvas.3").waitForNonExistence(timeout: 5))
        attach(app, "swiped-page-added")
    }

    func testOnAnIPhoneTheCardUnderTheLastPageAddsOne() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "only an iPhone has the card")
        let app = XCUIApplication()
        let ribbon = openNotebook(app)
        scrollToEnd(app, ribbon: ribbon)
        let card = app.buttons["editor.addPage"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        wait(for: ribbon, until: NSPredicate(format: "label == 'Page 4 of 4'"), timeout: 10)
        XCTAssertTrue(app.element("page.canvas.4").waitForExistence(timeout: 5))
        attach(app, "card-page-added")
    }
}
