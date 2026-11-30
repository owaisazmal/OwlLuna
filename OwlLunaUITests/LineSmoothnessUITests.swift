import XCTest

/// Line Smoothness on a real page: with a level chosen, strokes written one after another all land and Undo takes one a step.
@MainActor
final class LineSmoothnessUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func strokeCount(_ canvas: XCUIElement) -> Int {
        Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0
    }

    /// Writes five lines on the first page of a seeded notebook at `level`, then undoes them one by one.
    private func writeAndUndo(at level: String) {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "smoothness-page", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-freshToolPresets", "-appearance", "light",
                               "-lineSmoothness", level]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        let undo = app.buttons["editor.undo"], redo = app.buttons["editor.redo"]
        let start = strokeCount(canvas)

        for (index, row) in [0.3, 0.4, 0.5, 0.6, 0.7].enumerated() {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: row))
                .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: row)), withVelocity: 600, thenHoldForDuration: 0.05)
            XCTAssertEqual(strokeCount(canvas), start + index + 1, "\(level): stroke \(index + 1) lands")
        }
        // Long enough for the canvas to have been given whatever the page holds reshaped.
        sleep(1)
        XCTAssertEqual(strokeCount(canvas), start + 5, "\(level): and all five are still there once the canvas has rested")
        attach("\(level): five strokes written one after another")

        for left in (0..<5).reversed() {
            undo.tap()
            XCTAssertEqual(strokeCount(canvas), start + left, "\(level): one undo takes one whole stroke away")
        }
        redo.tap()
        XCTAssertEqual(strokeCount(canvas), start + 1, "\(level): redo brings one back")
        undo.tap()
        XCTAssertEqual(strokeCount(canvas), start)
    }

    func testRoundestStrokesAllLandAndUndoTakesOneAStep() throws {
        writeAndUndo(at: "roundest")
    }

    func testSharperStrokesAllLandAndUndoTakesOneAStep() throws {
        writeAndUndo(at: "sharper")
    }
}
