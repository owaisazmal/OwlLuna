import XCTest

/// The zoom after the title: a blind of values under the percentage and a lock that holds the pages, or both in More where the bar has no room.
@MainActor
final class ZoomControlUITests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openNotebook(_ app: XCUIApplication, appearance: String = "light", extra: [String] = []) -> XCUIElement {
        app.launchArguments = ["-storageRoot", "zoomcontrol", "-resetStorage", "-seedLibrary", "2", "-drawingInput", "anyInput", "-freshToolPresets",
                               "-appearance", appearance] + extra
        app.launch()
        let notebook = app.buttons["notebook.Cell Biology 1"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let page = app.element("page.canvas.1")
        XCTAssertTrue(page.waitForExistence(timeout: 20))
        page.waitUntilStill()
        return page
    }

    /// The notebook open where the bar has the zoom, with the zoom and its lock.
    private func openWithZoomInBar(_ app: XCUIApplication, appearance: String = "light") throws -> (page: XCUIElement, zoom: XCUIElement, lock: XCUIElement) {
        let page = openNotebook(app, appearance: appearance), zoom = app.buttons["editor.zoom"], lock = app.buttons["editor.zoom.lock"]
        let shown = zoom.waitForExistence(timeout: 5)
        if UIDevice.current.userInterfaceIdiom == .phone { try XCTSkipUnless(shown, "this iPhone has the zoom in More") }
        XCTAssertTrue(shown, "the zoom is in the bar")
        XCTAssertEqual(zoom.value as? String, "100%")
        return (page, zoom, lock)
    }

    private func pick(_ percent: Int, from zoom: XCUIElement, in app: XCUIApplication) {
        zoom.tap()
        let value = app.buttons["editor.zoom.\(percent)"]
        XCTAssertTrue(value.waitForExistence(timeout: 5), "\(percent) per cent in the blind")
        value.tap()
        XCTAssertTrue(value.waitForNonExistence(timeout: 5), "the blind goes once a value is picked")
        wait(for: zoom, until: NSPredicate(format: "value == '\(percent)%'"))
    }

    func testAValueFromTheBlindSetsTheZoom() throws {
        let app = XCUIApplication(), (page, zoom, lock) = try openWithZoomInBar(app), whole = page.frame.width
        XCTAssertLessThan(app.buttons["editor.title"].frame.maxX, zoom.frame.minX, "the zoom stands after the title")
        XCTAssertLessThan(lock.frame.maxX, app.buttons["editor.undo"].frame.minX, "and clear of the buttons")

        zoom.tap()
        XCTAssertTrue(app.buttons["editor.zoom.100"].waitForExistence(timeout: 5), "the blind")
        XCTAssertTrue(app.buttons["editor.zoom.100"].isSelected)
        XCTAssertFalse(app.buttons["editor.zoom.125"].isSelected)
        app.buttons["editor.zoom.100"].waitUntilStill()
        attach(app, "zoom-blind")
        zoom.tap()
        XCTAssertTrue(app.buttons["editor.zoom.100"].waitForNonExistence(timeout: 5), "the percentage closes it again")

        pick(50, from: zoom, in: app)
        page.waitUntilStill()
        XCTAssertEqual(page.frame.width, whole / 2, accuracy: 1, "at 50 per cent the page is half as wide")
        pick(150, from: zoom, in: app)
        pick(100, from: zoom, in: app)
        page.waitUntilStill()
        XCTAssertEqual(page.frame.width, whole, accuracy: 0.5, "at 100 per cent it is as wide as it opened")
    }

    func testTheLockHoldsThePagesAgainstAPinch() throws {
        let app = XCUIApplication(), (page, zoom, lock) = try openWithZoomInBar(app, appearance: "dark"), whole = page.frame.width
        XCTAssertEqual(lock.label, "Lock Zoom")
        lock.tap()
        wait(for: lock, until: NSPredicate(format: "label == 'Unlock Zoom'"))
        attach(app, "zoom-locked-dark")
        page.pinch(withScale: 3, velocity: 1.5)
        page.waitUntilStill()
        XCTAssertEqual(zoom.value as? String, "100%", "a pinch leaves a locked zoom")
        XCTAssertEqual(page.frame.width, whole, accuracy: 0.5)

        lock.tap()
        wait(for: lock, until: NSPredicate(format: "label == 'Lock Zoom'"))
        page.pinch(withScale: 3, velocity: 1.5)
        wait(for: zoom, until: NSPredicate(format: "value != '100%'"), "unlocked, a pinch zooms again")
    }

    func testThePercentageFollowsAPinch() throws {
        let app = XCUIApplication(), (page, zoom, _) = try openWithZoomInBar(app), whole = page.frame.width
        // From a small page, so that it is still all on screen to be measured.
        pick(25, from: zoom, in: app)
        page.waitUntilStill()
        page.pinch(withScale: 3, velocity: 1.5)
        page.waitUntilStill()
        let percent = try XCTUnwrap(Int((zoom.value as? String ?? "").dropLast()))
        XCTAssertGreaterThan(percent, 25)
        XCTAssertEqual(page.frame.width / whole, CGFloat(percent) / 100, accuracy: 0.01, "the page is as wide as the figure says")
    }

    /// In larger text the zoom comes into the bar only once the title has been measured, while the notebook is still opening.
    func testInLargerTextTheZoomStandsAfterTheTitleAndCanBePressed() throws {
        let app = XCUIApplication()
        _ = openNotebook(app, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXL"])
        let title = app.buttons["editor.title"], lock = app.buttons["editor.zoom.lock"]
        try XCTSkipUnless(lock.waitForExistence(timeout: 5), "the bar has no room here for both in larger text")
        attach(app, "zoom-larger-text")
        XCTAssertGreaterThanOrEqual(title.frame.minX, app.buttons["editor.back"].frame.maxX, "the title is clear of the back button")
        XCTAssertLessThan(title.frame.maxX, app.buttons["editor.zoom"].frame.minX)
        XCTAssertLessThan(lock.frame.maxX, app.buttons["editor.undo"].frame.minX)
        lock.tap()
        wait(for: lock, until: NSPredicate(format: "label == 'Unlock Zoom'"))
    }

    /// At these sizes the bar's text is as large as it gets. The title is long as the notebook opens, not only once it is renamed.
    func testInAnAccessibilityTextSizeALongTitleKeepsClearOfTheButtons() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .phone, "an iPhone has the zoom in More at this size")
        let app = XCUIApplication(), name = "Cell Biology 1 from a Long Field Season"
        _ = openNotebook(app, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        let title = app.buttons["editor.title"], back = app.buttons["editor.back"], lock = app.buttons["editor.zoom.lock"]
        title.tap()
        let rename = app.buttons["Rename…"].firstMatch, field = app.textFields.firstMatch
        XCTAssertTrue(rename.waitForExistence(timeout: 5))
        rename.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText(" from a Long Field Season\n")
        wait(for: title, until: NSPredicate(format: "label BEGINSWITH %@", name))
        back.tap()
        let notebook = app.buttons["notebook.\(name)"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 20))
        notebook.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 20))
        app.element("page.canvas.1").waitUntilStill()
        attach(app, "zoom-long-title-accessibility-text")
        XCTAssertGreaterThanOrEqual(title.frame.minX, back.frame.maxX, "the title is clear of the back button")
        XCTAssertLessThan(lock.exists ? lock.frame.maxX : title.frame.maxX, app.buttons["editor.undo"].frame.minX, "and the zoom, or the title alone, of Undo")
    }

    func testAnIPhoneHasTheZoomAndItsLockInMore() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "an iPad's bar has room for them")
        // In large text a closed iPhone Duo has no room for them after the title either.
        let app = XCUIApplication(), page = openNotebook(app, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        let whole = page.frame.width
        try XCTSkipIf(app.buttons["editor.zoom"].exists, "an open iPhone Duo has them after the title")
        let row = app.buttons["editor.more.zoom"], lock = app.buttons["editor.more.zoom.lock"]
        func openView() {
            app.buttons["More"].firstMatch.tap()
            let view = app.buttons["View"].firstMatch
            XCTAssertTrue(view.waitForExistence(timeout: 5), "More")
            view.tap()
            XCTAssertTrue(row.waitForExistence(timeout: 5), "the zoom in More's View card")
        }
        openView()
        XCTAssertEqual(row.value as? String, "100%")
        XCTAssertEqual(lock.label, "Lock Zoom")
        attach(app, "zoom-in-more")
        row.tap()
        XCTAssertTrue(app.buttons["editor.more.zoom.100"].waitForExistence(timeout: 5), "the values")
        XCTAssertTrue(app.buttons["editor.more.zoom.100"].isSelected)
        attach(app, "zoom-values-in-more")
        app.buttons["editor.more.zoom.50"].tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "More goes once a value is picked")
        page.waitUntilStill()
        XCTAssertEqual(page.frame.width, whole / 2, accuracy: 1, "at 50 per cent the page is half as wide")
        openView()
        XCTAssertEqual(row.value as? String, "50%")
        lock.tap()
        openView()
        XCTAssertEqual(lock.label, "Unlock Zoom")

        row.tap()
        XCTAssertTrue(app.buttons["editor.more.zoom.50"].waitForExistence(timeout: 5), "the values again")
        // Last, as its smallest text gives a closed iPhone Duo's bar room for the zoom, and then the values in More close.
        try audit(app, .dynamicType, screen: "zoom values in More", popover: true)
    }
}
