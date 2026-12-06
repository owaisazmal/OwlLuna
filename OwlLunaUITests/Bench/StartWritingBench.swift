import XCTest

/// Time to start writing after a cold launch into a notebook and after a return, timed inside the app by `-benchProbes`.
@MainActor
final class StartWritingBench: XCTestCase {
    private let runs = 5

    /// The app's own time from `didFinishLaunching` to ready for ink, in steps that follow one another: id, what the step covers, the marks it runs between.
    private static let phases: [(id: String, covers: String, from: String, to: String)] = [
        ("scene", "the window and root view are built and the app's models are made", "didFinishLaunching", "rootTask"),
        ("library-scan", "the library index is brought up to date with the notebooks on disk", "rootTask", "libraryScanned"),
        ("library-load", "the journal, smart shelves, writing activity and flashcards are loaded", "libraryScanned", "startDone"),
        ("reopen", "the last open notebook is found and its editor is asked for", "startDone", "editorOpened"),
        ("editor-present", "the editor is put on screen", "editorOpened", "documentOpening"),
        ("document-open", "the notebook's manifest is read", "documentOpening", "documentOpened"),
        ("page-ink", "the editor and page stack are built and page 1's ink file is read", "documentOpened", "inkLoaded"),
        ("ink-drawn", "page 1's ink is drawn on screen", "inkLoaded", "editorReady"),
    ]

    override func setUpWithError() throws {
        try BenchReport.skipUnlessOn()
        continueAfterFailure = false
    }

    func testSmallNotebook() throws {
        try measure(seed: "-seedSmall", title: "Small", name: "small", fixture: "3 pages of 50 strokes")
    }

    func testHeavyNotebook() throws {
        try measure(seed: "-seedHeavy", title: "Heavy", name: "heavy", fixture: "100 pages of 500 strokes, 1,000 on page 1")
    }

    private func measure(seed: String, title: String, name: String, fixture: String) throws {
        let root = "bench-start-\(name)"
        let app = XCUIApplication()
        app.launchArguments = ["-storageRoot", root, "-resetStorage", seed, "-drawingInput", "anyInput"]
        app.launch()
        let notebook = app.buttons["notebook.\(title)"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 180), "the seeded notebook is in the library")
        notebook.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.canvas.1"].waitForExistence(timeout: 60))
        sleep(2)
        XCUIDevice.shared.press(.home)
        sleep(1)
        app.terminate()

        var cold: [[String: Any]] = [], back: [[String: Any]] = []
        for run in 0..<runs {
            sleep(2)
            app.launchArguments = ["-storageRoot", root, "-drawingInput", "anyInput", "-benchProbes"]
            app.launch()
            cold.append(try writeAndRead(app, kind: "cold", at: 0.3 + Double(run) * 0.04))
            XCUIDevice.shared.press(.home)
            sleep(2)
            app.activate()
            back.append(try writeAndRead(app, kind: "return", at: 0.32 + Double(run) * 0.04))
            XCUIDevice.shared.press(.home)
            sleep(1)
            app.terminate()
        }

        var conditions: [String: String] = ["notebook": fixture, "runs": "\(runs)", "input": "finger, -drawingInput anyInput",
                                            "stroke": "one XCUITest drag on page 1"]
        conditions["cold launch"] = "terminated from the background, launched again; the notebook reopens by itself"
        conditions["return"] = "Home Screen for 2 s, then back to the app"
        let save = { (records: [[String: Any]]) in records.compactMap { r in self.ms(r, "retained").flatMap { a in self.ms(r, "strokeEnd").map { a - $0 } } } }
        let total = { (records: [[String: Any]], ready: String) in
            records.compactMap { r in self.ms(r, ready).flatMap { a in self.ms(r, "retained").flatMap { b in self.ms(r, "strokeEnd").map { a + b - $0 } } } }
        }
        BenchReport.timing(.startWriting, "cold-to-app-code-\(name)", "Cold launch: process start to the app delegate's didFinishLaunching, the part before the app's own code runs",
                           samples: cold.compactMap { ms($0, "didFinishLaunching") }, conditions: conditions)
        BenchReport.timing(.startWriting, "cold-first-frame-\(name)", "Cold launch: process start to the first frame of the library or editor",
                           samples: cold.compactMap { ms($0, "firstFrame") }, conditions: conditions)
        BenchReport.timing(.startWriting, "cold-ready-\(name)", "Cold launch: process start to the reopened page's ink on screen, ready to write on",
                           samples: cold.compactMap { ms($0, "editorReady") }, conditions: conditions)
        let sinceApp = { (records: [[String: Any]], to: String) in
            records.compactMap { r in self.ms(r, to).flatMap { a in self.ms(r, "didFinishLaunching").map { a - $0 } } }
        }
        BenchReport.timing(.startWriting, "cold-app-first-frame-\(name)", "Cold launch: the app's own code starting to the first frame of the library or editor, leaving out the time before it",
                           samples: sinceApp(cold, "firstFrame"), conditions: conditions)
        BenchReport.timing(.startWriting, "cold-app-ready-\(name)", "Cold launch: the app's own code starting to the reopened page's ink on screen, leaving out the time before it",
                           samples: sinceApp(cold, "editorReady"), conditions: conditions)
        for phase in Self.phases {
            let samples = cold.compactMap { r in self.ms(r, phase.to).flatMap { b in self.ms(r, phase.from).map { b - $0 } } }
            BenchReport.timing(.startWriting, "cold-phase-\(phase.id)-\(name)", "Cold launch, within the app's own time: \(phase.covers)",
                               samples: samples, conditions: conditions)
        }
        BenchReport.timing(.startWriting, "cold-save-\(name)", "Cold launch: the first stroke's end to the stroke in the page's ink file on disk",
                           samples: save(cold), conditions: conditions)
        BenchReport.timing(.startWriting, "cold-total-\(name)", "Cold launch: ready to write plus stroke end to saved, leaving out the wait for the touch and the drag",
                           samples: total(cold, "editorReady"), conditions: conditions)
        BenchReport.timing(.startWriting, "return-first-frame-\(name)", "Return to the app: the move to the foreground to the first frame, already able to take ink",
                           samples: back.compactMap { ms($0, "firstFrame") }, conditions: conditions)
        BenchReport.timing(.startWriting, "return-save-\(name)", "Return to the app: the first stroke's end to the stroke in the page's ink file on disk",
                           samples: save(back), conditions: conditions)
        BenchReport.timing(.startWriting, "return-total-\(name)", "Return to the app: first frame plus stroke end to saved",
                           samples: total(back, "firstFrame"), conditions: conditions)
        for (kind, records) in [("cold", cold), ("return", back)] {
            let failures = records.enumerated().compactMap { index, record in
                record["retained"] as? Bool == true ? nil : "Run \(index + 1): the stroke was not in the saved ink within 20 s (\(record))."
            }
            BenchReport.check(.startWriting, "\(kind)-retained-\(name)", "The first stroke after a \(kind == "cold" ? "cold launch" : "return") is in the page's saved ink",
                              successes: records.count - failures.count, attempts: records.count, failures: failures, conditions: conditions)
        }
    }

    /// Draws one stroke on page 1 and waits for the app's record of it, which comes once the stroke is on disk or 20 s have passed.
    private func writeAndRead(_ app: XCUIApplication, kind: String, at y: Double) throws -> [String: Any] {
        let canvas = app.descendants(matching: .any)["page.canvas.1"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 60), "the notebook is open at page 1")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: y))
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: y + 0.01)),
                   withVelocity: 600, thenHoldForDuration: 0.02)
        let phases = app.staticTexts["bench.startWriting.phases"]
        let done = NSPredicate(format: "label CONTAINS %@", "\"kind\":\"\(kind)\"")
        wait(for: [expectation(for: done, evaluatedWith: phases)], timeout: 40)
        let data = try XCTUnwrap(phases.label.data(using: .utf8))
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        print("start-writing \(kind): \(phases.label)")
        return record
    }

    private func ms(_ record: [String: Any], _ phase: String) -> Double? {
        (record[phase + "Ms"] as? NSNumber)?.doubleValue
    }
}
