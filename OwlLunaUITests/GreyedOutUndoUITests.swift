import XCTest

/// Undo and Redo stand side by side, and a tap on the one that is greyed out must not press the other.
@MainActor
final class GreyedOutUndoUITests: XCTestCase {
    private var app: XCUIApplication!
    private var canvas: XCUIElement { app.element("page.canvas.1") }
    private var strokes: Int { Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0 }

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func openAndWriteThreeLines(_ arguments: String...) {
        app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "greyed", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-freshToolPresets"] + arguments
        app.launch()
        let notebook = app.buttons["notebook.Studio Notes 2"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        for y in [0.3, 0.4, 0.5] {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: y))
                .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)), withVelocity: 600, thenHoldForDuration: 0.05)
        }
        // On a slow runner the last line lands a while after the lift.
        for _ in 0..<40 where strokes < 3 { usleep(250_000) }
        XCTAssertEqual(strokes, 3)
    }

    /// Taps the middle and near each edge. Had the other button been pressed, this one could step again.
    private func tapAcross(_ button: XCUIElement) {
        XCTAssertFalse(button.isEnabled, "\(button.label) has no step left")
        for spot in [CGVector(dx: 0.5, dy: 0.5), CGVector(dx: 0.1, dy: 0.5), CGVector(dx: 0.9, dy: 0.5), CGVector(dx: 0.5, dy: 0.1), CGVector(dx: 0.5, dy: 0.9)] {
            button.coordinate(withNormalizedOffset: spot).tap()
            XCTAssertFalse(button.isEnabled, "a tap at \(spot.dx), \(spot.dy) of a greyed-out \(button.label) pressed the button beside it")
        }
    }

    func testAFourthTapOnUndoOrRedoDoesNothing() {
        openAndWriteThreeLines()
        let undo = app.buttons["editor.undo"], redo = app.buttons["editor.redo"]
        for left in [2, 1, 0, 0] {
            undo.tap()
            XCTAssertEqual(strokes, left)
        }
        tapAcross(undo)
        for back in [1, 2, 3, 3] {
            redo.tap()
            XCTAssertEqual(strokes, back)
        }
        tapAcross(redo)

        redo.press(forDuration: 0.8)
        XCTAssertTrue(app.element("editor.undo.wheel").waitForExistence(timeout: 5), "held, it still brings out the wheel")
        XCTAssertEqual(strokes, 3)
    }

    func testTheSameInTheToolPalette() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .phone, "an iPhone's simulator doesn't hear the stand-in for a squeeze")
        openAndWriteThreeLines("-fakePencilSqueeze")
        canvas.twoFingerTap()
        let palette = app.element("editor.dish"), undo = app.buttons["editor.dish.undo"], redo = app.buttons["editor.dish.redo"]
        XCTAssertTrue(palette.waitForExistence(timeout: 5))
        for _ in 0..<3 { undo.tap() }
        tapAcross(undo)
        for _ in 0..<3 { redo.tap() }
        tapAcross(redo)
        XCTAssertTrue(palette.exists, "and the palette stays out")
        undo.tap()
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.9)).tap()
        XCTAssertTrue(palette.waitForNonExistence(timeout: 5))
        XCTAssertEqual(strokes, 2)
    }
}
