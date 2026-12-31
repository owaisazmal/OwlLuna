import XCTest

/// ⌘F inside a notebook: handwriting and typed text are found and stepped through.
@MainActor
final class FindUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func ribbonPage(_ app: XCUIApplication) -> String? {
        let ribbon = app.buttons["editor.ribbon"]
        return ribbon.exists ? ribbon.label : nil
    }

    func testWordsAreFoundInHandwritingAndTypedText() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "find", "-resetStorage", "-seedLibrary", "2", "-seedHandwriting", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Study Notes"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))

        // A text box on the second page says the same word as the handwriting on the first.
        app.buttons["Add"].firstMatch.tap()
        app.buttons["Page at End"].firstMatch.tap()
        wait(for: ribbon, until: NSPredicate(format: "label == 'Page 3 of 3'"), timeout: 10)
        app.buttons["Add"].firstMatch.tap()
        app.buttons["Text Box"].firstMatch.tap()
        let editor = app.textViews["page.text.editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.typeText("hello again")
        app.buttons["editor.arrange.done"].tap()

        app.buttons["More"].firstMatch.tap()
        app.buttons["Find in Notebook…"].firstMatch.tap()
        let field = app.element("editor.find.field")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("hello")
        let status = app.staticTexts["editor.find.status"]
        wait(for: status, until: NSPredicate(format: "label == '2 of 2'"), timeout: 40)
        sleep(1)
        XCTAssertEqual(ribbonPage(app), nil, "the bar is put away while finding")
        attach(app, "find-typed")

        // The first match shown is the one on the page being read; the next comes round to the handwriting on page 1.
        app.buttons["editor.find.next"].tap()
        wait(for: status, until: NSPredicate(format: "label == '1 of 2'"), timeout: 5)
        sleep(2)
        XCTAssertTrue(app.descendants(matching: .any)["page.canvas.1"].isHittable, "the page with the match is brought into view")
        attach(app, "find-handwriting")
        app.buttons["editor.find.previous"].tap()
        wait(for: status, until: NSPredicate(format: "label == '2 of 2'"), timeout: 5)

        field.typeText("zzz")
        wait(for: status, until: NSPredicate(format: "label == 'No matches'"), timeout: 20)
        app.buttons["editor.find.done"].tap()
        XCTAssertTrue(ribbon.waitForExistence(timeout: 5), "back to writing")
        XCTAssertFalse(app.element("editor.find.field").exists)
    }

    /// The keyboard coming up over the editor at a large text size: its window was once laid out off the main thread, which ended the app.
    func testFindAndGoToPageOpenAtAnAccessibilityTextSize() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "find", "-resetStorage", "-seedLibrary", "2", "-seedHandwriting", "-drawingInput", "anyInput",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
        app.launch()
        let notebook = app.buttons["notebook.Study Notes"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))

        app.buttons["More"].firstMatch.tap()
        app.buttons["Find in Notebook…"].firstMatch.tap()
        let field = app.element("editor.find.field")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("hello")
        let status = app.staticTexts["editor.find.status"]
        wait(for: status, until: NSPredicate(format: "label == '1 of 1'"), timeout: 40)
        attach(app, "find-accessibility-size")
        app.buttons["editor.find.done"].tap()
        XCTAssertTrue(ribbon.waitForExistence(timeout: 5), "back to writing")

        ribbon.tap()
        let goTo = app.element("navigator.goto")
        XCTAssertTrue(goTo.waitForExistence(timeout: 10))
        goTo.tap()
        goTo.typeText("2")
        attach(app, "go-to-page-accessibility-size")
        app.buttons["navigator.go"].firstMatch.tapWhenStill()
        wait(for: ribbon, until: NSPredicate(format: "label == 'Page 2 of 2'"), timeout: 10)
    }

    /// Upright on an iPhone the bar was once wider than the screen as soon as it had an answer, and Done was cut off. There the arrows have a board of their own.
    func testFindFitsTheScreenWithItsArrowsInReach() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication(), arguments = ["-storageRoot", "find", "-drawingInput", "anyInput"]
        app.launchArguments = arguments + ["-resetStorage", "-seedLibrary", "2", "-seedHandwriting"]
        app.launch()
        let notebook = app.buttons["notebook.Study Notes"], ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        // An iPad and an unfolded iPhone Duo have room for them in the bar, and so has an iPhone on its side.
        let width = app.windows.firstMatch.frame.width
        checkFind(app, "en", inOneRow: width >= 500)
        guard width < 500 else { return }
        // XCTest can't turn a folded iPhone Duo, the widest of the narrow screens.
        if width < 450 {
            XCUIDevice.shared.orientation = .landscapeLeft
            addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
            checkFind(app, "en on its side", inOneRow: true)
            XCUIDevice.shared.orientation = .portrait
        }

        for (language, textSize, leftHanded) in [("es", "L", true), ("fr", "AccessibilityXXXL", false)] {
            XCUIDevice.shared.press(.home)
            app.terminate()
            app.launchArguments = arguments + ["-AppleLanguages", "(\(language))", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(textSize)",
                                               "-leftHanded", leftHanded ? "YES" : "NO"]
            app.launch()
            XCTAssertTrue(ribbon.waitForExistence(timeout: 30), "the notebook reopens")
            checkFind(app, "\(language) \(textSize)", inOneRow: false, leftHanded: leftHanded)
        }
    }

    /// Opens Find and looks for all of it with nothing asked, with something found and with nothing.
    private func checkFind(_ app: XCUIApplication, _ tag: String, inOneRow: Bool, leftHanded: Bool = false) {
        func part(_ name: String) -> XCUIElement { app.element("editor.find.\(name)") }
        let field = part("field"), status = app.staticTexts["editor.find.status"], steps = part("steps")
        // The shortcut is taken up a moment after the editor shows.
        for _ in 0..<5 where !field.exists {
            app.typeKey("f", modifierFlags: .command)
            _ = field.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(field.exists, tag)
        let screen = app.windows.firstMatch.frame, arrows = ["previous", "next"]
        func check(_ names: [String], _ moment: String) {
            attach(app, "find \(tag), \(moment)")
            for name in names {
                let element = part(name)
                XCTAssertTrue(element.exists && screen.contains(element.frame), "\(tag), \(moment): \(name) is on the screen")
                if name != "bar", name != "steps" { XCTAssertTrue(element.isHittable, "\(tag), \(moment): \(name) is in reach") }
            }
        }
        check(["bar", "field", "done"] + (inOneRow ? arrows : []), "nothing asked")
        if !inOneRow { XCTAssertFalse(steps.exists || arrows.contains { part($0).exists }, "\(tag): no arrows before anything is found") }

        field.typeText("hello")
        // The recogniser can take most of a minute on a cold simulator.
        XCTAssertTrue(status.waitForExistence(timeout: 90), tag)
        wait(for: status, until: NSPredicate(format: "label BEGINSWITH '1'"), timeout: 90, tag)
        part("next").waitUntilStill()
        check(["bar", "field", "done", "status"] + arrows, "found")
        XCTAssertEqual(steps.exists, !inOneRow, "\(tag): the arrows have a board only where the bar has no room for them")
        if !inOneRow {
            let board = steps.frame, bar = part("bar").frame, keyboard = app.keyboards.firstMatch
            XCTAssertTrue(screen.contains(board), tag)
            XCTAssertEqual(leftHanded ? board.minX : board.maxX, leftHanded ? bar.minX : bar.maxX, accuracy: 1, "\(tag): as far from the ribbons' edge as the bar")
            for name in arrows + ["status"] { XCTAssertTrue(board.contains(part(name).frame), "\(tag): \(name) is on the board") }
            if keyboard.exists { XCTAssertLessThanOrEqual(board.maxY, keyboard.frame.minY, "\(tag): over the keyboard") }
        }

        field.typeText("zzz")
        wait(for: status, until: NSPredicate(format: "NOT label BEGINSWITH '1'"), timeout: 20, tag)
        if !inOneRow { for name in arrows { XCTAssertTrue(part(name).waitForNonExistence(timeout: 5), "\(tag): nothing to step through") } }
        status.waitUntilStill()
        check(["bar", "field", "done", "status"] + (inOneRow ? arrows : []), "no matches")
        XCTAssertTrue(part("bar").frame.contains(status.frame) || steps.exists && steps.frame.contains(status.frame), "\(tag): the words are on one of the boards")
        part("done").tap()
        XCTAssertTrue(app.buttons["editor.ribbon"].waitForExistence(timeout: 5), "\(tag): back to writing")
        XCTAssertFalse(field.exists || steps.exists, tag)
    }
}
