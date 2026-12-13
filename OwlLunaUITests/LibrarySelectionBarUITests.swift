import XCTest

/// While notebooks are selected, every action stays in reach in every language and at every text size, on a phone's narrow screen most of all.
@MainActor
final class LibrarySelectionBarUITests: XCTestCase {
    private let actions = ["favourite", "tags", "move", "lock", "export", "delete"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func launch(_ root: String, language: String = "en", textSize: String? = nil, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", root, "-resetStorage", "-seedLibrary", "3", "-AppleLanguages", "(\(language))"]
            + (textSize.map { ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\($0)"] } ?? []) + extra
        app.launch()
        return app
    }

    /// Starts selecting and ticks `title`, leaving the actions ready for it.
    private func tick(_ title: String, in app: XCUIApplication) -> XCUIElement {
        let notebook = app.buttons["notebook.\(title)"]
        let select = app.buttons["library.select"].firstMatch
        XCTAssertTrue(select.waitForExistence(timeout: 30), title)
        select.tap()
        XCTAssertTrue(app.buttons["library.done"].firstMatch.waitForExistence(timeout: 5), title)
        let favourite = app.buttons["library.selection.favourite"].firstMatch
        // A notebook part-way under the actions takes no tap on its middle, and which row it is in changes with the hour.
        var swipes = 0
        while notebook.frame.midY > favourite.frame.minY - 40, swipes < 5 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        notebook.tap()
        wait(for: [expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: favourite)], timeout: 5)
        return notebook
    }

    private func wait(for notebook: XCUIElement, _ format: String) {
        wait(for: [expectation(for: NSPredicate(format: format), evaluatedWith: notebook)], timeout: 10)
    }

    /// iOS moves bottom-bar actions that don't fit behind a button that lists only some of them, so a narrow screen has a strip of the app's own.
    func testEverySelectionActionIsInReachInLongWordsAndLargeText() {
        XCUIDevice.shared.orientation = .portrait
        let cases: [(language: String, textSize: String?)] = [("en", nil), ("en", "XL"), ("de", "XXXL"), ("fr", "XXXL"), ("es", "AccessibilityL"),
                                                                ("de", "AccessibilityXXXL")]
        for (language, textSize) in cases {
            let tag = "\(language)-\(textSize ?? "default")"
            let app = launch("selectionbar", language: language, textSize: textSize)
            let select = app.buttons["library.select"].firstMatch
            XCTAssertTrue(select.waitForExistence(timeout: 30), "\(tag): Select is in the bar")
            select.tap()
            let all = app.buttons["library.selectAll"].firstMatch
            XCTAssertTrue(all.waitForExistence(timeout: 5), "\(tag): Select starts a selection")
            all.tap()

            let window = app.windows.firstMatch.frame
            var taken: [CGRect] = []
            for action in actions {
                let button = app.buttons["library.selection.\(action)"].firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 5), "\(tag): \(action) is on the screen")
                XCTAssertTrue(button.isEnabled, "\(tag): \(action) is ready for the selection")
                XCTAssertTrue(button.isHittable, "\(tag): \(action) can be tapped")
                let frame = button.frame
                XCTAssertTrue(window.contains(frame), "\(tag): all of \(action) is on the screen")
                XCTAssertGreaterThanOrEqual(frame.width, 44, "\(tag): \(action) is wide enough for a finger")
                XCTAssertFalse(taken.contains { $0.intersects(frame.insetBy(dx: 1, dy: 1)) }, "\(tag): \(action) has a place of its own")
                taken.append(frame)
            }
            XCTAssertFalse(app.buttons["BottomOverflowBarButtonItem"].exists, "\(tag): no action is left behind the bar's own button")
            XCTAssertTrue(app.buttons["library.done"].firstMatch.isHittable, tag)
            // The strip's count and paper are nobody's to press: a tap there starts no action and ticks nothing lying underneath.
            let count = app.staticTexts["library.selection.count"].firstMatch
            if count.exists {
                let label = count.label, frame = count.frame, origin = app.coordinate(withNormalizedOffset: .zero)
                origin.withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
                XCTAssertFalse(select.waitForExistence(timeout: 1.5), "\(tag): a tap on the count presses no action")
                origin.withOffset(CGVector(dx: frame.midX, dy: frame.minY - 4)).tap()
                XCTAssertTrue(count.exists && count.label == label, "\(tag): a tap on the strip's paper leaves the selection as it was")
            }
            attach(app, "selection-\(tag)")
            app.terminate()
        }
    }

    /// A fresh library with `title` ticked, at a text size that used to leave a phone with none of the actions.
    private func selecting(_ title: String) -> (app: XCUIApplication, notebook: XCUIElement) {
        let app = launch("selectionwork", textSize: "XL", extra: ["-fakeUnlock", "-appearance", "light"])
        return (app, tick(title, in: app))
    }

    private func selectionEnds(in app: XCUIApplication) -> Bool {
        app.buttons["library.select"].firstMatch.waitForExistence(timeout: 10)
    }

    /// Each action does its work from where the screen's width has put it. Each starts from a fresh library, at its top.
    func testEachActionWorksOnTheSelection() {
        XCUIDevice.shared.orientation = .portrait

        var (app, notebook) = selecting("Studio Notes 2")
        attach(app, "selection-work")
        app.buttons["library.selection.favourite"].firstMatch.tap()
        XCTAssertTrue(selectionEnds(in: app), "Favourite ends the selection")
        wait(for: notebook, "label CONTAINS 'favourite'")

        (app, notebook) = selecting("Cell Biology 1")
        XCTAssertTrue(notebook.label.contains("in Biology"), notebook.label)
        app.buttons["library.selection.move"].firstMatch.tap()
        let nowhere = app.buttons["Not on a shelf"].firstMatch
        XCTAssertTrue(nowhere.waitForExistence(timeout: 5), "Move lists where the notebooks can go")
        attach(app, "selection-move")
        nowhere.tap()
        XCTAssertTrue(selectionEnds(in: app), "Move ends the selection")
        wait(for: notebook, "NOT (label CONTAINS 'in Biology')")

        (app, notebook) = selecting("Studio Notes 2")
        app.buttons["library.selection.tags"].firstMatch.tap()
        let field = app.textFields["tags.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Tags opens the tag sheet")
        field.tap()
        field.typeText("exam\n")
        XCTAssertTrue(app.buttons["tags.chip.exam"].waitForExistence(timeout: 5))
        app.buttons["tags.done"].tap()
        XCTAssertTrue(selectionEnds(in: app), "tagging ends the selection")
        wait(for: notebook, "label CONTAINS 'tagged exam'")

        (app, notebook) = selecting("Studio Notes 2")
        app.buttons["library.selection.export"].firstMatch.tap()
        let file = app.buttons["library.selection.export.notebooks"]
        XCTAssertTrue(file.waitForExistence(timeout: 5), "Export offers the notebook file")
        XCTAssertTrue(app.buttons["library.selection.export.pdfs"].exists, "and PDFs")
        file.tap()
        XCTAssertTrue(app.element("export.ready").waitForExistence(timeout: 30), "the file is made")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(selectionEnds(in: app), "exporting ends the selection")

        (app, notebook) = selecting("Studio Notes 2")
        app.buttons["library.selection.lock"].firstMatch.tap()
        XCTAssertTrue(selectionEnds(in: app), "locking ends the selection")
        wait(for: notebook, "label CONTAINS 'locked'")

        (app, notebook) = selecting("Physics II 3")
        app.buttons["library.selection.delete"].firstMatch.tap()
        XCTAssertTrue(notebook.waitForNonExistence(timeout: 10), "Delete takes the notebook off the shelf")
        XCTAssertTrue(selectionEnds(in: app), "and ends the selection")
    }
}
