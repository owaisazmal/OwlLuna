import XCTest

/// Focus mode and presenting: what each hides, and that the laser leaves no ink.
@MainActor
final class EditorModesUITests: XCTestCase {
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

    // A page just opened can be on screen a moment before its ink is.
    private func strokeCount(_ canvas: XCUIElement, reaching count: Int) -> Int {
        let ink = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "\(count) "), object: canvas)
        _ = XCTWaiter.wait(for: [ink], timeout: 10)
        return strokeCount(canvas)
    }

    private func drag(on canvas: XCUIElement, y: Double) {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: y))
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: y + 0.05)), withVelocity: 300, thenHoldForDuration: 0.2)
    }

    func testFocusModeAndPresenting() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let before = strokeCount(canvas)

        app.chooseFromMore("Focus Mode", in: "View")
        let exitFocus = app.buttons["editor.focus.exit"]
        XCTAssertTrue(exitFocus.waitForExistence(timeout: 5))
        XCTAssertTrue(ribbon.waitForNonExistence(timeout: 5), "the ribbon and the bar are put away")
        XCTAssertFalse(app.buttons["editor.back"].exists)
        drag(on: canvas, y: 0.3)
        XCTAssertEqual(strokeCount(canvas), before + 1, "writing carries on in focus mode")
        attach(app, "focus-mode")
        exitFocus.tap()
        XCTAssertTrue(ribbon.waitForExistence(timeout: 5))

        app.chooseFromMore("Start Presenting", in: "Present")
        let done = app.buttons["editor.present.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Page 1 of 3"].waitForExistence(timeout: 5))
        drag(on: canvas, y: 0.5)
        XCTAssertEqual(strokeCount(canvas), before + 1, "the laser leaves no ink")
        attach(app, "presenting")
        app.buttons["editor.present.next"].tap()
        XCTAssertTrue(app.staticTexts["Page 2 of 3"].waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(ribbon.waitForExistence(timeout: 5))
        XCTAssertEqual(ribbon.label, "Page 2 of 3")
        XCTAssertTrue(app.buttons["editor.back"].exists)
    }

    func testOnePageAtATimeTurnsWithASwipe() throws {
        let app = XCUIApplication()
        let first = openNotebook(app, input: "anyInput")
        let second = app.descendants(matching: .any)["page.canvas.2"]
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(second.waitForExistence(timeout: 10), "the stack starts continuous, with the next page under the first")

        app.buttons["More"].firstMatch.tap()
        app.buttons["View"].firstMatch.tap()
        let single = app.buttons["One Page at a Time"]
        XCTAssertTrue(single.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Continuous"].isSelected, "the stack is marked as the choice in force")
        single.tap()
        XCTAssertTrue(second.waitForNonExistence(timeout: 5), "only the page on show is laid out")
        XCTAssertTrue(first.exists)
        XCTAssertEqual(ribbon.label, "Page 1 of 3")
        attach(app, "one-page-at-a-time")
        let before = strokeCount(first)
        drag(on: first, y: 0.3)
        XCTAssertEqual(strokeCount(first, reaching: before + 1), before + 1, "writing carries on one page at a time")

        // With fingers drawing a one-finger swipe would draw, so from here only the Pencil draws and a finger turns.
        app.buttons["More"].firstMatch.tap()
        app.buttons["Draw With"].firstMatch.tap()
        let pencilOnly = app.buttons["Apple Pencil Only"]
        XCTAssertTrue(pencilOnly.waitForExistence(timeout: 5))
        pencilOnly.tap()
        // Held at the end: on a slow machine a quick swipe is over before the page has moved far enough, and it springs back.
        func swipe(_ page: XCUIElement, from start: Double, to end: Double) {
            page.coordinate(withNormalizedOffset: CGVector(dx: start, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: end, dy: 0.5)), withVelocity: 600, thenHoldForDuration: 0.4)
        }
        swipe(first, from: 0.8, to: 0.3)
        XCTAssertTrue(second.waitForExistence(timeout: 5), "a swipe turns to the next page")
        XCTAssertTrue(first.waitForNonExistence(timeout: 5))
        XCTAssertEqual(ribbon.label, "Page 2 of 3")

        swipe(second, from: 0.3, to: 0.8)
        XCTAssertTrue(first.waitForExistence(timeout: 5), "a swipe back turns to the page before")
        XCTAssertEqual(ribbon.label, "Page 1 of 3")

        app.buttons["More"].firstMatch.tap()
        app.buttons["View"].firstMatch.tap()
        XCTAssertTrue(single.waitForExistence(timeout: 5))
        XCTAssertTrue(single.isSelected, "the picker marks the choice in force")
        app.buttons["Continuous"].tap()
        XCTAssertTrue(second.waitForExistence(timeout: 5), "the pages are stacked again")
        XCTAssertTrue(first.exists)
    }

    /// Issue 66: More › View takes the margins from the sides of the pages, and gives them back.
    func testEdgeToEdgeTakesTheMarginsFromTheSides() throws {
        let app = XCUIApplication()
        let canvas = openNotebook(app, input: "anyInput"), screen = app.windows.firstMatch.frame
        canvas.waitUntilStill()
        let before = canvas.frame
        XCTAssertGreaterThan(before.minX, screen.minX + 5)
        XCTAssertLessThan(before.maxX, screen.maxX - 5)

        XCTAssertTrue(openViewCard(app))
        let row = app.buttons["Edge to Edge"].firstMatch
        XCTAssertFalse(row.isSelected)
        row.tap()
        canvas.waitUntilStill()
        XCTAssertEqual(canvas.frame.minX, screen.minX, accuracy: 1)
        XCTAssertEqual(canvas.frame.maxX, screen.maxX, accuracy: 1)
        attach(app, "edge-to-edge")
        let strokes = strokeCount(canvas)
        drag(on: canvas, y: 0.3)
        XCTAssertEqual(strokeCount(canvas, reaching: strokes + 1), strokes + 1, "writing carries on")

        XCTAssertTrue(openViewCard(app))
        XCTAssertTrue(row.isSelected, "the row is ticked")
        row.tap()
        canvas.waitUntilStill()
        XCTAssertEqual(canvas.frame.minX, before.minX, accuracy: 1)
        XCTAssertEqual(canvas.frame.maxX, before.maxX, accuracy: 1)
    }

    /// Opens More › View, and says whether its Appearance rows are there.
    private func openViewCard(_ app: XCUIApplication) -> Bool {
        if app.buttons["Keep Paper Light"].exists { return true }
        app.buttons["More"].firstMatch.tap()
        let view = app.buttons["View"].firstMatch
        guard view.waitForExistence(timeout: 5) else { return false }
        view.tap()
        return app.buttons["Keep Paper Light"].waitForExistence(timeout: 5)
    }

    /// Puts Appearance back to System and Keep Paper Light to off, so a run that stops half way leaves the simulator as it found it.
    private func restoreAppearance(_ app: XCUIApplication) {
        guard app.state == .runningForeground, openViewCard(app) else { return }
        let keep = app.buttons["Keep Paper Light"].firstMatch
        if keep.isSelected {
            // The row is dimmed in a light appearance, so Dark comes first.
            if !keep.isEnabled {
                app.buttons["Dark"].firstMatch.tap()
                guard openViewCard(app) else { return }
            }
            keep.tap()
            guard openViewCard(app) else { return }
        }
        app.buttons["System"].firstMatch.tap()
    }

    /// The average brightness of the middle of the page on screen, from 0 for black to 1 for white.
    private func brightness(of canvas: XCUIElement, in app: XCUIApplication) throws -> CGFloat {
        let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let visible = canvas.frame.intersection(app.frame), scale = CGFloat(image.width) / app.frame.width
        let rect = CGRect(x: visible.minX + visible.width * 0.3, y: visible.minY + visible.height * 0.3,
                          width: visible.width * 0.4, height: visible.height * 0.4).applying(CGAffineTransform(scaleX: scale, y: scale)).integral
        let width = Int(rect.width), height = Int(rect.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(try XCTUnwrap(image.cropping(to: rect)), in: CGRect(x: 0, y: 0, width: width, height: height))
        var total: CGFloat = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            total += 0.2126 * CGFloat(pixels[index]) + 0.7152 * CGFloat(pixels[index + 1]) + 0.0722 * CGFloat(pixels[index + 2])
        }
        return total / 255 / CGFloat(width * height)
    }

    /// Whether the page turns light, or dark, within a few seconds.
    private func pageBecomes(light: Bool, _ canvas: XCUIElement, in app: XCUIApplication) throws -> Bool {
        let deadline = Date().addingTimeInterval(8)
        repeat {
            let level = try brightness(of: canvas, in: app)
            if light ? level > 0.75 : level < 0.45 { return true }
            usleep(400_000)
        } while Date() < deadline
        return false
    }

    /// Issue 50: More › View sets Appearance and Keep Paper Light, and the page that is open follows at once.
    func testTheViewCardSetsAppearanceAndKeepsPaperLight() throws {
        let app = XCUIApplication()
        let canvas = openNotebook(app, input: "anyInput")
        canvas.waitUntilStill()
        addTeardownBlock { @MainActor in self.restoreAppearance(app) }
        XCTAssertTrue(try pageBecomes(light: true, canvas, in: app), "paper is light before anything is chosen")

        XCTAssertTrue(openViewCard(app))
        XCTAssertTrue(app.buttons["System"].isSelected, "the card marks the appearance in force")
        XCTAssertFalse(app.buttons["Keep Paper Light"].isSelected)
        app.buttons["Dark"].firstMatch.tap()
        XCTAssertTrue(try pageBecomes(light: false, canvas, in: app), "paper turns dark with the app")
        attach(app, "appearance-dark")

        XCTAssertTrue(openViewCard(app))
        XCTAssertTrue(app.buttons["Dark"].isSelected)
        XCTAssertTrue(app.buttons["Keep Paper Light"].isEnabled, "in Dark the row can be used")
        XCTAssertFalse(app.buttons["Keep Paper Light"].isSelected)
        app.buttons["Keep Paper Light"].firstMatch.tap()
        XCTAssertTrue(try pageBecomes(light: true, canvas, in: app), "the open page is light again, still in Dark")

        XCTAssertTrue(openViewCard(app))
        XCTAssertTrue(app.buttons["Dark"].isSelected, "the app is still dark")
        XCTAssertTrue(app.buttons["Keep Paper Light"].isSelected, "and paper is marked as kept light")
        attach(app, "appearance-keep-paper-light")
        app.buttons["Keep Paper Light"].firstMatch.tap()
        XCTAssertTrue(try pageBecomes(light: false, canvas, in: app), "turned off, the page goes dark again")

        XCTAssertTrue(openViewCard(app))
        XCTAssertFalse(app.buttons["Keep Paper Light"].isSelected)
        app.buttons["Light"].firstMatch.tap()
        XCTAssertTrue(try pageBecomes(light: true, canvas, in: app), "a light appearance gives light paper")
        XCTAssertTrue(openViewCard(app))
        XCTAssertFalse(app.buttons["Keep Paper Light"].isEnabled, "where paper is light already the row changes nothing")
        app.buttons["System"].firstMatch.tap()
    }

    /// Issue 35: a tap that misses the bar and lands on the status bar leaves the pages alone, unless Settings asks for the first page.
    func testATapOnTheStatusBarKeepsThePageUnlessSettingsAsks() throws {
        let app = XCUIApplication()
        let ribbon = app.buttons["editor.ribbon"]
        func openLastPage(_ arguments: [String] = []) {
            app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "pencilOnly"] + arguments
            app.launch()
            let notebook = app.buttons["notebook.Physics II 3"]
            XCTAssertTrue(notebook.waitForExistence(timeout: 30))
            notebook.tap()
            XCTAssertTrue(ribbon.waitForExistence(timeout: 20))
            let window = app.windows.firstMatch
            for _ in 0..<6 where ribbon.label != "Page 3 of 3" {
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                    .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: 1500, thenHoldForDuration: 0.1)
            }
            XCTAssertEqual(ribbon.label, "Page 3 of 3")
        }
        func tapOverTheTitle() {
            let title = app.element("editor.title").frame
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: title.midX, dy: 12)).tap()
        }

        openLastPage()
        tapOverTheTitle()
        let first = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Page 1 of 3"), object: ribbon)
        XCTAssertEqual(XCTWaiter().wait(for: [first], timeout: 3), .timedOut, "the pages stay where they were")
        XCTAssertEqual(ribbon.label, "Page 3 of 3")

        openLastPage(["-topTapScrolls", "YES"])
        tapOverTheTitle()
        wait(for: ribbon, until: NSPredicate(format: "label == %@", "Page 1 of 3"), timeout: 10)
    }

    func testABookmarkedPageIsListedUnderBookmarks() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let bookmark = app.buttons["editor.bookmark"]
        XCTAssertTrue(bookmark.waitForExistence(timeout: 20))
        XCTAssertEqual(bookmark.label, "Bookmark Page")
        bookmark.tap()
        XCTAssertEqual(bookmark.label, "Remove Bookmark")
        attach(app, "bookmarked")

        app.buttons["editor.ribbon"].tap()
        let bookmarks = app.buttons["Bookmarks"].firstMatch
        XCTAssertTrue(bookmarks.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Contents"].exists, "a notebook with no PDF in it has no contents to show")
        attach(app, "navigator-pages")
        bookmarks.tap()
        let row = app.buttons["Page 1, page 1"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "the bookmark is listed under its page")
        attach(app, "navigator-bookmarks")
        row.tap()
        XCTAssertTrue(bookmark.waitForExistence(timeout: 5))
        app.buttons["editor.undo"].tap()
        XCTAssertEqual(bookmark.label, "Bookmark Page", "bookmarking is one undo step")
    }

    func testAPDFsContentsFoldAndOpenTheirPages() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLongPDF", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Textbook"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 60))
        notebook.tap()
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 20))

        ribbon.tap()
        let contents = app.buttons["Contents"].firstMatch
        XCTAssertTrue(contents.waitForExistence(timeout: 10), "a PDF that came with contents has a tab for them")
        contents.tap()
        let part = app.buttons["Part 1, page 1"]
        XCTAssertTrue(part.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["Chapter 1, page 1"].value as? String, "Current", "the part the page is in is open, with the chapter marked")
        XCTAssertFalse(app.buttons["Chapter 61, page 61"].exists, "the other parts are folded")
        attach(app, "navigator-contents")
        try audit(app, [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription], screen: "navigator contents", modal: true)

        app.buttons["Show Sections Under Part 2"].tap()
        let chapter = app.buttons["Chapter 61, page 61"]
        XCTAssertTrue(chapter.waitForExistence(timeout: 5))
        app.buttons["Hide Sections Under Part 1"].tap()
        XCTAssertTrue(app.buttons["Chapter 11, page 11"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(part.value as? String, "Current", "folded, the part carries the mark for the chapter in it")
        attach(app, "navigator-contents-folded")
        chapter.tap()
        wait(for: ribbon, until: NSPredicate(format: "label == %@", "Page 61 of 300"), timeout: 10)

        ribbon.tap()
        XCTAssertTrue(contents.waitForExistence(timeout: 10))
        contents.tap()
        XCTAssertTrue(chapter.waitForExistence(timeout: 5), "the list opens to where the notebook is")
        XCTAssertEqual(chapter.value as? String, "Current")
        XCTAssertFalse(app.buttons["Chapter 11, page 11"].exists)
    }

    func testAStickerCanBePlacedMovedAndRemoved() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))

        func add(_ sticker: String) {
            app.buttons["Add"].firstMatch.tap()
            app.buttons["Sticker…"].firstMatch.tap()
            let tile = app.buttons["sticker.\(sticker)"]
            let drawer = app.scrollViews["sticker.drawer"]
            // The drawer opens half way up, where a swipe doesn't move it: a long drag raises it, the next scrolls down to the marks and tags.
            for _ in 0..<4 where !tile.waitForExistence(timeout: 3) {
                drawer.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
                    .press(forDuration: 0.05, thenDragTo: drawer.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: 600, thenHoldForDuration: 0.2)
            }
            XCTAssertTrue(tile.waitForExistence(timeout: 10))
            if sticker == "noteYellow" { attach(app, "sticker-drawer") }
            tile.tap()
        }
        add("noteYellow")
        let note = app.images["Sticker, Yellow Sticky Note"]
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        let done = app.buttons["editor.arrange.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "a new sticker arrives selected")
        let start = note.frame
        note.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)), withVelocity: 300, thenHoldForDuration: 0.1)
        XCTAssertLessThan(note.frame.midY, start.midY - 40, "dragging the selected sticker moves it")
        XCTAssertEqual(strokeCount(canvas), 0, "and draws nothing")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))

        drag(on: canvas, y: 0.22)
        XCTAssertEqual(strokeCount(canvas), 1, "ink goes over the sticker once it's put down")
        add("rainbow")
        add("stampImportant")
        app.buttons["Done"].firstMatch.tap()
        attach(app, "stickers-on-page")

        note.press(forDuration: 0.8)
        XCTAssertTrue(done.waitForExistence(timeout: 5), "touch and hold picks it up again")
        XCTAssertEqual(strokeCount(canvas), 1, "the hold leaves no dot")
        attach(app, "sticker-selected")
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5))
        app.buttons["editor.undo"].tap()
        XCTAssertTrue(note.waitForExistence(timeout: 5), "deleting is one undo step")
    }

    func testWidgetLinksOpenTheRightNotebook() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedJournal", "-drawingInput", "anyInput"]
        app.launch()
        XCTAssertTrue(app.buttons["notebook.Physics II 3"].waitForExistence(timeout: 30))

        XCUIDevice.shared.system.open(URL(string: "owlluna://quicknote")!)
        let title = app.buttons["editor.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 20), "a quick note opens straight into the editor")
        XCTAssertTrue(title.label.hasPrefix("Note "), title.label)
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        drag(on: canvas, y: 0.3)
        XCTAssertEqual(strokeCount(canvas), 1)

        XCUIDevice.shared.system.open(URL(string: "owlluna://today")!)
        let journal = NSPredicate(format: "label BEGINSWITH %@", "Journal")
        wait(for: title, until: journal, timeout: 30)
        XCTAssertEqual(app.buttons.matching(identifier: "editor.title").count, 1, "the note's editor has closed, not moved beside the journal")
        XCTAssertFalse(app.buttons["tabs.add"].exists, "nor behind a tab")
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertEqual(ribbon.label, "Page 4 of 4", "the note is put away and the journal opens on today's new page")

        ribbon.tap()
        let goTo = app.element("navigator.goto")
        XCTAssertTrue(goTo.waitForExistence(timeout: 10))
        goTo.tap()
        goTo.typeText("1")
        app.buttons["navigator.go"].firstMatch.tapWhenStill()
        wait(for: ribbon, until: NSPredicate(format: "label == %@", "Page 1 of 4"), timeout: 10)
        XCUIDevice.shared.system.open(URL(string: "owlluna://today")!)
        wait(for: ribbon, until: NSPredicate(format: "label == %@", "Page 4 of 4"), timeout: 10, "asking again turns back to today's page and adds nothing")

        app.buttons["editor.back"].tap()
        let note = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "notebook.Note ")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 20), "the note is on the shelf")
        note.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 20))
        XCTAssertTrue(title.label.hasPrefix("Note "), title.label)
        wait(for: canvas, until: NSPredicate(format: "value BEGINSWITH %@", "1 "), timeout: 20, "the note was saved with what was written in it")
    }

    func testAPictureFromPhotosLandsOnThePage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.canvas.1"].waitForExistence(timeout: 20))
        app.buttons["Add"].firstMatch.tap()
        app.buttons["Picture on This Page…"].firstMatch.tap()
        let photo = try app.firstPhotoInPicker()
        photo.tap()
        let picture = app.images["Picture"]
        if !picture.waitForExistence(timeout: 20), photo.exists { photo.tap() }
        XCTAssertTrue(picture.waitForExistence(timeout: 30), "the photo is placed on the current page")
        let done = app.buttons["editor.arrange.done"], ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "selected, ready to move")
        sleep(1)
        attach(app, "picture-on-page")
        // On an iPhone the page's number makes way for the bar until then.
        done.tap()
        XCTAssertTrue(ribbon.waitForExistence(timeout: 5))
        XCTAssertEqual(ribbon.label, "Page 1 of 3", "and no page was added")
    }

    private func openNotebook(_ app: XCUIApplication, input: String) -> XCUIElement {
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", input]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        return canvas
    }

    func testATextBoxCanBeTypedStyledAndEdited() throws {
        let app = XCUIApplication()
        let canvas = openNotebook(app, input: "anyInput")
        let strokes = strokeCount(canvas)

        app.buttons["Add"].firstMatch.tap()
        app.buttons["Text Box"].firstMatch.tap()
        let editor = app.textViews["page.text.editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 10), "a new text box opens ready to type in")
        editor.typeText("Molar mass")
        attach(app, "text-typing")
        let done = app.buttons["editor.arrange.done"]
        done.tap()
        let text = app.staticTexts["Molar mass"]
        XCTAssertTrue(text.waitForExistence(timeout: 5), "what was typed stays on the page")
        XCTAssertTrue(editor.waitForNonExistence(timeout: 5))
        XCTAssertEqual(strokeCount(canvas), strokes, "typing draws nothing")

        text.press(forDuration: 0.8)
        XCTAssertTrue(done.waitForExistence(timeout: 5), "touch and hold picks the box up")
        let before = text.frame
        app.buttons["editor.arrange.style"].tap()
        let title = app.buttons["Title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5), "a tap beside the card puts it away")
        XCTAssertGreaterThan(text.frame.height, before.height * 1.5, "a larger size makes a taller box")
        attach(app, "text-selected")

        app.buttons["editor.arrange.edit"].tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.typeText(" of water")
        done.tap()
        XCTAssertTrue(app.staticTexts["Molar mass of water"].waitForExistence(timeout: 5))
        app.buttons["editor.undo"].tap()
        XCTAssertTrue(text.waitForExistence(timeout: 5), "an edit is one undo step")
        sleep(1)
        attach(app, "text-on-page")

        app.buttons["Add"].firstMatch.tap()
        app.buttons["Text Box"].firstMatch.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        done.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "")).count, 0, "a box left empty isn't kept")
        XCTAssertTrue(text.exists)
    }

    func testALinkOpensItsPageAndComesBack() throws {
        let app = XCUIApplication()
        _ = openNotebook(app, input: "pencilOnly")
        let ribbon = app.buttons["editor.ribbon"]

        app.buttons["Add"].firstMatch.tap()
        app.buttons["Link…"].firstMatch.tap()
        let target = app.buttons["link.page.3"]
        XCTAssertTrue(target.waitForExistence(timeout: 10))
        let own = app.buttons["link.page.1"]
        XCTAssertFalse(own.isEnabled, "a page can't link to itself")
        own.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        XCTAssertFalse(app.buttons["editor.arrange.done"].waitForExistence(timeout: 2), "and a tap at its edge doesn't link to the page beside it")
        attach(app, "link-picker")
        target.tap()
        let link = app.links["Link to Page 3"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        let done = app.buttons["editor.arrange.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "a new link arrives selected")
        attach(app, "link-selected")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))

        link.tap()
        let label = NSPredicate(format: "label == %@", "Page 3 of 3")
        wait(for: ribbon, until: label, timeout: 10)
        let back = app.buttons["editor.link.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5), "the way back is offered")
        attach(app, "link-followed")
        back.tap()
        wait(for: ribbon, until: NSPredicate(format: "label == %@", "Page 1 of 3"), timeout: 10)
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        sleep(1)
        attach(app, "link-on-page")
    }

    func testALinkOpensAnotherNotebookAndComesBack() throws {
        let app = XCUIApplication()
        _ = openNotebook(app, input: "pencilOnly")
        let title = app.buttons["editor.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))

        app.buttons["Add"].firstMatch.tap()
        app.buttons["Link…"].firstMatch.tap()
        let tabs = app.element("link.tabs")
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons["Web"].tap()
        let address = app.textFields["link.web.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["link.web.add"].isEnabled, "nothing to add until there is an address")
        address.tap()
        address.typeText("www.swift.org/documentation")
        attach(app, "link-web")
        app.buttons["link.web.add"].tapWhenStill()
        let web = app.links["Web link, swift.org/documentation"]
        XCTAssertTrue(web.waitForExistence(timeout: 5), "the link is named after its address")
        let done = app.buttons["editor.arrange.done"]
        done.tap()

        app.buttons["Add"].firstMatch.tap()
        app.buttons["Link…"].firstMatch.tap()
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons["Another Notebook"].tap()
        let other = app.buttons["link.notebook.Studio Notes 2"]
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["link.notebook.Physics II 3"].exists, "a notebook doesn't link to itself here")
        attach(app, "link-notebooks")
        other.tap()
        let page = app.buttons["link.notebook.page.2"]
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        attach(app, "link-notebook-pages")
        page.tap()
        let link = app.links["Link to the notebook Studio Notes 2"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        attach(app, "link-notebook-selected")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))

        link.tap()
        wait(for: title, until: NSPredicate(format: "label BEGINSWITH %@", "Studio Notes 2"), timeout: 30)
        let ribbon = app.buttons["editor.ribbon"]
        XCTAssertTrue(ribbon.waitForExistence(timeout: 10))
        XCTAssertTrue(ribbon.label.hasPrefix("Page 2 of"), "the other notebook opens at the linked page: \(ribbon.label)")
        let back = app.buttons["editor.link.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 10), "the way back is offered")
        XCTAssertEqual(back.label, "Back to Physics II 3")
        attach(app, "link-notebook-followed")
        back.tap()
        wait(for: title, until: NSPredicate(format: "label BEGINSWITH %@", "Physics II 3"), timeout: 30)
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        sleep(1)
        attach(app, "links-on-page")
    }

    func testARecordingReplaysWithItsInk() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedReplay", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Lecture Replay"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        XCTAssertEqual(strokeCount(canvas, reaching: 4), 4)

        app.buttons["Recordings"].firstMatch.tap()
        let replay = app.buttons["recording.replay.1"]
        XCTAssertTrue(replay.waitForExistence(timeout: 10))
        attach(app, "recordings-list")
        replay.tap()
        // Paused before anything else is looked at: once its 20 seconds are over, a tap starts it again.
        let play = app.buttons["editor.replay.play"]
        wait(for: play, until: NSPredicate(format: "label == 'Pause'"), "it starts by itself")
        play.tap()
        wait(for: play, until: NSPredicate(format: "label == 'Play'"), "paused")
        let bar = app.descendants(matching: .any)["editor.replay.bar"]
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["editor.back"].waitForNonExistence(timeout: 5), "the toolbar is put away")
        sleep(1)
        attach(app, "replay-start")
        XCTAssertTrue((bar.value as? String ?? "").hasSuffix("of 5 strokes written"), "\(String(describing: bar.value))")

        drag(on: canvas, y: 0.6)
        XCTAssertTrue(bar.exists, "a sideways drag doesn't pull the editor shut")
        XCTAssertEqual(strokeCount(canvas), 4, "and nothing can be written while replaying")

        let position = app.sliders["editor.replay.position"]
        position.adjust(toNormalizedSliderPosition: 0.55)
        sleep(1)
        attach(app, "replay-middle")
        let middle = bar.value as? String ?? ""
        XCTAssertTrue(["2 of 5 strokes written", "3 of 5 strokes written"].contains(middle), middle)
        // `adjust` only gets near: on a slow machine the thumb stops short of the finger, so it can take another go.
        for _ in 0..<4 where bar.value as? String != "5 of 5 strokes written" {
            position.adjust(toNormalizedSliderPosition: 1)
            sleep(2)
        }
        attach(app, "replay-end")
        XCTAssertEqual(bar.value as? String, "5 of 5 strokes written")
        XCTAssertTrue(app.descendants(matching: .any)["page.canvas.2"].waitForExistence(timeout: 5), "the replay turned to the second page")

        app.buttons["editor.replay.done"].tap()
        XCTAssertTrue(app.buttons["editor.back"].waitForExistence(timeout: 5))
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5))
    }

    func testInkIsSelectedAndMovedAcrossPages() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedReplay", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Lecture Replay"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let first = app.descendants(matching: .any)["page.canvas.1"], second = app.descendants(matching: .any)["page.canvas.2"]
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        XCTAssertEqual(strokeCount(first, reaching: 4), 4)

        app.buttons["More"].firstMatch.tap()
        app.buttons["Select Ink Across Pages"].firstMatch.tap()
        let status = app.staticTexts["editor.ink.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertEqual(status.label, "Draw round ink on any page")
        func drag(_ from: CGVector, _ to: CGVector) {
            first.coordinate(withNormalizedOffset: from).press(forDuration: 0.1, thenDragTo: first.coordinate(withNormalizedOffset: to), withVelocity: 400, thenHoldForDuration: 0.2)
        }

        drag(CGVector(dx: 0.1, dy: 0.43), CGVector(dx: 0.9, dy: 0.53))
        XCTAssertEqual(status.label, "1 stroke. Drag to move, tap for more.", "a drag across the last line of writing catches it")
        XCTAssertEqual(strokeCount(first), 4, "and draws nothing")
        attach(app, "ink-selected")

        drag(CGVector(dx: 0.4, dy: 0.48), CGVector(dx: 0.4, dy: 1.07))
        XCTAssertEqual(strokeCount(first), 3, "dragged past the foot of the page, the line leaves it")
        XCTAssertEqual(strokeCount(second), 3, "and joins the next page")
        sleep(1)
        attach(app, "ink-moved")
        app.buttons["editor.ink.undo"].tap()
        XCTAssertEqual(strokeCount(first), 4, "one undo puts both pages back")
        XCTAssertEqual(strokeCount(second), 2)

        drag(CGVector(dx: 0.1, dy: 0.13), CGVector(dx: 0.9, dy: 0.32))
        XCTAssertEqual(status.label, "2 strokes. Drag to move, tap for more.")
        // A tap on what is caught opens its card. The copies land a little down and to the right, and are what is caught then.
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.22)).tap()
        XCTAssertTrue(app.buttons["editor.ink.duplicate"].waitForExistence(timeout: 5))
        attach(app, "ink-card")
        app.buttons["editor.ink.duplicate"].tap()
        XCTAssertEqual(strokeCount(first), 6)
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.25)).tap()
        XCTAssertTrue(app.buttons["editor.ink.delete"].waitForExistence(timeout: 5))
        app.buttons["editor.ink.delete"].tap()
        XCTAssertEqual(strokeCount(first), 4, "the copies were what was selected")
        app.buttons["editor.ink.done"].tap()
        XCTAssertTrue(app.buttons["editor.ribbon"].waitForExistence(timeout: 5))
        drag(CGVector(dx: 0.2, dy: 0.7), CGVector(dx: 0.7, dy: 0.72))
        XCTAssertEqual(strokeCount(first), 5, "writing carries on afterwards")
    }

    /// Issues 34 and 39: after the lasso moved ink, one finger must still scroll where only the Pencil draws.
    func testOneFingerScrollsAfterTheLassoMovesInk() throws {
        // Upright the whole page fits on screen and the canvas has nowhere to scroll; on its side the canvas shows part of the page.
        XCUIDevice.shared.orientation = .landscapeLeft
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        // "System Setting": on a simulator fingers draw while the tools are out, and only the Pencil once they are put away.
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedReplay", "-drawingInput", "system"]
        app.launch()
        let notebook = app.buttons["notebook.Lecture Replay"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let first = app.element("page.canvas.1"), second = app.element("page.canvas.2")
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        first.waitUntilStill()
        let undo = app.buttons["editor.undo"]
        XCTAssertFalse(undo.isEnabled)
        // The seeded lines run from x 120 to 480 at y 140, 220, 300 and 380 on a page 612 points wide.
        let page = first.frame, scale = page.width / 612
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: page.minX + x * scale, dy: page.minY + y * scale))
        }

        app.buttons["editor.tools.lasso"].tap()
        point(100, 115).press(forDuration: 0.1, thenDragTo: point(510, 165), withVelocity: 400, thenHoldForDuration: 0.2)
        point(260, 128).press(forDuration: 0.2, thenDragTo: point(260, 200), withVelocity: 300, thenHoldForDuration: 0.1)
        XCTAssertTrue(undo.isEnabled, "the lasso caught the first line and moved it")
        attach(app, "lasso-moved-ink")

        app.buttons["Hide Tools"].firstMatch.tap()
        second.waitUntilStill()
        let top = second.frame.minY
        // The line now runs at y 212. A finger that lands on it moves it once more, and the pages stay put.
        point(300, 212).press(forDuration: 0.1, thenDragTo: point(300, 262), withVelocity: 300, thenHoldForDuration: 0.1)
        XCTAssertEqual(second.frame.minY, top, accuracy: 1, "a finger on the caught ink moves it, not the pages")
        undo.tap()
        XCTAssertTrue(undo.isEnabled, "each move is an undo step of its own")
        point(560, 150).press(forDuration: 0.05, thenDragTo: point(560, 50), withVelocity: 600, thenHoldForDuration: 0.2)
        second.waitUntilStill()
        XCTAssertLessThan(second.frame.minY, top - 50, "one finger scrolls the pages")
    }

    /// Issue 39: the tray's lasso keeps what it caught while the pages are zoomed, and carries it onto the next page.
    func testTheLassoKeepsItsInkThroughAZoomAndCarriesItToTheNextPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedReplay", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Lecture Replay"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let first = app.element("page.canvas.1"), second = app.element("page.canvas.2")
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        first.waitUntilStill()
        XCTAssertEqual(strokeCount(first), 4)

        let lasso = app.buttons["editor.tools.lasso"], status = app.staticTexts["editor.ink.status"]
        lasso.tap()
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.43))
            .press(forDuration: 0.1, thenDragTo: first.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.53)), withVelocity: 400, thenHoldForDuration: 0.2)
        XCTAssertTrue(status.waitForExistence(timeout: 5), "a drag across the last line of writing catches it")
        XCTAssertEqual(status.label, "1 stroke. Drag to move, tap for more.")
        XCTAssertTrue(lasso.isHittable, "the tools stay out: the lasso is one of them")

        first.pinch(withScale: 1.8, velocity: 2)
        first.waitUntilStill()
        XCTAssertEqual(status.label, "1 stroke. Drag to move, tap for more.", "zoomed in, the line is still caught")
        attach(app, "lasso-kept-through-zoom")
        app.chooseFromMore("Fit Width", in: "View")
        first.waitUntilStill()
        XCTAssertEqual(status.label, "1 stroke. Drag to move, tap for more.", "and fitted to the width again")

        // The caught line runs at 48% of the page's height; 7% past its foot is the head of the next page.
        let page = first.frame
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: page.minX + x * page.width, dy: page.minY + y * page.height))
        }
        point(0.4, 0.48).press(forDuration: 0.1, thenDragTo: point(0.4, 1.07), withVelocity: 400, thenHoldForDuration: 0.2)
        XCTAssertEqual(strokeCount(first), 3, "dragged past the foot of the page, the line leaves it")
        XCTAssertEqual(strokeCount(second), 3, "and joins the next page")
        attach(app, "lasso-carried")
        app.buttons["editor.ink.undo"].tap()
        XCTAssertEqual(strokeCount(first), 4, "one undo puts both pages back")
        XCTAssertEqual(strokeCount(second), 2)

        app.buttons["editor.tools.1"].tap()
        XCTAssertTrue(status.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editor.ribbon"].exists, "the editor never left writing")
    }

    /// The card on caught ink cuts and copies it, and a tap on bare paper pastes it there.
    func testCaughtInkIsCopiedCutAndPastedFromItsCard() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedReplay", "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.Lecture Replay"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let first = app.element("page.canvas.1")
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        first.waitUntilStill()
        XCTAssertEqual(strokeCount(first), 4)
        func tap(_ x: CGFloat, _ y: CGFloat) { first.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap() }
        let status = app.staticTexts["editor.ink.status"], paste = app.buttons["editor.ink.paste"]

        app.buttons["editor.tools.lasso"].tap()
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.43))
            .press(forDuration: 0.1, thenDragTo: first.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.53)), withVelocity: 400, thenHoldForDuration: 0.2)
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        tap(0.4, 0.48)
        XCTAssertTrue(app.buttons["editor.ink.copy"].waitForExistence(timeout: 5), "a tap on the caught line opens its card")
        attach(app, "ink-card-on-lasso")
        // A card's rows take their text size when it opens, so the audit's change of size mid-card isn't asked of them.
        try audit(app, [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription], screen: "ink card", popover: true)
        app.buttons["editor.ink.copy"].tap()
        XCTAssertEqual(strokeCount(first), 4, "copying leaves the page as it was")

        tap(0.5, 0.75)
        XCTAssertTrue(status.waitForNonExistence(timeout: 5), "a tap away lets the line go")
        tap(0.5, 0.75)
        XCTAssertTrue(paste.waitForExistence(timeout: 5), "with nothing caught, a tap on bare paper offers to paste")
        attach(app, "ink-paste-card")
        paste.tap()
        XCTAssertEqual(strokeCount(first), 5)
        XCTAssertTrue(status.waitForExistence(timeout: 5), "the pasted line is caught where it landed")

        tap(0.5, 0.75)
        XCTAssertTrue(app.buttons["editor.ink.cut"].waitForExistence(timeout: 5))
        app.buttons["editor.ink.cut"].tap()
        XCTAssertEqual(strokeCount(first), 4, "cutting takes it off the page")
        tap(0.3, 0.9)
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        XCTAssertEqual(strokeCount(first), 5, "and it pastes again from the clipboard")
        app.buttons["editor.ink.undo"].tap()
        XCTAssertEqual(strokeCount(first), 4)
    }

    /// The box round caught ink has a tab on each corner, a bar on each side and a knob: they resize, stretch and turn it.
    func testCaughtInkIsResizedStretchedAndTurnedByItsHandles() throws {
        let app = XCUIApplication()
        // "System Setting": on a simulator fingers draw while the tools are out, and only the Pencil once they are put away.
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-seedReplay", "-drawingInput", "system"]
        app.launch()
        let notebook = app.buttons["notebook.Lecture Replay"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let first = app.element("page.canvas.1")
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        first.waitUntilStill()
        let status = app.staticTexts["editor.ink.status"], undo = app.buttons["editor.undo"]
        let tab = app.otherElements["page.ink.bottomRight"], bar = app.otherElements["page.ink.right"], knob = app.otherElements["page.ink.knob"]
        /// The whole numbers in what a handle says of the ink: its width and height in points.
        func size(_ handle: XCUIElement) -> [Double] { ((handle.value as? String) ?? "").split { !$0.isNumber }.compactMap { Double($0) } }
        func drag(_ handle: XCUIElement, by offset: CGVector) {
            let from = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(offset), withVelocity: 300, thenHoldForDuration: 0.2)
        }

        app.buttons["editor.tools.lasso"].tap()
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.43))
            .press(forDuration: 0.1, thenDragTo: first.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.53)), withVelocity: 400, thenHoldForDuration: 0.2)
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "the box round the caught line wears its handles")
        XCTAssertEqual(knob.value as? String, "Upright")
        let before = size(tab)
        XCTAssertEqual(before.count, 2)
        attach(app, "ink-handles")
        try audit(app, [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription], screen: "ink handles")

        drag(tab, by: CGVector(dx: 80, dy: 40))
        let larger = size(tab)
        XCTAssertGreaterThan(larger[0], before[0] + 20, "a corner tab dragged outwards makes the line larger")
        XCTAssertEqual(larger[0] / larger[1], before[0] / before[1], accuracy: 0.7, "and keeps its proportions")
        XCTAssertEqual(status.label, "1 stroke. Drag to move, tap for more.", "the line stays caught")

        // With the tools put away a finger scrolls the pages, and one that lands on a handle still works it.
        app.buttons["Hide Tools"].firstMatch.tap()
        first.waitUntilStill()
        let top = first.frame.minY
        drag(bar, by: CGVector(dx: -60, dy: 0))
        let narrower = size(tab)
        XCTAssertLessThan(narrower[0], larger[0] - 20, "a side bar dragged inwards makes the line narrower")
        XCTAssertEqual(narrower[1], larger[1], accuracy: 1, "and no shorter")
        XCTAssertEqual(first.frame.minY, top, accuracy: 1, "the pages stay put under a finger on a handle")

        // The knob stands about sixty points over the middle of the box: carried level with it, it has turned a quarter.
        drag(knob, by: CGVector(dx: 60, dy: 60))
        XCTAssertEqual(knob.value as? String, "Turned 90° right", "the knob turns the line, settling on the quarter turn")
        XCTAssertEqual(size(tab)[0], narrower[0], accuracy: 1, "its box stands turned with it")
        attach(app, "ink-turned")

        undo.tap()
        XCTAssertTrue(status.waitForNonExistence(timeout: 5), "undoing lets the line go")
        undo.tap()
        XCTAssertTrue(undo.isEnabled)
        undo.tap()
        XCTAssertFalse(undo.isEnabled, "each drag of a handle was one undo step")
    }

    func testDrawAndHoldStraightensAStroke() throws {
        let app = XCUIApplication()
        let canvas = openNotebook(app, input: "anyInput")
        let undo = app.buttons["editor.undo"]
        func draw(hold: TimeInterval, y: Double) {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: y))
                .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: y + 0.12)), withVelocity: 400, thenHoldForDuration: hold)
        }

        draw(hold: 0.1, y: 0.2)
        XCTAssertEqual(strokeCount(canvas), 1)
        undo.tap()
        XCTAssertEqual(strokeCount(canvas), 0, "a stroke lifted straight away is left as drawn: one undo removes it")

        draw(hold: 1.2, y: 0.4)
        XCTAssertEqual(strokeCount(canvas), 1)
        sleep(1)
        attach(app, "shape-straightened")
        undo.tap()
        XCTAssertEqual(strokeCount(canvas), 1, "after a hold the stroke was straightened: the first undo gives the hand-drawn one back")
        undo.tap()
        XCTAssertEqual(strokeCount(canvas), 0, "and the second removes it")
    }

    func testAFingerThatCannotDrawIsToldHowItCan() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "pencilOnly", "-freshToolPresets",
                               "-freshFingerDrawHint"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.element("page.canvas.1")
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        let letFingersDraw = app.buttons["Let Fingers Draw"]
        XCTAssertFalse(letFingersDraw.exists)

        drag(on: canvas, y: 0.3)
        XCTAssertTrue(letFingersDraw.waitForExistence(timeout: 5), "a finger that drew nothing is told why")
        XCTAssertEqual(strokeCount(canvas), 0)
        let notice = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Only Apple Pencil draws right now.")).firstMatch
        XCTAssertTrue(notice.exists)
        attach(app, "only-pencil-draws")

        letFingersDraw.tap()
        XCTAssertTrue(letFingersDraw.waitForNonExistence(timeout: 5), "the notice goes")
        XCTAssertFalse(notice.exists)
        drag(on: canvas, y: 0.5)
        XCTAssertEqual(strokeCount(canvas), 1, "and now a finger draws")
    }

    func testPresenterNotesSitBesideThePage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-secondScreenInset"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.canvas.1"].waitForExistence(timeout: 20))

        app.chooseFromMore("Presenter Notes…", in: "Present")
        let editor = app.textViews["presenter.notes.editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.typeText("Start with the question")
        let notesDone = app.buttons["presenter.notes.done"]
        notesDone.waitUntilStill()
        attach(app, "presenter-notes-sheet")
        notesDone.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 5))

        app.chooseFromMore("Start Presenting", in: "Present")
        let panel = app.descendants(matching: .any)["presenter.panel"]
        XCTAssertTrue(panel.waitForExistence(timeout: 10), "with a second screen showing the page, the iPad keeps the notes beside it")
        XCTAssertTrue(app.staticTexts["Start with the question"].waitForExistence(timeout: 5))
        let stage = app.images["presentation.stage.page"]
        XCTAssertTrue(stage.waitForExistence(timeout: 10))
        XCTAssertEqual(stage.frame.height, 270, accuracy: 2, "the audience still sees the whole page")
        sleep(1)
        attach(app, "presenter-view")

        let next = app.buttons["presenter.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(app.staticTexts["Page 2 of 3"].waitForExistence(timeout: 5), "tapping the next page shows it")
        XCTAssertTrue(app.staticTexts["presenter.notes.empty"].waitForExistence(timeout: 5))
        app.buttons["editor.present.next"].tap()
        XCTAssertTrue(app.staticTexts["presenter.last"].waitForExistence(timeout: 5))

        app.buttons["editor.present.notes"].tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 5), "the panel can be put away")
        app.buttons["editor.present.done"].tap()
        XCTAssertTrue(app.buttons["editor.ribbon"].waitForExistence(timeout: 5))
    }

    func testPagesExportAsImagesAndTheLibraryBacksUp() throws {
        let app = XCUIApplication()
        _ = openNotebook(app, input: "anyInput")
        app.buttons["editor.export"].tap()
        app.buttons["Every Page as an Image…"].firstMatch.tap()
        let start = app.buttons["export.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), "the pages are chosen first")
        start.tap()
        let ready = app.staticTexts["Your 3 images are ready."]
        XCTAssertTrue(ready.waitForExistence(timeout: 30), "one image for each of the notebook's three pages")
        attach(app, "export-images")
        app.buttons["Done"].firstMatch.tap()
        app.buttons["editor.back"].tap()

        let settings = app.buttons["Settings"].firstMatch
        if !settings.waitForExistence(timeout: 10) || !settings.isHittable { app.buttons["ToggleSidebar"].firstMatch.tap() }
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let backUp = app.buttons["settings.backup.create"]
        // Far enough up that the row a finished backup adds under it is on screen too.
        let foot = app.windows.firstMatch.frame.maxY - 160
        for _ in 0..<6 where !backUp.exists || !backUp.isHittable || backUp.frame.maxY > foot { app.scrollSettings() }
        XCTAssertTrue(backUp.waitForExistence(timeout: 5))
        attach(app, "settings-backup")
        backUp.tap()
        XCTAssertTrue(app.buttons["settings.backup.share"].waitForExistence(timeout: 30), "the backup is written and offered to share")
    }

    func testAStickerOfYourOwnIsMadeFromAPhoto() throws {
        let app = XCUIApplication()
        _ = openNotebook(app, input: "anyInput")
        app.buttons["Add"].firstMatch.tap()
        app.buttons["Sticker…"].firstMatch.tap()
        let new = app.buttons["sticker.new"]
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        attach(app, "sticker-drawer-own-empty")
        new.tap()
        let photo = try app.firstPhotoInPicker()
        photo.tap()
        let mine = app.buttons["sticker.mine.1"]
        let whole = app.buttons["Use Whole Photo"]
        if !mine.waitForExistence(timeout: 20), !whole.exists, photo.exists { photo.tap() }
        if !mine.waitForExistence(timeout: 20) {
            XCTAssertTrue(whole.waitForExistence(timeout: 20), "with no subject to lift, the whole photo is offered")
            whole.tap()
        }
        XCTAssertTrue(mine.waitForExistence(timeout: 20), "the new sticker is kept in the drawer")
        sleep(1)
        attach(app, "sticker-drawer-own")
        mine.tap()
        let placed = app.images["Sticker"]
        XCTAssertTrue(placed.waitForExistence(timeout: 20), "and lands on the page")
        XCTAssertTrue(app.buttons["editor.arrange.done"].waitForExistence(timeout: 5))
        sleep(1)
        let before = placed.frame
        let handle = app.otherElements["Resize and rotate"].firstMatch
        XCTAssertTrue(handle.waitForExistence(timeout: 5))
        // Points on the window: one taken from the handle is looked up again at every step of the drag, as the handle moves.
        let grip = handle.frame, window = app.coordinate(withNormalizedOffset: .zero)
        window.withOffset(CGVector(dx: grip.midX, dy: grip.midY))
            .press(forDuration: 0.1, thenDragTo: window.withOffset(CGVector(dx: grip.midX + grip.width * 2, dy: grip.midY + grip.height * 1.7)),
                   withVelocity: 200, thenHoldForDuration: 0.2)
        XCTAssertGreaterThan(placed.frame.width, before.width * 1.2, "the handle makes it larger")
        sleep(1)
        attach(app, "sticker-own-on-page")
    }

    func testTheSecondScreenShowsOnlyThePageWhileWriting() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-secondScreenInset"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))

        app.chooseFromMore("Whole Page", in: "Present")
        let stage = app.images["presentation.stage.page"]
        XCTAssertTrue(stage.waitForExistence(timeout: 10), "the page goes up on the second screen")
        XCTAssertTrue(app.buttons["editor.ribbon"].exists, "the editor stays as it is")
        XCTAssertFalse(app.buttons["editor.present.done"].exists)
        XCTAssertEqual(stage.frame.height, 270, accuracy: 2, "the whole page, as tall as the screen")

        let strokes = strokeCount(canvas)
        drag(on: canvas, y: 0.5)
        XCTAssertEqual(strokeCount(canvas), strokes + 1, "and is written on as ever")
        canvas.pinch(withScale: 2, velocity: 1.5)
        sleep(1)
        XCTAssertEqual(stage.frame.height, 270, accuracy: 2, "zooming in doesn't show")
        attach(app, "second-screen-writing")

        app.chooseFromMore("Page as I See It", in: "Present")
        sleep(1)
        XCTAssertGreaterThan(stage.frame.height, 270 * 1.08, "until the page is shown as it is seen here")
        attach(app, "second-screen-as-seen")

        app.chooseFromMore("Mirror iPad", in: "Present")
        XCTAssertTrue(stage.waitForNonExistence(timeout: 5), "the second screen is handed back")

        app.chooseFromMore("Whole Page", in: "Present")
        XCTAssertTrue(stage.waitForExistence(timeout: 10))
        app.buttons["editor.back"].tap()
        XCTAssertTrue(notebook.waitForExistence(timeout: 10))
        XCTAssertTrue(stage.waitForNonExistence(timeout: 5), "and when the notebook is closed")
    }

    func testPresentingTakesOverASecondScreen() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "modes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-secondScreenInset"]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        let stage = app.images["presentation.stage.page"]
        XCTAssertFalse(stage.exists, "nothing is put on the second screen until presenting starts")

        app.chooseFromMore("Start Presenting", in: "Present")
        let done = app.buttons["editor.present.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertTrue(app.images["editor.present.screen"].waitForExistence(timeout: 5), "the bar says the second screen is in use")
        XCTAssertTrue(stage.waitForExistence(timeout: 10), "the page goes up on the second screen")
        // With the notes put away the page has the whole iPad, so a pinch zooms past the height of the screen.
        app.buttons["editor.present.notes"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["presenter.panel"].waitForNonExistence(timeout: 5))
        sleep(1)
        let whole = stage.frame
        XCTAssertEqual(whole.height, 270, accuracy: 2, "the whole page, as tall as the screen")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3))
            .press(forDuration: 0.1, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.4)), withVelocity: 600, thenHoldForDuration: 0.2)
        attach(app, "second-screen")

        canvas.pinch(withScale: 3, velocity: 1.5)
        sleep(1)
        attach(app, "second-screen-zoomed")
        XCTAssertGreaterThan(stage.frame.height, whole.height * 1.08, "zooming in on the iPad zooms the second screen")

        app.buttons["editor.present.next"].tap()
        XCTAssertTrue(app.staticTexts["Page 2 of 3"].waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertEqual(stage.frame.height, 270, accuracy: 2, "the next page is shown whole again")
        done.tap()
        XCTAssertTrue(stage.waitForNonExistence(timeout: 5), "the second screen is handed back when presenting ends")
        XCTAssertTrue(app.buttons["editor.ribbon"].waitForExistence(timeout: 5))
    }
}
