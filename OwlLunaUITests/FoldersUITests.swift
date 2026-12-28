import XCTest

/// Folders inside folders, from the sidebar and from the shelf.
@MainActor
final class FoldersUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Biology, Studio, Physics and Journal, all at the top level.
    private func launch(_ root: String, _ extra: [String] = []) -> XCUIApplication {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", root, "-resetStorage", "-seedLibrary", "12"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["notebook.Physics II 3"].waitForExistence(timeout: 30))
        return app
    }

    /// The list of folders stands beside the shelf on an iPad and behind it on a phone.
    private func showFolders(_ app: XCUIApplication) {
        let physics = app.element("folder.Physics"), back = app.buttons["library.back"].firstMatch
        while back.exists, back.isHittable {
            back.tap()
            sleep(1)
        }
        if !physics.isHittable { app.buttons["ToggleSidebar"].firstMatch.tap() }
        XCTAssertTrue(physics.waitForExistence(timeout: 10))
    }

    /// Drops `element` on the middle of `target`, or as many points above it. It is held there until the app has said that it takes it, which on a slow runner can be a second later: let go before, it flies back.
    private func drag(_ element: XCUIElement, to target: XCUIElement, above: CGFloat = 0) {
        let middle = CGVector(dx: 0.4, dy: 0.5)
        element.coordinate(withNormalizedOffset: middle)
            .press(forDuration: 1, thenDragTo: target.coordinate(withNormalizedOffset: middle).withOffset(CGVector(dx: 0, dy: -above)), withVelocity: 220, thenHoldForDuration: 2)
    }

    private func wait(for element: XCUIElement, _ format: String, _ message: String) {
        wait(for: element, until: NSPredicate(format: format), message)
    }

    func testNewFolderAsksWhatItGoesInside() {
        let app = launch("foldersnew")
        showFolders(app)
        app.buttons["New Folder"].firstMatch.tap()
        let place = app.buttons["folder.inside"], name = app.textFields["Name"]
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        XCTAssertEqual(place.value as? String, "Top Level")
        place.tap()
        let physics = app.buttons["Physics"].firstMatch
        XCTAssertTrue(physics.waitForExistence(timeout: 5), "the card lists every folder")
        physics.tap()
        wait(for: place, "value == 'Physics'", "it says where the folder will go")
        attach(app, "folders-new")
        name.tap()
        // Return, since a tap on Create can bring back the keyboard that typing here hides, which moves the card from under it.
        name.typeText("Labs\n")
        let inside = app.buttons["library.inside"]
        XCTAssertTrue(inside.waitForExistence(timeout: 10), "the new folder opens")
        XCTAssertTrue(inside.label.hasPrefix("Inside Physics"), inside.label)
        showFolders(app)
        XCTAssertEqual(app.element("folder.Labs").value as? String, "Inside Physics")
    }

    func testAnOpenFolderShowsTheFoldersInItAsCases() {
        let app = launch("folderscases")
        showFolders(app)
        app.element("folder.Physics").tap()
        let notebook = app.buttons["notebook.Genetics 7"], new = app.buttons["New"].firstMatch
        XCTAssertTrue(notebook.waitForExistence(timeout: 10))
        new.press(forDuration: 1)
        let row = app.buttons["library.new.folderInside"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "New makes a folder in the one that is open")
        row.tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["folder.inside"].value as? String, "Physics")
        name.typeText("Labs\n")
        let labs = app.buttons["case.Labs"], inside = app.buttons["library.inside"]
        XCTAssertTrue(labs.waitForExistence(timeout: 10), "its case is on the shelf")
        XCTAssertFalse(inside.exists, "and Physics stays open")
        XCTAssertEqual(labs.label, "Labs, folder, 0 notebooks")
        notebook.waitUntilStill()
        XCTAssertLessThan(labs.frame.minY, notebook.frame.minY, "ahead of the notebooks")

        drag(notebook, to: labs)
        wait(for: labs, "label == 'Labs, folder, 1 notebook'", "a notebook dropped on a case goes into its folder")
        attach(app, "folders-case")
        labs.tap()
        XCTAssertTrue(inside.waitForExistence(timeout: 10), "a tap opens it")
        XCTAssertTrue(inside.label.hasPrefix("Inside Physics"), inside.label)
        XCTAssertTrue(notebook.exists)
        inside.tap()
        XCTAssertTrue(labs.waitForExistence(timeout: 10), "the line under its name leads back up")

        let back = app.buttons["library.back"].firstMatch
        guard back.exists else { return }
        labs.tap()
        wait(for: back, "label == 'Physics'", "a phone's Back goes the way it came")
        back.tap()
        XCTAssertTrue(labs.waitForExistence(timeout: 10))
        wait(for: back, "label == 'Shelves'", "then to the list")
        back.tap()
        XCTAssertTrue(app.element("folder.Labs").waitForExistence(timeout: 10))
    }

    func testAFolderDroppedOnAnotherGoesInsideIt() {
        let app = launch("foldersdrop", ["-keepUndoVisible"])
        showFolders(app)
        let physics = app.element("folder.Physics"), journal = app.element("folder.Journal"), biology = app.element("folder.Biology")
        drag(journal, to: physics)
        wait(for: journal, "value == 'Inside Physics'", "dropped on the middle of a row, it goes inside")
        attach(app, "folders-dropped")
        journal.waitUntilStill()
        drag(journal, to: biology, above: 20)
        wait(for: journal, "value == ''", "over the top edge of one at the top level, it comes out again")
        journal.waitUntilStill()
        XCTAssertLessThan(journal.frame.minY, biology.frame.minY, "in front of it")
        // A phone's slip with Undo is over the shelf, behind the list.
        if UIDevice.current.userInterfaceIdiom == .phone { return }
        app.buttons["Undo"].firstMatch.tap()
        wait(for: journal, "value == 'Inside Physics'", "Undo puts it back")
    }

    func testAFolderCanHoldFolders() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "folders", "-resetStorage", "-seedLibrary", "12"]
        app.launch()
        XCTAssertTrue(app.buttons["notebook.Physics II 3"].waitForExistence(timeout: 30))
        let physics = app.descendants(matching: .any)["folder.Physics"]
        func showSidebar() {
            guard !physics.isHittable else { return }
            app.buttons["ToggleSidebar"].firstMatch.tap()
            XCTAssertTrue(physics.waitForExistence(timeout: 10))
        }
        showSidebar()
        physics.press(forDuration: 1)
        let inside = app.buttons["New Folder Inside"]
        XCTAssertTrue(inside.waitForExistence(timeout: 5))
        inside.tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Labs")
        app.buttons["Create"].tapWhenStill()
        let labs = app.descendants(matching: .any)["folder.Labs"]
        XCTAssertTrue(labs.waitForExistence(timeout: 5), "the new folder is listed under its parent")
        XCTAssertGreaterThan(labs.frame.minY, physics.frame.minY)
        XCTAssertEqual(labs.value as? String, "Inside Physics")
        attach(app, "folders-nested")

        physics.tap()
        let notebook = app.buttons["notebook.Genetics 7"]
        if !notebook.isHittable { app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap() }
        XCTAssertTrue(notebook.waitForExistence(timeout: 10))
        notebook.press(forDuration: 1)
        app.buttons["Move to Shelf"].tap()
        let target = app.buttons["Physics › Labs"]
        XCTAssertTrue(target.waitForExistence(timeout: 5), "the move menu names folders by their path")
        target.tap()
        XCTAssertTrue(notebook.waitForExistence(timeout: 5), "a folder still shows what is in the folders inside it")
        showSidebar()
        XCTAssertTrue(physics.label.contains("1 notebook"), physics.label)
        labs.tap()
        XCTAssertTrue(notebook.waitForExistence(timeout: 5))
        attach(app, "folders-inside")

        showSidebar()
        labs.press(forDuration: 1)
        app.buttons["Delete Folder"].tap()
        XCTAssertTrue(labs.waitForNonExistence(timeout: 5))
        physics.tap()
        XCTAssertTrue(notebook.waitForExistence(timeout: 5), "deleting the folder moves its notebook up, not out")
    }
}
