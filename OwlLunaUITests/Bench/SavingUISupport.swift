import XCTest

/// Drives the editor for the saving benchmarks and reads the Debug save report the app shows them (`-benchSaveReport`),
/// which also holds the times the app measures itself.
@MainActor
enum SavingUI {
    /// The seeded notebook of three ruled Letter pages.
    static let notebook = "Physics II 3"

    struct Report {
        var opens = 0, saves = 0, inkSaves = 0
        var unsaved = false
        var ids: [String] = [], strokes: [Int] = [], unique: [Int] = [], signatures: [String] = []
        var damaged = 0
        var notices: [String] = [], quarantined: [String] = []
        var lastSaveMs: Double?
        /// The app's own times: a notebook opened until its first page's ink is on screen, Back until the editor has gone,
        /// process start until every page is loaded. `inks` and `closes` count the first two.
        var openToInkMs: Double?, backToGoneMs: Double?, launchToLoadedMs: Double?
        var inks = 0, closes = 0

        init?(_ text: String) {
            guard let object = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
                  let pages = object["pages"] as? [[String: Any]] else { return nil }
            opens = object["opens"] as? Int ?? 0
            saves = object["saves"] as? Int ?? 0
            inkSaves = object["inkSaves"] as? Int ?? 0
            unsaved = object["unsaved"] as? Bool ?? false
            ids = pages.map { $0["id"] as? String ?? "" }
            strokes = pages.map { $0["strokes"] as? Int ?? 0 }
            unique = pages.map { $0["unique"] as? Int ?? 0 }
            signatures = pages.map { $0["sig"] as? String ?? "" }
            damaged = pages.filter { $0["damaged"] as? Bool == true }.count
            notices = object["notices"] as? [String] ?? []
            quarantined = object["quarantined"] as? [String] ?? []
            lastSaveMs = object["lastSaveMs"] as? Double
            openToInkMs = object["openToInkMs"] as? Double
            backToGoneMs = object["backToGoneMs"] as? Double
            launchToLoadedMs = object["launchToLoadedMs"] as? Double
            inks = object["inks"] as? Int ?? 0
            closes = object["closes"] as? Int ?? 0
        }

        func signature(of id: String) -> String? { ids.firstIndex(of: id).map { signatures[$0] } }
    }

    static func launch(_ app: XCUIApplication, root: String, fresh: Bool, extra: [String] = []) {
        var arguments = ["-storageRoot", root, "-drawingInput", "anyInput", "-benchSaveReport"]
        if fresh { arguments += ["-resetStorage", "-seedLibrary", "3"] }
        app.launchArguments = arguments + extra
        app.launch()
    }

    static func report(_ app: XCUIApplication) -> Report? {
        let element = app.element("bench.saveReport")
        guard element.exists, let text = element.value as? String else { return nil }
        return Report(text)
    }

    static func waitForReport(_ app: XCUIApplication, timeout: TimeInterval = 15, _ condition: (Report) -> Bool) -> Report? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if let report = report(app), condition(report) { return report }
            usleep(300_000)
        } while Date() < deadline
        return nil
    }

    /// How the notebook came to be open.
    enum Opening { case tapped, restored }

    /// Opens the notebook from the library, or finds it already open where the app left off.
    static func openNotebook(_ app: XCUIApplication) -> Opening? {
        let ribbon = app.buttons["editor.ribbon"], button = app.buttons["notebook.\(notebook)"]
        let deadline = Date().addingTimeInterval(40)
        while Date() < deadline {
            if ribbon.exists { return .restored }
            if button.exists, button.isHittable {
                if ribbon.waitForExistence(timeout: 2) { return .restored }
                button.tap()
                return ribbon.waitForExistence(timeout: 20) ? .tapped : nil
            }
            // Before 14:00 the seed puts this notebook under Yesterday, a row a landscape screen doesn't reach.
            if button.exists, button.frame.midY > app.frame.maxY {
                if ribbon.waitForExistence(timeout: 2) { return .restored }
                app.swipeUp()
            }
            usleep(250_000)
        }
        return nil
    }

    static func go(to page: Int, of count: Int, in app: XCUIApplication) {
        let ribbon = app.buttons["editor.ribbon"]
        guard ribbon.label != "Page \(page) of \(count)" else { return }
        ribbon.tap()
        let field = app.element("navigator.goto")
        XCTAssertTrue(field.waitForExistence(timeout: 10), "the page navigator")
        field.tap()
        field.typeText("\(page)\n")
        let label = NSPredicate(format: "label == %@", "Page \(page) of \(count)")
        if XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: label, object: ribbon)], timeout: 5) != .completed {
            let go = app.buttons["navigator.go"].firstMatch
            if go.exists { go.tap() }
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: label, object: ribbon)], timeout: 10), .completed,
                       "turned to page \(page): \(ribbon.label)")
    }

    static func addPageAtEnd(in app: XCUIApplication, making count: Int) {
        app.buttons["Add"].firstMatch.tap()
        let add = app.buttons["Page at End"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let ribbon = app.buttons["editor.ribbon"]
        let turned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Page \(count) of \(count)"), object: ribbon)
        XCTAssertEqual(XCTWaiter.wait(for: [turned], timeout: 10), .completed, "added page \(count): \(ribbon.label)")
    }

    /// One straight finger stroke across the part of the page on screen, `row` eighths of the way down it.
    static func draw(on page: Int, row: Int, in app: XCUIApplication) {
        let canvas = app.element("page.canvas.\(page)")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "page \(page)")
        canvas.waitUntilStill(timeout: 1.5)
        let screen = app.windows.firstMatch.frame
        let visible = canvas.frame.intersection(screen)
        let top = max(visible.minY + 40, screen.minY + 170), bottom = min(visible.maxY - 40, screen.maxY - 170)
        let y = top + (bottom - top) * CGFloat(row + 1) / 8
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: visible.minX + visible.width * 0.2, dy: y))
            .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: visible.minX + visible.width * 0.7, dy: y + 24)),
                   withVelocity: 600, thenHoldForDuration: 0)
    }

    static func waitUntilGone(_ app: XCUIApplication, timeout: TimeInterval) -> Bool {
        app.wait(for: .notRunning, timeout: timeout)
    }

    /// Keeps a screenshot in the result bundle, and as a PNG in `OWLLUNA_BENCH_SHOTS` when that names a folder.
    static func keep(_ app: XCUIApplication, _ name: String, in testCase: XCTestCase) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        testCase.add(attachment)
        if let folder = ProcessInfo.processInfo.environment["OWLLUNA_BENCH_SHOTS"], !folder.isEmpty {
            let url = URL(filePath: folder, directoryHint: .isDirectory)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try? shot.pngRepresentation.write(to: url.appending(path: "\(name).png"))
        }
    }
}
