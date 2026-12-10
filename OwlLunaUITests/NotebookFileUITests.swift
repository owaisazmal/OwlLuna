import XCTest

/// Notebooks leave the shelf whole in one file, and a file the app is opened with (`-shareNotebook`, as Files leaves one) comes in.
@MainActor
final class NotebookFileUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(_ root: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", root, "-resetStorage", "-seedLibrary", "3", "-keepUndoVisible", "-appearance", "light"] + extra
        app.launch()
        return app
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func labelled(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    func testAFileOpenedWithTheAppComesInAndOpens() {
        let app = launch("notebookfilein", extra: ["-shareNotebook", "Field Notes"])
        XCTAssertTrue(app.element("incomingPDF.slip").waitForExistence(timeout: 40), "the slip says what came in")
        XCTAssertTrue(labelled(app, "Added “Field Notes”").exists)
        XCTAssertTrue(app.buttons["notebook.Field Notes"].waitForExistence(timeout: 10), "the notebook stands on the shelf")
        attach("notebook-file-added")
        app.buttons["incomingPDF.slip.open"].tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        XCTAssertEqual(ribbon.label, "Page 1 of 2")
    }

    func testAFileArrivingOverAnOpenNotebookLeavesItOpen() {
        let app = launch("notebookfileeditor", extra: ["-shareNotebook", "Field Notes", "-sharePDFAfter", "12"])
        let notebook = app.buttons["notebook.Cell Biology 1"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        let open = app.buttons["incomingPDF.slip.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 40), "the slip shows over the editor")
        attach("notebook-file-over-editor")
        XCTAssertTrue(ribbon.exists, "the notebook on show stays open")
        XCTAssertEqual(ribbon.label, "Page 1 of 1")
        open.tap()
        wait(for: [expectation(for: NSPredicate(format: "label == 'Page 1 of 2'"), evaluatedWith: app.buttons["editor.ribbon"])], timeout: 30)
    }

    func testANotebookAndASelectionLeaveAsOneFile() {
        let app = launch("notebookfileout")
        let notebook = app.buttons["notebook.Cell Biology 1"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.press(forDuration: 1.2)
        let row = app.buttons["notebook.menu.exportNotebook"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the notebook's menu offers the file after the other exports")
        attach("notebook-file-menu")
        row.tap()
        XCTAssertTrue(app.element("export.ready").waitForExistence(timeout: 30))
        XCTAssertTrue(labelled(app, "Your notebook file is ready.").exists)
        XCTAssertTrue(app.element("export.notebook.note").exists, "and says what the file holds")
        XCTAssertTrue(app.buttons["export.share"].isEnabled)
        attach("notebook-file-ready")
        app.buttons["Done"].firstMatch.tap()

        let select = app.buttons["Select"].firstMatch
        XCTAssertTrue(select.waitForExistence(timeout: 10))
        select.tap()
        app.buttons["library.selectAll"].tap()
        app.buttons["library.selection.export"].tap()
        let several = app.buttons["library.selection.export.notebooks"]
        XCTAssertTrue(several.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["library.selection.export.pdfs"].exists, "PDFs are still offered")
        attach("notebook-file-selection-menu")
        several.tap()
        XCTAssertTrue(labelled(app, "Your file of 3 notebooks is ready.").waitForExistence(timeout: 30))
        attach("notebook-file-several-ready")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(select.waitForExistence(timeout: 10), "exporting ends the selection")
    }

    func testNewOffersToImportNotebooks() {
        let app = launch("notebookfilenew")
        XCTAssertTrue(app.buttons["notebook.Cell Biology 1"].waitForExistence(timeout: 30))
        app.buttons["New"].firstMatch.press(forDuration: 1)
        let row = app.buttons["library.new.importNotebooks"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "Import Notebooks…")
        attach("notebook-file-new-menu")
    }
}
