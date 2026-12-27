import XCTest

/// Undo and Redo, held, bring out a wheel that the same touch turns: left goes back through the steps, right forward.
@MainActor
final class UndoWheelUITests: XCTestCase {
    private var app: XCUIApplication!
    private var wheel: XCUIElement { app.element("editor.undo.wheel") }
    private var canvas: XCUIElement { app.element("page.canvas.1") }

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func open(_ arguments: String..., input: String = "anyInput") {
        app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "wheel", "-resetStorage", "-seedLibrary", "3", "-drawingInput", input, "-freshToolPresets"] + arguments
        app.launch()
        let notebook = app.buttons["notebook.Studio Notes 2"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private var strokes: Int { Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0 }

    private func draw(_ from: CGVector, _ to: CGVector, hold: TimeInterval = 0.05) {
        canvas.coordinate(withNormalizedOffset: from)
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: to), withVelocity: 600, thenHoldForDuration: hold)
    }

    private func write(_ lines: Int) {
        for line in 0..<lines {
            let y = 0.25 + 0.06 * Double(line)
            draw(CGVector(dx: 0.2, dy: y), CGVector(dx: 0.5, dy: y))
        }
        XCTAssertEqual(strokes, lines)
    }

    /// Holds `element` and then, without lifting, goes `steps` along: 12 points for each.
    private func turn(_ element: XCUIElement, by steps: Int, held: TimeInterval = 0.8, down: Double = 0.5) {
        let from = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: down))
        from.press(forDuration: held, thenDragTo: from.withOffset(CGVector(dx: 12 * steps, dy: 0)), withVelocity: 150, thenHoldForDuration: 0.4)
    }

    private func waitForValue(_ value: String, _ message: String = "") {
        XCTAssertTrue(wheel.waitForExistence(timeout: 5), message)
        wait(for: [expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: wheel)], timeout: 5)
    }

    private func putAway() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.75)).tap()
        XCTAssertTrue(wheel.waitForNonExistence(timeout: 5), "a tap on the page puts the wheel away")
    }

    func testOneTouchGoesBackThroughManyStepsAndTheWheelGoesForward() {
        open()
        write(8)
        let undo = app.buttons["editor.undo"], redo = app.buttons["editor.redo"]
        turn(undo, by: -5)
        waitForValue("5 steps back")
        attach("back")
        turn(wheel, by: 2, held: 0.05)
        waitForValue("3 steps back", "it stays out to be turned again")
        turn(wheel, by: 9, held: 0.05)
        waitForValue("Where you began", "and stops at the last step")
        turn(wheel, by: -1, held: 0.05)
        waitForValue("1 step back")
        undo.tap()
        waitForValue("2 steps back", "a tap on Undo takes one step, and the wheel goes with it")
        putAway()
        XCTAssertEqual(strokes, 6, "the page stays as it was left, with no dot from the tap")
        XCTAssertTrue(redo.isEnabled, "and what was undone can still be redone")

        turn(redo, by: 2)
        waitForValue("2 steps forward")
        putAway()
        XCTAssertEqual(strokes, 8)
        undo.tap()
        XCTAssertFalse(wheel.waitForExistence(timeout: 1), "a tap is one step and brings no wheel")
        XCTAssertEqual(strokes, 7)
    }

    /// Undoing Circle and Hold to Select changes the bar the held Undo stood in for another, and the drag goes on.
    func testADragOutlivesTheButtonItBeganOn() {
        open("-fakePencilGestures")
        write(3)
        draw(CGVector(dx: 0.12, dy: 0.24), CGVector(dx: 0.7, dy: 0.32), hold: 1.2)
        XCTAssertTrue(app.buttons["editor.ink.undo"].waitForExistence(timeout: 5))
        // Select Ink's bar reaches into the strip at the top where an iPad with windows takes a drag to move this one.
        turn(app.buttons["editor.ink.undo"], by: -4, down: 0.9)
        waitForValue("4 steps back")
        attach("select-ink")
        XCTAssertFalse(app.buttons["editor.ink.undo"].exists)
        putAway()
        XCTAssertEqual(strokes, 1, "the selection, the loop and two lines")
    }

    func testTheDishAndTheShapesBringItOutToo() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .phone, "an iPhone's tray has no room for Shapes")
        open("-fakePencilSqueeze")
        write(6)
        canvas.twoFingerTap()
        let dish = app.element("editor.dish")
        XCTAssertTrue(dish.waitForExistence(timeout: 5))
        sleep(1)
        let rim = dish.frame
        turn(app.buttons["editor.dish.undo"], by: -3)
        waitForValue("3 steps back")
        attach("dish")
        XCTAssertFalse(wheel.frame.intersects(rim), "the wheel stands clear of the dish")
        putAway()
        XCTAssertFalse(dish.exists, "the tap puts the dish away with it")
        XCTAssertEqual(strokes, 3)

        app.buttons["editor.tools.customise"].tap()
        let tag = app.buttons["editor.tools.shortcut.shapes"]
        XCTAssertTrue(tag.waitForExistence(timeout: 5))
        tag.tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.1)).tap()
        XCTAssertTrue(tag.waitForNonExistence(timeout: 5))
        app.buttons["editor.tools.extra.shapes"].tap()
        let undo = app.buttons["editor.tools.shapes.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        let strip = app.element("editor.tools.shapes").frame
        turn(undo, by: -2)
        waitForValue("2 steps back")
        attach("shapes")
        XCTAssertLessThanOrEqual(wheel.frame.maxY, strip.minY, "the wheel stands over the strip")
        putAway()
        XCTAssertEqual(strokes, 1)
    }

    /// Where only the Pencil draws, a finger can still scroll the pages under the wheel.
    func testAFingerScrollsUnderTheWheelWhereOnlyThePencilDraws() {
        open(input: "pencilOnly")
        for _ in 0..<3 {
            app.buttons["Add"].firstMatch.tap()
            let page = app.buttons["Page Before Current"].firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 5))
            page.tap()
            XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        }
        let ribbon = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Page '")).firstMatch
        XCTAssertTrue(ribbon.label.hasSuffix("of 5"), ribbon.label)
        turn(app.buttons["editor.undo"], by: -2)
        waitForValue("2 steps back")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), withVelocity: 600, thenHoldForDuration: 0.2)
        XCTAssertTrue(wheel.exists, "scrolling leaves it out")
        attach("pages")
        putAway()
        XCTAssertTrue(ribbon.label.hasSuffix("of 3"), ribbon.label)
    }
}
