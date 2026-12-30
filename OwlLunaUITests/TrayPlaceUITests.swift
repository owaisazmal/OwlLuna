import XCTest

/// The tool tray, held and slid to another edge of the pages: it lands there, works there, and stands there the next time.
@MainActor
final class TrayPlaceUITests: XCTestCase {
    private enum Place: String, CaseIterable { case leading, top, trailing, bottom }

    private var app: XCUIApplication!
    private var tray: XCUIElement { app.element("editor.tools.tray") }
    private var canvas: XCUIElement { app.element("page.canvas.1") }
    private var eraser: XCUIElement { app.buttons["editor.tools.eraser"] }

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func open(_ arguments: String...) {
        app = XCUIApplication()
        app.launchArguments = ["-storageRoot", "place", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput"] + arguments
        app.launch()
        let notebook = app.buttons["notebook.Studio Notes 2"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        XCTAssertTrue(tray.waitForExistence(timeout: 10))
    }

    private func attach(_ name: String, _ screenshot: XCUIScreenshot) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private var strokeCount: Int { Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0 }

    private func waitUntilSelected(_ element: XCUIElement) {
        wait(for: element, until: NSPredicate(format: "isSelected == true"), timeout: 5)
    }

    private func waitUntilTheTrayStands(_ place: Place) {
        let there = NSPredicate { [app, tray] _, _ in
            MainActor.assumeIsolated {
                let frame = tray.frame, window = app!.frame
                return switch place {
                case .leading: frame.height > frame.width && frame.minX < 20
                case .trailing: frame.height > frame.width && frame.maxX > window.maxX - 20
                case .top: frame.width > frame.height && frame.midY < window.height / 4
                case .bottom: frame.width > frame.height && frame.midY > window.height * 3 / 4
                }
            }
        }
        wait(for: [expectation(for: there, evaluatedWith: nil)], timeout: 10)
    }

    /// Holds a tool and takes the tray to an edge by it. The screen is kept as it is just before the finger lifts, and once the tray has landed.
    private func slide(by tool: XCUIElement, to place: Place, picture: String) {
        let end = switch place {
        case .leading: CGVector(dx: 0.12, dy: 0.45)
        case .trailing: CGVector(dx: 0.88, dy: 0.45)
        case .top: CGVector(dx: 0.5, dy: 0.2)
        case .bottom: CGVector(dx: 0.5, dy: 0.88)
        }
        var held: XCUIScreenshot?
        let shot = Timer(timeInterval: 2.6, repeats: false) { _ in MainActor.assumeIsolated { held = XCUIScreen.main.screenshot() } }
        RunLoop.main.add(shot, forMode: .common)
        tool.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.8, thenDragTo: app.coordinate(withNormalizedOffset: end), withVelocity: 600, thenHoldForDuration: 1.6)
        shot.invalidate()
        if let held { attach("\(picture)-held", held) }
        waitUntilTheTrayStands(place)
        attach(picture, app.screenshot())
    }

    /// The first touch outside a card only closes it. No card reaches over the title.
    private func closeCard(with button: XCUIElement) {
        app.buttons["editor.title"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(button.waitForNonExistence(timeout: 5))
    }

    func testTheTrayIsSlidToEveryEdgeAndWorksThere() {
        open("-freshToolPresets")
        waitUntilTheTrayStands(.bottom)
        let black = app.buttons["editor.tools.1"]
        waitUntilSelected(black)

        slide(by: eraser, to: .leading, picture: "light-leading")
        XCTAssertTrue(black.isSelected, "the eraser it was held by isn't taken up")
        app.buttons["editor.tools.2"].tap()
        waitUntilSelected(app.buttons["editor.tools.2"])
        XCTAssertEqual(strokeCount, 0, "nothing was drawn on the way")
        // Written on the page as near to the tray as there is page.
        let window = app.coordinate(withNormalizedOffset: .zero), beside = max(tray.frame.maxX, canvas.frame.minX) + 12
        window.withOffset(CGVector(dx: beside, dy: 500))
            .press(forDuration: 0.05, thenDragTo: window.withOffset(CGVector(dx: beside + 200, dy: 560)), withVelocity: 600, thenHoldForDuration: 0.1)
        wait(for: canvas, until: NSPredicate(format: "value BEGINSWITH '1 '"), timeout: 5)
        waitUntilTheTrayStands(.leading)

        slide(by: app.buttons["editor.tools.3"], to: .top, picture: "light-top")
        XCTAssertFalse(app.buttons["editor.tools.pen.remove"].waitForExistence(timeout: 2), "nor the pen, and its options stay shut")
        XCTAssertTrue(app.buttons["editor.tools.2"].isSelected)
        app.buttons["editor.tools.3"].tap()
        waitUntilSelected(app.buttons["editor.tools.3"])

        slide(by: eraser, to: .trailing, picture: "light-trailing")
        app.buttons["editor.tools.lasso"].tap()
        waitUntilSelected(app.buttons["editor.tools.lasso"])

        slide(by: eraser, to: .bottom, picture: "light-bottom")
        black.tap()
        waitUntilSelected(black)
        XCTAssertEqual(strokeCount, 1)
    }

    func testAHeldPenOpensOnceItIsLetGoAndATappedOneIsTakenUp() {
        open("-freshToolPresets", "-appearance", "dark")
        slide(by: eraser, to: .trailing, picture: "dark-trailing")
        let blue = app.buttons["editor.tools.2"], red = app.buttons["editor.tools.3"], remove = app.buttons["editor.tools.pen.remove"]
        blue.tap()
        waitUntilSelected(blue)
        XCTAssertFalse(remove.waitForExistence(timeout: 2), "a tap only takes it up")

        red.press(forDuration: 0.8)
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "a hold opens its options")
        waitUntilTheTrayStands(.trailing)
        // An iPhone has no room for it beside the tray.
        if UIDevice.current.userInterfaceIdiom == .pad { XCTAssertLessThanOrEqual(remove.frame.maxX, tray.frame.minX, "beside the tray, not over it") }
        attach("dark-trailing-pen", app.screenshot())
        closeCard(with: remove)
        XCTAssertFalse(remove.waitForExistence(timeout: 2), "and once is enough")
        waitUntilSelected(red)
    }

    /// Only a pen has something for a hold to open. The other tools take a slow press as they take a tap.
    func testASlowPressOnAnyOtherToolWorksItAsItLifts() {
        open("-freshToolPresets")
        for place in [Place.bottom, .leading] {
            if place != .bottom { slide(by: eraser, to: place, picture: "slow-\(place.rawValue)") }
            for tool in [eraser, app.buttons["editor.tools.lasso"]] {
                tool.press(forDuration: 0.8)
                waitUntilSelected(tool)
            }
            let add = app.buttons["editor.tools.add"], remove = app.buttons["editor.tools.pen.remove"]
            add.press(forDuration: 0.8)
            XCTAssertTrue(remove.waitForExistence(timeout: 5), "the new pen's options")
            closeCard(with: remove)
            let customise = app.buttons["editor.tools.customise"], choice = app.buttons["editor.tools.place.\(place.rawValue)"]
            customise.press(forDuration: 0.8)
            XCTAssertTrue(choice.waitForExistence(timeout: 5))
            waitUntilSelected(choice)
            closeCard(with: choice)
            waitUntilTheTrayStands(place)
        }
    }

    func testTheTrayStandsWhereItWasLeft() {
        open()
        slide(by: eraser, to: .leading, picture: "left-there")
        app.terminate()
        // The notebook opens again by itself.
        app.launchArguments = ["-storageRoot", "place", "-drawingInput", "anyInput"]
        app.launch()
        XCTAssertTrue(tray.waitForExistence(timeout: 30))
        waitUntilTheTrayStands(.leading)
        app.buttons["editor.tools.2"].tap()
        waitUntilSelected(app.buttons["editor.tools.2"])
    }

    func testCustomiseToolsMovesTheTray() {
        open("-freshToolPresets", "-appearance", "dark")
        for place in Place.allCases {
            app.buttons["editor.tools.customise"].tap()
            let choice = app.buttons["editor.tools.place.\(place.rawValue)"]
            XCTAssertTrue(choice.waitForExistence(timeout: 5))
            XCTAssertFalse(choice.isSelected)
            choice.tap()
            XCTAssertTrue(choice.waitForNonExistence(timeout: 5), "the card goes before the tray does")
            waitUntilTheTrayStands(place)
            app.buttons["editor.tools.customise"].tap()
            XCTAssertTrue(choice.waitForExistence(timeout: 5))
            waitUntilSelected(choice)
            attach("customise-\(place.rawValue)", app.screenshot())
            closeCard(with: choice)
        }
    }
}
