import XCTest

/// Two notebooks in one window.
@MainActor
final class SplitViewUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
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

    private func draw(on canvas: XCUIElement) {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.4)), withVelocity: 300, thenHoldForDuration: 0.1)
    }

    func testNarrowPanesKeepEveryControlWithinReach() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "split", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-splitSideBySide"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let titles = app.buttons.matching(identifier: "editor.title")
        XCTAssertTrue(titles.firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Recordings"].firstMatch.waitForExistence(timeout: 10), "with the window to itself the bar has everything")
        titles.firstMatch.tap()
        app.buttons["Open Another Notebook Beside…"].firstMatch.tap()
        let other = app.buttons["beside.notebook.Studio Notes 2"]
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        other.tap()
        XCTAssertTrue(app.buttons["editor.close.pane"].waitForExistence(timeout: 20))
        sleep(1)
        attach(app, "split-narrow")
        XCTAssertFalse(app.buttons["Recordings"].exists, "a narrow pane keeps its bar short")
        app.buttons.matching(identifier: "More").element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Recordings"].waitForExistence(timeout: 5), "and offers the rest from More")
        XCTAssertTrue(app.buttons["Record Audio"].exists)
        XCTAssertTrue(app.buttons["editor.export"].exists, "Export too, which has its own button in a wide bar")
        attach(app, "split-narrow-more")
        app.buttons["Recordings"].tap()
        XCTAssertTrue(app.navigationBars["Recordings"].waitForExistence(timeout: 5))
    }

    /// The buttons in the first notebook's bar, from its leading end.
    private func firstBar(_ app: XCUIApplication, above page: XCUIElement) throws -> [XCUIElementSnapshot] {
        let floor = page.frame.minY + 1, end = app.element("editor.split.divider").frame.midX
        func buttons(in element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
            element.children.flatMap { child in
                child.elementType == .button && child.frame.maxY <= floor && child.frame.maxX <= end ? [child] : buttons(in: child)
            }
        }
        return buttons(in: try app.snapshot()).sorted { $0.frame.minX < $1.frame.minX }
    }

    func testAWhiteboardInAPaneLeavesEveryButtonInReach() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        // With a camera the bar has every button a real iPad shows.
        app.launchArguments = ["-storageRoot", "split", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-fakeCamera"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(app.buttons["editor.title"].waitForExistence(timeout: 20))
        app.buttons["editor.title"].tap()
        app.buttons["Open Another Notebook Beside…"].firstMatch.tap()
        let other = app.buttons["beside.notebook.Studio Notes 2"]
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        other.tap()
        XCTAssertTrue(app.buttons["editor.close.pane"].waitForExistence(timeout: 20))
        let divider = app.element("editor.split.divider")
        /// Drags the divider until the first pane is about this wide.
        func widen(to width: CGFloat) {
            let corner = app.coordinate(withNormalizedOffset: .zero), middle = divider.frame.midY
            corner.withOffset(CGVector(dx: divider.frame.midX, dy: middle))
                .press(forDuration: 0.05, thenDragTo: corner.withOffset(CGVector(dx: width + divider.frame.width / 2, dy: middle)), withVelocity: 600, thenHoldForDuration: 0.1)
            divider.waitUntilStill()
            XCTAssertEqual(divider.frame.minX, width, accuracy: 20)
        }
        widen(to: 660)
        app.buttons.matching(identifier: "Add").element(boundBy: 0).tap()
        app.buttons["editor.add.board"].tap()
        let board = app.element("page.canvas.2")
        XCTAssertTrue(board.waitForExistence(timeout: 10))
        XCTAssertTrue(board.label.hasPrefix("Whiteboard"), board.label)

        /// What the bar holds, with none of it given up to the system's own button or lying over the next.
        func check(_ width: CGFloat) throws -> [String] {
            attach(app, "split-board-\(Int(width))")
            let bar = try firstBar(app, above: board), names = bar.flatMap { [$0.identifier, $0.label] }
            XCTAssertFalse(names.contains("TopOverflowBarButtonItem"), "\(width): \(names)")
            for name in ["editor.back", "editor.title", "editor.undo", "editor.redo", "Add", "More"] { XCTAssertTrue(names.contains(name), "\(width): \(name) in \(names)") }
            for (item, next) in zip(bar, bar.dropFirst()) { XCTAssertLessThanOrEqual(item.frame.maxX, next.frame.minX + 1, "\(width): \(item.label) and \(next.label)") }
            let title = try XCTUnwrap(bar.first { $0.identifier == "editor.title" })
            XCTAssertGreaterThanOrEqual(title.frame.width.rounded(), 44, "\(width)")
            return names
        }
        XCTAssertFalse(try check(660).contains("editor.board.menu"), "the pane is too narrow for the whiteboard's own buttons")
        widen(to: 757)
        let wide = try check(757)
        for name in ["editor.board.leave", "editor.board.menu", "Recordings", "editor.export"] { XCTAssertTrue(wide.contains(name), "\(name) in \(wide)") }
        XCTAssertEqual(app.buttons["editor.board.leave"].label, "Back to Pages")
        XCTAssertFalse(wide.contains("editor.zoom"), "the title needs the room")
        let more = app.buttons.matching(identifier: "More").element(boundBy: 0)
        more.tap()
        app.buttons["View"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editor.more.zoom"].waitForExistence(timeout: 5), "so the zoom is in More")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.9)).tap()
        XCTAssertTrue(app.buttons["editor.more.zoom"].waitForNonExistence(timeout: 5))
        widen(to: 660)
        XCTAssertFalse(try check(660).contains("editor.board.menu"))

        more.tap()
        XCTAssertTrue(app.buttons["editor.export"].waitForExistence(timeout: 5), "what left the bar is in More")
        XCTAssertTrue(app.buttons["Record Audio"].exists)
        attach(app, "split-board-more")
        app.buttons["Whiteboard"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editor.board.leave"].waitForExistence(timeout: 5), "and the whiteboard's buttons with it")
        app.buttons["editor.board.leave"].tap()
        XCTAssertTrue(app.element("page.canvas.1").waitForExistence(timeout: 10))
        // Among the pages the bar has room for them all again.
        let recordings = app.buttons.matching(identifier: "Recordings").element(boundBy: 0)
        XCTAssertTrue(recordings.waitForExistence(timeout: 5))
        XCTAssertLessThan(recordings.frame.maxX, divider.frame.minX)
        recordings.tap()
        XCTAssertTrue(app.buttons["panel.done"].waitForExistence(timeout: 5))
    }

    func testTwoNotebooksAreWrittenInSideBySide() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "split", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let titles = app.buttons.matching(identifier: "editor.title")
        XCTAssertTrue(titles.firstMatch.waitForExistence(timeout: 20))
        let canvases = app.descendants(matching: .any).matching(identifier: "page.canvas.1")
        XCTAssertTrue(canvases.firstMatch.waitForExistence(timeout: 20))

        titles.firstMatch.tap()
        app.buttons["Open Another Notebook Beside…"].firstMatch.tap()
        let other = app.buttons["beside.notebook.Studio Notes 2"]
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["beside.notebook.Physics II 3"].exists, "a notebook isn't opened beside itself")
        attach(app, "split-picker")
        other.tap()
        let closePane = app.buttons["editor.close.pane"]
        XCTAssertTrue(closePane.waitForExistence(timeout: 20), "the second notebook has its own Close")
        XCTAssertEqual(titles.count, 2)
        let grown = NSPredicate(format: "count == 2")
        wait(for: [expectation(for: grown, evaluatedWith: canvases)], timeout: 20)
        sleep(1)
        attach(app, "split-open")

        let first = canvases.element(boundBy: 0), second = canvases.element(boundBy: 1)
        draw(on: second)
        XCTAssertEqual(strokeCount(second), 1)
        XCTAssertEqual(strokeCount(first), 0, "writing in one notebook leaves the other alone")
        draw(on: first)
        draw(on: first)
        XCTAssertEqual(strokeCount(first), 2)
        sleep(1)
        attach(app, "split-written")

        let undo = app.buttons.matching(identifier: "editor.undo")
        undo.element(boundBy: 0).tap()
        XCTAssertEqual(strokeCount(first), 1, "each notebook has its own undo")
        XCTAssertEqual(strokeCount(second), 1)

        closePane.tap()
        XCTAssertTrue(closePane.waitForNonExistence(timeout: 20))
        XCTAssertEqual(titles.count, 1, "closing the second notebook gives the first the window back")
        XCTAssertEqual(strokeCount(canvases.firstMatch), 1)

        titles.firstMatch.tap()
        app.buttons["Open Another Notebook Beside…"].firstMatch.tap()
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        other.tap()
        XCTAssertTrue(closePane.waitForExistence(timeout: 20))
        wait(for: [expectation(for: grown, evaluatedWith: canvases)], timeout: 20)
        XCTAssertEqual(strokeCount(canvases.element(boundBy: 1)), 1, "what was written beside was saved when its pane closed")
        app.buttons["editor.back"].tap()
        XCTAssertTrue(notebook.waitForExistence(timeout: 30), "going back to the library closes both")
        XCTAssertFalse(closePane.exists)
    }

    func testTheKeyboardGoesToThePaneLastTouched() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "split", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let titles = app.buttons.matching(identifier: "editor.title")
        XCTAssertTrue(titles.firstMatch.waitForExistence(timeout: 20))
        let canvases = app.descendants(matching: .any).matching(identifier: "page.canvas.1")
        XCTAssertTrue(canvases.firstMatch.waitForExistence(timeout: 20))
        // The simulator drops the first key after launch; nothing is written yet for it to undo.
        app.typeKey("z", modifierFlags: .command)
        titles.firstMatch.tap()
        app.buttons["Open Another Notebook Beside…"].firstMatch.tap()
        let other = app.buttons["beside.notebook.Studio Notes 2"]
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        other.tap()
        wait(for: [expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: canvases)], timeout: 20)
        sleep(1)

        let first = canvases.element(boundBy: 0), second = canvases.element(boundBy: 1)
        draw(on: second)
        draw(on: first)
        XCTAssertEqual(strokeCount(first), 1)
        XCTAssertEqual(strokeCount(second), 1)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(strokeCount(first), 0, "the notebook the window had first is worked in again once it is touched")
        XCTAssertEqual(strokeCount(second), 1)
        draw(on: second)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(strokeCount(second), 1, "and the one beside it once that is touched")
        XCTAssertEqual(strokeCount(first), 0)
    }
}
