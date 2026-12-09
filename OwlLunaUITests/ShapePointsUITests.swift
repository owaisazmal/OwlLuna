import XCTest

/// Issue #70: a shape the lasso holds alone wears tabs on its own points, and dragging one reshapes it.
@MainActor
final class ShapePointsUITests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func strokeCount(_ canvas: XCUIElement) -> Int {
        Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0
    }

    private func drag(_ canvas: XCUIElement, _ from: CGVector, _ to: CGVector) {
        canvas.coordinate(withNormalizedOffset: from)
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: to), withVelocity: 600, thenHoldForDuration: 0.1)
    }

    private func drag(_ tab: XCUIElement, by offset: CGVector) {
        let from = tab.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(offset), withVelocity: 300, thenHoldForDuration: 0.2)
    }

    /// The numbers in what a tab says of its shape: a length and an angle, or a width and a height.
    private func numbers(_ tab: XCUIElement) -> [Double] {
        ((tab.value as? String) ?? "").components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted).compactMap { Double($0) }
    }

    private func pick(_ app: XCUIApplication, _ kind: String) {
        let button = app.buttons["editor.tools.shape.\(kind)"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
        wait(for: [expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: button)], timeout: 5)
    }

    func testAHeldLineAndRectangleAreReshapedByTheirPoints() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "shape-points", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-freshToolPresets"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.element("page.canvas.1")
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        app.buttons["editor.tools.customise"].tap()
        let shortcut = app.buttons["editor.tools.shortcut.shapes"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        shortcut.tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.1)).tap()
        XCTAssertTrue(shortcut.waitForNonExistence(timeout: 5))
        app.buttons["editor.tools.extra.shapes"].tap()

        let before = strokeCount(canvas)
        pick(app, "line")
        drag(canvas, CGVector(dx: 0.2, dy: 0.3), CGVector(dx: 0.5, dy: 0.3))
        pick(app, "rectangle")
        drag(canvas, CGVector(dx: 0.2, dy: 0.5), CGVector(dx: 0.5, dy: 0.62))
        XCTAssertEqual(strokeCount(canvas), before + 2)

        let status = app.staticTexts["editor.ink.status"], undo = app.buttons["editor.undo"]
        let start = app.otherElements["page.shape.end.0"], end = app.otherElements["page.shape.end.1"]
        app.buttons["editor.tools.lasso"].tap()
        drag(canvas, CGVector(dx: 0.15, dy: 0.26), CGVector(dx: 0.55, dy: 0.34))
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(end.waitForExistence(timeout: 5), "a line held alone wears a tab on each end")
        XCTAssertTrue(start.exists)
        XCTAssertFalse(app.otherElements["page.ink.bottomRight"].exists, "and not the box's handles")
        XCTAssertEqual(end.label, "End")
        let level = numbers(end)
        XCTAssertEqual(level.count, 2, "\(String(describing: end.value))")
        XCTAssertEqual(level[1], 0, "it lies level")
        attach(app, "line-held")
        try audit(app, [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription], screen: "shape tabs")

        let startFrame = start.frame
        drag(end, by: CGVector(dx: 80, dy: 50))
        let turned = numbers(end)
        XCTAssertGreaterThan(turned[0], level[0], "dragged out, the line grows longer")
        XCTAssertGreaterThan(turned[1], 300, "and turns down to the right: \(turned)")
        XCTAssertEqual(start.frame.midX, startFrame.midX, accuracy: 1, "its start stays put")
        XCTAssertEqual(start.frame.midY, startFrame.midY, accuracy: 1)
        XCTAssertEqual(status.label, "1 stroke. Drag to move, tap for more.", "the line stays caught")
        drag(end, by: CGVector(dx: 0, dy: -47))
        XCTAssertEqual(numbers(end)[1], 0, "a few degrees off level, it settles level")
        XCTAssertEqual(strokeCount(canvas), before + 2, "reshaping draws nothing new")

        undo.tap()
        XCTAssertTrue(status.waitForNonExistence(timeout: 5), "undoing lets the line go")
        undo.tap()
        XCTAssertEqual(strokeCount(canvas), before + 2, "each drag of a tab was one undo step")

        drag(canvas, CGVector(dx: 0.15, dy: 0.46), CGVector(dx: 0.55, dy: 0.66))
        let corners = (0..<4).map { app.otherElements["page.shape.corner.\($0)"] }
        XCTAssertTrue(corners[3].waitForExistence(timeout: 5), "a rectangle held alone wears a tab on each corner")
        XCTAssertFalse(end.exists)
        let far = try XCTUnwrap(corners.max { $0.frame.midX + $0.frame.midY < $1.frame.midX + $1.frame.midY })
        let near = try XCTUnwrap(corners.min { $0.frame.midX + $0.frame.midY < $1.frame.midX + $1.frame.midY })
        let size = numbers(far), nearFrame = near.frame
        XCTAssertEqual(size.count, 2, "\(String(describing: far.value))")
        drag(far, by: CGVector(dx: 60, dy: 40))
        let larger = numbers(far)
        XCTAssertGreaterThan(larger[0], size[0], "the corner dragged out makes it wider")
        XCTAssertGreaterThan(larger[1], size[1], "and taller")
        XCTAssertEqual((larger[0] - size[0]) / (larger[1] - size[1]), 1.5, accuracy: 0.3, "as far as the corner was dragged each way")
        XCTAssertEqual(near.frame.midX, nearFrame.midX, accuracy: 1, "the opposite corner stays put")
        XCTAssertEqual(near.frame.midY, nearFrame.midY, accuracy: 1)
        attach(app, "rectangle-reshaped")
        XCTAssertEqual(strokeCount(canvas), before + 2)

        let knob = app.otherElements["page.ink.knob"]
        XCTAssertTrue(knob.exists, "a held rectangle keeps the knob to be turned by")
        XCTAssertFalse(app.otherElements["page.ink.bottomRight"].exists, "but not the box's other handles")
        XCTAssertEqual(knob.value as? String, "Upright")
        attach(app, "rectangle-knob")
        drag(knob, by: CGVector(dx: 90, dy: 30))
        XCTAssertNotEqual(knob.value as? String, "Upright", "the knob turns it")
        XCTAssertTrue(corners[3].exists, "and it keeps its corner tabs")
        XCTAssertEqual(strokeCount(canvas), before + 2)
    }
}
