import XCTest

/// On a folded iPhone Duo the rail's Tools plate opens a card of every shortcut: Ruler turns the plate mustard, and
/// Shapes stands its strip as a column beside the rail.
@MainActor
final class ToolsCardUITests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func waitUntilSelected(_ element: XCUIElement, _ selected: Bool = true, _ message: String) {
        let done = expectation(for: NSPredicate(format: "isSelected == %@", NSNumber(value: selected)), evaluatedWith: element)
        XCTAssertEqual(XCTWaiter().wait(for: [done], timeout: 5), .completed, message)
    }

    private func strokeCount(_ canvas: XCUIElement) -> Int {
        Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0
    }

    /// Opens a row of the Tools card, checking the card shows what is on.
    private func choose(_ extra: String, in app: XCUIApplication, checked: Bool) {
        app.buttons["editor.tools.card"].tap()
        let row = app.buttons["editor.tools.card.\(extra)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), extra)
        XCTAssertEqual(row.isSelected, checked, "\(extra) is checked while it is on")
        row.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "a row closes the card")
    }

    func testTheRailsToolsCardTurnsHelpersOnAndStandsTheShapesBesideIt() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "an iPad keeps the tray")
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "toolscard", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-freshToolPresets",
                               "-appearance", "light"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.element("page.canvas.1")
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        let plate = app.buttons["editor.tools.card"]
        try XCTSkipUnless(plate.waitForExistence(timeout: 5), "only an editor with a rail or a band has the Tools card")
        XCTAssertFalse(app.buttons["editor.tools.customise"].exists, "the card holds every shortcut, so there is nothing to customise")
        XCTAssertTrue(plate.isHittable)
        XCTAssertFalse(plate.isSelected)
        let rail = app.element("editor.tools.tray").frame
        XCTAssertEqual(plate.frame.midX, rail.midX, accuracy: 2, "in the rail")
        XCTAssertGreaterThan(plate.frame.minY, app.buttons["editor.tools.lasso"].frame.minY, "after the lasso")

        plate.tap()
        let rows = ["ruler", "shapes", "typing", "zoomWindow", "picture", "text", "sticker", "link", "tape"].map { app.buttons["editor.tools.card.\($0)"] }
        XCTAssertTrue(rows[0].waitForExistence(timeout: 5))
        let tops = rows.map(\.frame.minY)
        XCTAssertEqual(tops, tops.sorted(), "helpers first, then what is added")
        XCTAssertLessThan(rows[0].frame.maxX, plate.frame.minX, "the card opens beside the rail")
        attach("card")
        rows[0].tap()
        XCTAssertTrue(rows[0].waitForNonExistence(timeout: 5))
        waitUntilSelected(plate, true, "the plate is mustard while the ruler is on")
        XCTAssertEqual(plate.value as? String, "Ruler")
        attach("ruler")

        let before = strokeCount(canvas)
        choose("shapes", in: app, checked: false)
        let strip = app.element("editor.tools.shapes")
        XCTAssertTrue(strip.waitForExistence(timeout: 5), "the strip comes out")
        XCTAssertEqual(plate.value as? String, "Shapes", "the shapes put the ruler away")
        waitUntilSelected(plate, true, "and keep the plate mustard")
        XCTAssertGreaterThan(strip.frame.height, strip.frame.width * 4, "a column")
        XCTAssertLessThanOrEqual(strip.frame.maxX, app.element("editor.tools.tray").frame.minX, "beside the rail, on the page")
        XCTAssertGreaterThan(strip.frame.maxX, rail.minX - 40, "close to it")
        XCTAssertTrue(strip.frame.minY <= plate.frame.midY && plate.frame.midY <= strip.frame.maxY, "level with the plate")
        let rectangle = app.buttons["editor.tools.shape.rectangle"]
        XCTAssertTrue(rectangle.isHittable)
        rectangle.tap()
        waitUntilSelected(rectangle, true, "a shape is picked from the column")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.25))
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)), withVelocity: 600, thenHoldForDuration: 0.1)
        XCTAssertEqual(strokeCount(canvas), before + 1, "a drag draws it")
        sleep(1)
        attach("shapes")
        app.buttons["editor.tools.shapes.undo"].tap()
        XCTAssertEqual(strokeCount(canvas), before, "the column's Undo takes it away")

        choose("shapes", in: app, checked: true)
        XCTAssertTrue(strip.waitForNonExistence(timeout: 5), "Shapes again puts the column away")
        waitUntilSelected(plate, false, "and the plate is plain again")

        choose("typing", in: app, checked: false)
        waitUntilSelected(plate, true, "Handwriting to Text turns it mustard too")
        choose("typing", in: app, checked: true)
        waitUntilSelected(plate, false, "until it is off")

        choose("zoomWindow", in: app, checked: false)
        XCTAssertFalse(plate.isSelected, "the zoom window leaves the pen as it is")
        choose("zoomWindow", in: app, checked: true)
    }

    func testEveryPlateOnTheRailIsReachableAtTheLargestTextSize() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "an iPad keeps the tray")
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "toolscard", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-freshToolPresets",
                               "-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        // At this size few covers fit and the rest aren't made yet, so the shelf is looked through for the notebook.
        let notebook = app.buttons["notebook.Physics II 3"]
        let library = app.scrollViews["library.scroll"]
        XCTAssertTrue(library.waitForExistence(timeout: 30))
        for _ in 0..<15 {
            if notebook.exists, notebook.isHittable { break }
            if notebook.exists, notebook.frame.minY < library.frame.minY { library.swipeDown() } else { library.swipeUp() }
        }
        notebook.tap()
        XCTAssertTrue(app.element("page.canvas.1").waitForExistence(timeout: 20))
        let plate = app.buttons["editor.tools.card"]
        try XCTSkipUnless(plate.waitForExistence(timeout: 5), "only an editor with a rail or a band has the Tools card")
        let window = app.windows.firstMatch.frame
        let plates = ["editor.back", "editor.undo", "editor.redo", "editor.tools.1", "editor.tools.eraser", "editor.tools.lasso", "editor.tools.card"]
            .map { app.buttons[$0] } + [app.buttons["Add"].firstMatch, app.buttons["More"].firstMatch]
        for button in plates {
            XCTAssertTrue(button.exists, button.identifier)
            XCTAssertTrue(button.isHittable, "\(button.identifier) \(button.label) can be reached")
            XCTAssertTrue(window.contains(button.frame), "\(button.identifier) \(button.label) is on the screen")
        }
        attach("largest-text")

        plate.tap()
        let tape = app.buttons["editor.tools.card.tape"]
        XCTAssertTrue(tape.waitForExistence(timeout: 5))
        attach("largest-text-card")
        tape.tap()
        XCTAssertTrue(tape.waitForNonExistence(timeout: 5), "the card's last row is reached")
    }
}
