import XCTest

/// A highlight undone as soon as it lands goes from the screen, on an emptied page and on one that keeps others.
@MainActor
final class HighlightUndoUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// A point of the seeded textbook's Letter page: its body lines are 20 pt apart from 130 pt down.
    private func at(_ x: CGFloat, line: CGFloat) -> CGVector {
        CGVector(dx: x / 612, dy: (136.5 + (line - 1) * 20) / 792)
    }

    /// How many pixels of the highlighter's yellow the screen shows along a line of the page, between two points across.
    private func yellow(on canvas: XCUIElement, line: CGFloat, from left: CGFloat, to right: CGFloat, in app: XCUIApplication) throws -> Int {
        let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage), frame = canvas.frame
        let scale = CGFloat(image.width) / app.frame.width
        let start = at(left, line: line - 0.25), end = at(right, line: line + 0.25)
        let rect = CGRect(x: (frame.minX + start.dx * frame.width) * scale, y: (frame.minY + start.dy * frame.height) * scale,
                          width: (end.dx - start.dx) * frame.width * scale, height: (end.dy - start.dy) * frame.height * scale).integral
        let width = Int(rect.width), height = Int(rect.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(try XCTUnwrap(image.cropping(to: rect)), in: CGRect(x: 0, y: 0, width: width, height: height))
        return stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0] > 204 && pixels[$0 + 1] > 153 && pixels[$0 + 2] < 178 }.count
    }

    func testAHighlightUndoneAsSoonAsItLandsGoesFromTheScreen() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "highlightundo", "-resetStorage", "-seedLongPDF", "-drawingInput", "anyInput", "-freshToolPresets", "-appearance", "light"]
        app.launch()
        let notebook = app.buttons["notebook.Textbook"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 60))
        notebook.tap()
        let canvas = app.element("page.canvas.1")
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        let highlighter = app.buttons["editor.tools.4"], undo = app.buttons["editor.undo"]
        highlighter.tap()
        wait(for: highlighter, until: NSPredicate(format: "isSelected == true"), timeout: 5)
        func value(_ text: String) {
            wait(for: canvas, until: NSPredicate(format: "value == %@", text), timeout: 5)
        }
        // In the margin, clear of the print, so nothing snaps it to text.
        func highlight(line: CGFloat) {
            canvas.coordinate(withNormalizedOffset: at(380, line: line))
                .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: at(560, line: line)), withVelocity: 600, thenHoldForDuration: 0)
        }
        /// Undoes the stroke as soon as it is there: before it has landed, Undo would leave it, or take the one before.
        func undoAtOnce(at strokes: String) {
            let deadline = Date().addingTimeInterval(10)
            while canvas.value as? String != strokes, Date() < deadline {}
            undo.tap()
        }

        // Undo straight away: PencilKit still draws the stroke that landed live for a moment.
        highlight(line: 9)
        undoAtOnce(at: "1 stroke")
        value("Empty")
        sleep(2)
        attach(app, "undone-on-an-emptied-page")
        XCTAssertEqual(try yellow(on: canvas, line: 9, from: 400, to: 540, in: app), 0, "the undone highlight is gone from an emptied page")

        highlight(line: 14)
        value("1 stroke")
        sleep(3)
        highlight(line: 9)
        undoAtOnce(at: "2 strokes")
        value("1 stroke")
        sleep(2)
        attach(app, "undone-beside-another")
        XCTAssertEqual(try yellow(on: canvas, line: 9, from: 400, to: 540, in: app), 0, "the undone highlight is gone")
        XCTAssertGreaterThan(try yellow(on: canvas, line: 14, from: 400, to: 540, in: app), 1000, "and the one kept is there")
    }
}
