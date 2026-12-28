import XCTest

@MainActor
extension XCUIApplication {
    /// The element carrying an accessibility identifier, whatever kind of element it is.
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// The library's search field, emptied and ready for typing.
    @discardableResult
    func openLibrarySearch() -> XCUIElement {
        let field = element("library.search")
        XCTAssertTrue(field.waitForExistence(timeout: 5), "library search")
        field.tap()
        let clear = buttons["library.search.clear"]
        if clear.exists { clear.tap() }
        return field
    }

    /// The first photo in the photo picker, which can take a while to fill on a simulator that has just started.
    func firstPhotoInPicker() throws -> XCUIElement {
        // The pens in the tool tray are images in a scroll view too: the picker's are the ones called photos.
        let photo = scrollViews.images.matching(NSPredicate(format: "label CONTAINS[c] %@", "photo")).firstMatch
        let shown = try XCTUnwrap(photo.waitForExistence(timeout: 120) ? photo : nil,
                                  "the picker shows no photo; add one to an empty simulator with `xcrun simctl addmedia`")
        // While it fills it lays its photos out again, and for a moment there are none.
        var frame: CGRect?
        for _ in 0..<20 {
            let last = frame
            frame = (try? shown.snapshot())?.frame
            if let frame, frame == last { break }
            usleep(500_000)
        }
        return shown
    }

    /// Scrolls Settings on with a flick at its edge. A swipe from the middle can start on the Line Smoothness slip, where a finger that draws writes and the page stays put.
    func scrollSettings() {
        let page = scrollViews.containing(.any, identifier: "settings.pencil.smoothness").firstMatch
        guard page.exists else { return swipeUp() }
        page.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.75))
            .press(forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.25)), withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Opens the editor's More menu and taps `row`, opening the card that holds it first.
    func chooseFromMore(_ row: String, in card: String) {
        buttons["More"].firstMatch.tap()
        let opener = buttons[card].firstMatch
        XCTAssertTrue(opener.waitForExistence(timeout: 5), card)
        opener.tap()
        let button = buttons[row].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), row)
        button.tap()
    }
}

@MainActor
extension XCUIElement {
    /// Typed text reaches the simulator as a hardware keyboard's: the on-screen keyboard hides and comes back, and the sheet moves down and up with it.
    func waitUntilStill(timeout: TimeInterval = 10) {
        let deadline = Date().addingTimeInterval(timeout)
        var frame = self.frame
        var unmoved = 0
        while unmoved < 3, Date() < deadline {
            usleep(500_000)
            let now = self.frame
            unmoved = now == frame ? unmoved + 1 : 0
            frame = now
        }
    }

    /// For a button on a sheet or an alert after typing: the keyboard comes back about a second after the last letter, and a tap at that moment is lost.
    func tapWhenStill() {
        waitUntilStill()
        tap()
    }
}

@MainActor
extension XCTestCase {
    /// Waits until `element` satisfies `predicate`. On a slow runner one look can outlast the whole wait, which then gives up without an answer, so there is one more look at the end.
    func wait(for element: XCUIElement, until predicate: NSPredicate, timeout: TimeInterval = 10, _ message: String = "",
              file: StaticString = #filePath, line: UInt = #line) {
        if XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout) == .completed { return }
        let start = message.isEmpty ? "" : message + ": "
        guard element.exists else { return XCTFail("\(start)\(element) isn't there, waited for \(predicate)", file: file, line: line) }
        if predicate.evaluate(with: element) { return }
        XCTFail("\(start)waited for \(predicate), found '\(element.label)', '\(element.value as? String ?? "")'", file: file, line: line)
    }
}

/// The app as every UI test starts it. `xcodebuild` has it copy its whole log to a terminal, and it stands still whenever that isn't read fast enough: on a slow runner queries timed out.
@MainActor
final class XCUIApplication: XCUIAutomation.XCUIApplication {
    override func launch() {
        // The benchmarks keep the copy, to compare with their earlier runs.
        if !BenchReport.isOn { launchEnvironment["OS_ACTIVITY_DT_MODE"] = "NO" }
        super.launch()
    }
}
