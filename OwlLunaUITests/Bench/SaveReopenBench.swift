import XCTest

/// Ink drawn on three pages is saved as the notebook closes, then the notebook is opened again in the same launch
/// and after the app is quit and launched again. Edits wait for the close (`-benchHoldSaves`), so the close saves all three.
@MainActor
final class SaveReopenBench: XCTestCase {
    private let root = "benchReopen"

    func testSaveCloseAndReopen() throws {
        try BenchReport.skipUnlessOn()
        let rounds = 3
        var close: [Double] = [], save: [Double] = [], warm: [Double] = [], cold: [Double] = []
        var successes = 0
        var failures: [String] = []
        for round in 1...rounds {
            let app = XCUIApplication()
            var problems: [String] = []
            defer { app.terminate() }
            SavingUI.launch(app, root: root, fresh: true, extra: ["-benchHoldSaves"])
            guard SavingUI.openNotebook(app) else { failures.append("round \(round): the notebook didn't open"); continue }
            SavingUI.draw(on: 1, row: 1, in: app)
            SavingUI.go(to: 2, of: 3, in: app)
            SavingUI.draw(on: 2, row: 1, in: app)
            SavingUI.go(to: 3, of: 3, in: app)
            SavingUI.draw(on: 3, row: 1, in: app)
            guard let drawn = SavingUI.waitForReport(app, { $0.strokes == [1, 1, 1] && $0.unsaved }) else {
                failures.append("round \(round): the strokes didn't reach the notebook")
                continue
            }

            let ribbon = app.buttons["editor.ribbon"]
            var start = Date()
            app.buttons["editor.back"].tap()
            if ribbon.waitForNonExistence(timeout: 20) { close.append(SavingUI.milliseconds(since: start)) } else { problems.append("the editor didn't close") }
            if let saved = SavingUI.waitForReport(app, { $0.saves >= 1 && !$0.unsaved }), let ms = saved.lastSaveMs { save.append(ms) } else { problems.append("the close didn't save") }

            let notebook = app.buttons["notebook.\(SavingUI.notebook)"], canvas = app.element("page.canvas.1")
            start = Date()
            notebook.tap()
            if canvas.waitForExistence(timeout: 20) { warm.append(SavingUI.milliseconds(since: start)) }
            let again = SavingUI.waitForReport(app, timeout: 20) { $0.opens >= 2 }
            if again?.signatures != drawn.signatures { problems.append("reopened in the same launch: \(again?.strokes ?? [])") }
            app.buttons["editor.back"].tap()
            _ = ribbon.waitForNonExistence(timeout: 20)

            app.terminate()
            SavingUI.launch(app, root: root, fresh: false)
            XCTAssertTrue(notebook.waitForExistence(timeout: 30))
            notebook.waitUntilStill(timeout: 4)
            start = Date()
            notebook.tap()
            if canvas.waitForExistence(timeout: 20) { cold.append(SavingUI.milliseconds(since: start)) }
            let relaunched = SavingUI.waitForReport(app, timeout: 20) { $0.opens >= 1 }
            if relaunched?.signatures != drawn.signatures { problems.append("reopened after a relaunch: \(relaunched?.strokes ?? [])") }
            if let relaunched, !relaunched.notices.isEmpty { problems.append("showed: \(relaunched.notices.joined(separator: " "))") }
            if round == 1 { SavingUI.keep(app, "bench-saving-reopened", in: self) }
            if problems.isEmpty { successes += 1 } else { failures.append("round \(round): " + problems.joined(separator: "; ")) }
        }
        let conditions = ["level": "ui, XCUITest polling", "notebook": "3 ruled Letter pages, one stroke on each"]
        BenchReport.timing(.persistence, "ui-close", "Back tapped until the editor has gone, saving 3 edited pages", samples: close, conditions: conditions)
        BenchReport.timing(.persistence, "ui-save", "The close's save, timed in the app", samples: save, conditions: conditions)
        BenchReport.timing(.persistence, "ui-reopen-warm", "Notebook tapped until its first page shows, same launch", samples: warm, conditions: conditions)
        BenchReport.timing(.persistence, "ui-reopen-cold", "Notebook tapped until its first page shows, after a relaunch", samples: cold, conditions: conditions)
        BenchReport.check(.persistence, "ui-save-reopen", "Ink saved on closing is there on reopening, in the same launch and after a relaunch",
                          successes: successes, attempts: rounds, failures: failures, conditions: conditions)
        XCTAssertEqual(successes, rounds, failures.joined(separator: "; "))
    }
}
