import XCTest

/// The library's bar keeps its actions in reach in every language and at every text size, on a phone's narrow bar most of all.
@MainActor
final class LibraryBarUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// iOS swaps bar actions that don't fit for a button that opens nothing, so the bar has to shorten itself first.
    func testTheBarKeepsItsActionsInLongWordsAndLargeText() {
        XCUIDevice.shared.orientation = .portrait
        let cases: [(language: String, textSize: String?)] = [("en", nil), ("en", "XL"), ("en", "AccessibilityL"), ("fr", nil),
                                                              ("de", "XXXL"), ("es", "AccessibilityL")]
        for (language, textSize) in cases {
            let tag = "\(language)-\(textSize ?? "default")"
            let app = XCUIApplication()
            app.launchArguments = ["-storageRoot", "librarybar", "-resetStorage", "-seedLibrary", "3", "-AppleLanguages", "(\(language))"]
                + (textSize.map { ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\($0)"] } ?? [])
            app.launch()
            let select = app.buttons["library.select"].firstMatch
            XCTAssertTrue(select.waitForExistence(timeout: 30), "\(tag): Select is in the bar")
            XCTAssertFalse(app.buttons["TopOverflowBarButtonItem"].exists, "\(tag): the actions are not left behind a button that opens nothing")
            XCTAssertTrue(select.isHittable, tag)
            attach(app, "bar-\(tag)")

            if language == "en" {
                XCTAssertTrue(app.buttons["New"].firstMatch.isHittable, "\(tag): New is in reach")
                if !app.buttons["library.layout.list"].exists {
                    let sort = app.buttons["Sort"].firstMatch, list = app.buttons["List"].firstMatch
                    sort.tap()
                    XCTAssertTrue(list.waitForExistence(timeout: 5), "\(tag): with no room for the layout in the bar, Sort offers it")
                    attach(app, "bar-\(tag)-sort")
                    list.tap()
                    sleep(1)
                    if !list.exists { sort.tap() }
                    XCTAssertTrue(list.waitForExistence(timeout: 5), tag)
                    XCTAssertTrue(list.isSelected, "\(tag): the library turns into a list")
                    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
                    XCTAssertTrue(list.waitForNonExistence(timeout: 5), tag)
                }
            }

            select.tap()
            let done = app.buttons["library.done"].firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: 5), "\(tag): Select starts a selection")
            XCTAssertFalse(app.buttons["TopOverflowBarButtonItem"].exists, "\(tag): the selection's actions fit too")
            XCTAssertTrue(app.buttons["library.selectAll"].firstMatch.isHittable, tag)
            XCTAssertTrue(done.isHittable, tag)
            attach(app, "bar-\(tag)-selecting")
            done.tap()
            XCTAssertTrue(select.waitForExistence(timeout: 5), "\(tag): Done ends it")
            app.terminate()
        }
    }
}
