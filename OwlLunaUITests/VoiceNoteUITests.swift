import XCTest

/// A voice note plays where it lies, is recorded onto the page it is added to, and is named and shared from its bar.
@MainActor
final class VoiceNoteUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The seeded notebook, open at the page with a note called "Prof's hint", eight seconds long.
    private func openSeminar(_ app: XCUIApplication) -> XCUIElement {
        app.launchArguments = ["-storageRoot", "voicenote", "-resetStorage", "-seedLibrary", "1", "-seedVoice", "-fakeMicrophone",
                               "-drawingInput", "anyInput", "-freshToolPresets", "-appearance", "light"]
        app.launch()
        let notebook = app.buttons["notebook.Seminar"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.element("page.canvas.1")
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        return canvas
    }

    private func wait(_ note: XCUIElement, says value: String, _ message: String = "", timeout: TimeInterval = 10) {
        let said = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: note)
        let result = XCTWaiter().wait(for: [said], timeout: timeout)
        XCTAssertEqual(result, .completed, "\(value) \(message): \(String(describing: note.exists ? note.value : nil))")
    }

    /// A note nobody has named, in the state VoiceOver reads for it.
    private func unnamedNote(_ app: XCUIApplication, value: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == 'Voice Note' AND value \(value)")).firstMatch
    }

    func testATapPlaysANoteWhereItLiesAndAnotherHoldsIt() throws {
        let app = XCUIApplication()
        _ = openSeminar(app)
        let note = app.buttons["Voice note, Prof's hint"]
        XCTAssertTrue(note.waitForExistence(timeout: 10))
        XCTAssertEqual(note.value as? String, "8 seconds")
        attach(app, "note")

        note.tap()
        wait(note, says: "Playing")
        XCTAssertFalse(app.buttons["editor.arrange.done"].exists, "a tap plays it and leaves it put down")
        attach(app, "note-playing")
        note.tap()
        wait(note, says: "Paused", "a second tap holds it where it is")
        attach(app, "note-paused")
        note.tap()
        wait(note, says: "Playing", "and the next goes on")
        wait(note, says: "8 seconds", "at its end it is as it was", timeout: 20)
    }

    func testANoteIsRecordedOnThePageWhileWritingGoesOnAndUndoTakesItOff() throws {
        let app = XCUIApplication()
        let canvas = openSeminar(app)
        let record = app.buttons["editor.record"]
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        XCTAssertEqual(record.label, "Record Audio")

        app.buttons["Add"].firstMatch.tap()
        let row = app.buttons["editor.add.voice"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        let recording = unnamedNote(app, value: "== 'Recording'")
        XCTAssertTrue(recording.waitForExistence(timeout: 10), "it lands on the page already recording")
        XCTAssertFalse(app.buttons["editor.arrange.done"].exists, "and isn't picked up, so writing goes on")
        XCTAssertEqual(record.label, "Stop Recording", "the bar shows it and stops it too")

        // Below the label, which lands in the middle of what shows.
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.75))
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.8)))
        XCTAssertTrue(recording.exists, "writing leaves it recording")
        attach(app, "note-recording")

        recording.tap()
        let note = unnamedNote(app, value: "CONTAINS 'second'")
        XCTAssertTrue(note.waitForExistence(timeout: 10), "a tap stops it, and it says how long it is")
        XCTAssertEqual(record.label, "Record Audio")
        attach(app, "note-recorded")

        let undo = app.buttons["editor.undo"], redo = app.buttons["editor.redo"]
        undo.tap()
        XCTAssertTrue(note.waitForNonExistence(timeout: 5), "one undo takes the whole note off")
        XCTAssertTrue(undo.isEnabled, "the writing done meanwhile is its own step")
        redo.tap()
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        note.tap()
        XCTAssertTrue(unnamedNote(app, value: "== 'Playing'").waitForExistence(timeout: 10), "what was recorded plays")
    }

    func testAHeldNoteIsNamedPlayedAndSharedFromItsBar() throws {
        let app = XCUIApplication()
        _ = openSeminar(app)
        let note = app.buttons["Voice note, Prof's hint"]
        XCTAssertTrue(note.waitForExistence(timeout: 10))
        note.press(forDuration: 0.8)
        let done = app.buttons["editor.arrange.done"], play = app.buttons["editor.arrange.play"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "a hold picks it up")
        XCTAssertEqual(play.label, "Play")
        XCTAssertFalse(app.buttons["Bring Forward"].exists, "it lies over the ink, so there are no layers to move it through")
        attach(app, "note-selected")

        app.buttons["editor.arrange.rename"].tap()
        let field = app.textFields["voice.rename.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Prof's hint")
        attach(app, "note-rename")
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 11) + "Exam tip")
        app.buttons["Save"].tap()
        let named = app.buttons["Voice note, Exam tip"]
        XCTAssertTrue(named.waitForExistence(timeout: 5), "the label carries its new name")
        XCTAssertTrue(done.exists, "and stays picked up")

        play.tap()
        wait(named, says: "Playing")
        XCTAssertEqual(play.label, "Pause")
        play.tap()
        wait(named, says: "Paused")
        XCTAssertEqual(play.label, "Play")

        app.buttons["editor.arrange.share"].tap()
        let files = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Save to Files'")).firstMatch
        XCTAssertTrue(files.waitForExistence(timeout: 10), "the share sheet offers what was said")
        attach(app, "note-share")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.5)).tap()
        XCTAssertTrue(files.waitForNonExistence(timeout: 10))

        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertTrue(named.exists)
    }
}
