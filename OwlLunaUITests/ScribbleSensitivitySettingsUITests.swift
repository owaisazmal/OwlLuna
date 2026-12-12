import XCTest

/// Scribble Sensitivity in Settings: its strip shows only while Scribble to Erase is on, and every stop it picks is
/// still chosen after the app is quit and opened again.
@MainActor
final class ScribbleSensitivitySettingsUITests: XCTestCase {
    private let stops = ["Stricter", "Standard", "Easier"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func launch(_ app: XCUIApplication, reset: Bool) {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-storageRoot", "scribbleSensitivity"] + (reset ? ["-resetStorage", "-seedLibrary", "3"] : []) + ["-appearance", "light"]
        app.launch()
        XCTAssertTrue(app.buttons["notebook.Physics II 3"].waitForExistence(timeout: 30))
    }

    /// Opens Settings and scrolls until the Scribble to Erase switch, and the strip under it if it is there, are on screen.
    private func openScribble(_ app: XCUIApplication) -> XCUIElement {
        let settings = app.buttons["Settings"].firstMatch
        if !settings.waitForExistence(timeout: 10) || !settings.isHittable { app.buttons["ToggleSidebar"].firstMatch.tap() }
        settings.tap()
        let scribble = app.switches["settings.pencil.scribble"], strip = app.element("settings.pencil.scribbleSensitivity")
        XCTAssertTrue(app.element("settings.pencil.smoothness").waitForExistence(timeout: 10))
        for _ in 0..<6 where !scribble.isHittable || (strip.exists && !strip.isHittable) { app.scrollSettings() }
        XCTAssertTrue(scribble.isHittable, "the Scribble to Erase switch is on screen")
        return scribble
    }

    /// A stop's mark on the strip: the knob is 14 pt wide and the stops share the rest evenly.
    private func mark(_ index: Int, on strip: XCUIElement) -> XCUICoordinate {
        let x = 7 + (strip.frame.width - 14) * CGFloat(index) / CGFloat(stops.count - 1)
        return strip.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: strip.frame.height / 2))
    }

    func testTheStripShowsWithScribbleToEraseAndKeepsEveryStop() throws {
        let app = XCUIApplication()
        launch(app, reset: true)
        let scribble = openScribble(app), strip = app.element("settings.pencil.scribbleSensitivity")
        XCTAssertEqual(scribble.value as? String, "0")
        XCTAssertFalse(strip.exists, "no strip while Scribble to Erase is off")

        scribble.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(strip.waitForExistence(timeout: 5), "turning it on shows the strip under it")
        for _ in 0..<3 where !strip.isHittable { app.scrollSettings() }
        XCTAssertEqual(strip.value as? String, "Standard", "it starts on Standard")
        attach("strip-standard")

        for (index, name) in stops.enumerated() {
            mark(index, on: strip).tap()
            XCTAssertEqual(strip.value as? String, name, "tapping its mark chooses \(name)")
            app.terminate()
            launch(app, reset: false)
            let shown = openScribble(app)
            XCTAssertEqual(shown.value as? String, "1", "Scribble to Erase stays on")
            XCTAssertTrue(strip.waitForExistence(timeout: 5))
            XCTAssertEqual(strip.value as? String, name, "\(name) is kept after a relaunch")
            attach("kept-\(name.lowercased())")
        }

        mark(1, on: strip).tap()
        mark(1, on: strip).press(forDuration: 0.05, thenDragTo: mark(0, on: strip), withVelocity: 300, thenHoldForDuration: 0.1)
        XCTAssertEqual(strip.value as? String, "Stricter", "the knob slides too")
        scribble.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(strip.waitForNonExistence(timeout: 5), "turning Scribble to Erase off hides the strip")
    }
}
