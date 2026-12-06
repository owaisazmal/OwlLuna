import XCTest

/// Saves killed part way, as iPadOS ends an app: ink is drawn and saved, more is drawn, the app goes to the background
/// and its save is killed with SIGKILL at a named point (`-benchKillSave`). The app is launched again and the notebook
/// compared with the last confirmed save and with the edits that were pending. The points are split over two classes
/// to keep each under ten minutes. The relaunch is timed by the app, from the process's start.
@MainActor
final class SaveInterruptionBench: XCTestCase {
    func testKilledBeforeInk() throws { try SaveKill.measure(at: "before-ink", area: BenchReport.Area.persistence, in: self) }
    func testKilledAfterFirstInkFile() throws { try SaveKill.measure(at: "after-first-ink", area: BenchReport.Area.persistence, in: self) }
    func testKilledBeforeManifest() throws { try SaveKill.measure(at: "before-manifest", area: BenchReport.Area.persistence, in: self) }
}

@MainActor
final class SaveInterruptionLateBench: XCTestCase {
    func testKilledAfterManifestBackup() throws { try SaveKill.measure(at: "after-manifest-backup", area: BenchReport.Area.persistence, in: self) }
    func testKilledAfterManifest() throws { try SaveKill.measure(at: "after-manifest", area: BenchReport.Area.persistence, in: self) }
}

@MainActor
private enum SaveKill {
    static let root = "benchSaving"

    static var attempts: Int {
        ProcessInfo.processInfo.environment["OWLLUNA_BENCH_SAVE_ATTEMPTS"].flatMap(Int.init) ?? 2
    }

    struct Tally {
        var successes = 0
        var failures: [String] = []
        var inkKept = 0, newPageKept = 0, recovered = 0
        var seen: Set<String> = []
        var relaunchMs: [Double] = []
        var restored = 0
    }

    static func measure(at point: String, area: BenchReport.Area, in testCase: XCTestCase) throws {
        try BenchReport.skipUnlessOn()
        testCase.continueAfterFailure = true
        var tally = Tally()
        for attempt in 1...attempts {
            let problems = run(point: point, attempt: attempt, tally: &tally, in: testCase)
            if problems.isEmpty { tally.successes += 1 } else { tally.failures.append("attempt \(attempt): " + problems.joined(separator: "; ")) }
        }
        let conditions = [
            "level": "ui (SIGKILL in the background save, app launched again)",
            "confirmed": "one stroke on pages 1 and 2 of 3, saved on going to the background",
            "pending": "a second stroke on pages 1 and 2, a new page 4 with a stroke",
            "pendingInkKept": "\(tally.inkKept)/\(attempts * 2)", "newPageKept": "\(tally.newPageKept)/\(attempts)",
            "recoveryMessageShown": "\(tally.recovered)/\(attempts)",
            "userSaw": tally.seen.isEmpty ? "no message" : tally.seen.sorted().joined(separator: " | "),
        ]
        BenchReport.check(area, "kill-\(point)", "Save killed at \(point), then launched again",
                          successes: tally.successes, attempts: attempts, failures: tally.failures, conditions: conditions)
        BenchReport.timing(area, "kill-\(point)-relaunch", "Process start after the kill until the notebook's pages are loaded",
                           samples: tally.relaunchMs,
                           conditions: ["level": "ui", "point": point, "timer": "in the app", "start": "the kernel's start time of the launched process",
                                        "stop": "every page of the notebook is loaded", "counted": "launches where the app opened the notebook it had open itself",
                                        "openedByApp": "\(tally.restored)/\(attempts)"])
        XCTAssertEqual(tally.successes, attempts, tally.failures.joined(separator: "; "))
    }

    static func run(point: String, attempt: Int, tally: inout Tally, in testCase: XCTestCase) -> [String] {
        let app = XCUIApplication()
        defer { app.terminate() }
        SavingUI.launch(app, root: root, fresh: true, extra: ["-benchHoldSaves", "-benchKillSave", point, "-benchKillOnSave", "2"])
        guard SavingUI.openNotebook(app) != nil else { return ["the notebook didn't open"] }
        guard SavingUI.waitForReport(app, timeout: 20, { $0.opens >= 1 && $0.ids.count == 3 }) != nil else { return ["no save report"] }

        SavingUI.draw(on: 1, row: 0, in: app)
        SavingUI.go(to: 2, of: 3, in: app)
        SavingUI.draw(on: 2, row: 0, in: app)
        guard SavingUI.waitForReport(app, { $0.strokes == [1, 1, 0] }) != nil else {
            return ["the first strokes didn't reach the notebook: \(SavingUI.report(app)?.strokes ?? [])"]
        }
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        guard let confirmed = SavingUI.waitForReport(app, timeout: 20, { $0.saves >= 1 && !$0.unsaved && $0.strokes == [1, 1, 0] }) else {
            return ["the first save wasn't confirmed: \(String(describing: SavingUI.report(app)))"]
        }

        SavingUI.draw(on: 2, row: 3, in: app)
        SavingUI.go(to: 1, of: 3, in: app)
        SavingUI.draw(on: 1, row: 3, in: app)
        SavingUI.addPageAtEnd(in: app, making: 4)
        SavingUI.draw(on: 4, row: 3, in: app)
        guard let pending = SavingUI.waitForReport(app, { $0.strokes == [2, 2, 0, 1] && $0.unsaved && $0.saves == confirmed.saves }) else {
            return ["the pending strokes didn't reach the notebook: \(SavingUI.report(app)?.strokes ?? [])"]
        }
        XCUIDevice.shared.press(.home)
        guard SavingUI.waitUntilGone(app, timeout: 20) else {
            return ["the app wasn't killed at \(point) (state \(app.state.rawValue), \(pending.inkSaves) saves with ink before)"]
        }

        SavingUI.launch(app, root: root, fresh: false)
        guard let opening = SavingUI.openNotebook(app) else { return ["the notebook didn't open after the kill"] }
        guard let reopened = SavingUI.waitForReport(app, timeout: 30, { $0.opens >= 1 }) else { return ["no save report after the kill"] }
        if opening == .restored {
            tally.restored += 1
            if let ms = reopened.launchToLoadedMs { tally.relaunchMs.append(ms) }
        }
        sleep(1)
        SavingUI.keep(app, "bench-saving-\(point)-\(attempt)", in: testCase)
        for notice in reopened.notices { tally.seen.insert(notice) }
        if app.alerts.firstMatch.exists { tally.seen.insert("alert: \(app.alerts.firstMatch.label)") }

        var problems: [String] = []
        if Set(reopened.ids).count != reopened.ids.count { problems.append("a page is listed twice") }
        for id in confirmed.ids where !reopened.ids.contains(id) { problems.append("a saved page is missing") }
        for (index, id) in reopened.ids.enumerated() {
            let ink = reopened.signatures[index]
            if ink != confirmed.signature(of: id), ink != pending.signature(of: id) {
                problems.append("page \(index + 1) has \(reopened.strokes[index]) strokes, neither the last save nor the pending edits")
            }
            if reopened.unique[index] != reopened.strokes[index] { problems.append("page \(index + 1) has a stroke twice") }
        }
        if reopened.damaged > 0 { problems.append("\(reopened.damaged) pages couldn't be read") }
        if !reopened.quarantined.isEmpty { problems.append("files set aside: \(reopened.quarantined.joined(separator: ", "))") }
        for id in confirmed.ids.prefix(2) where reopened.signature(of: id) == pending.signature(of: id) { tally.inkKept += 1 }
        if let added = pending.ids.last, reopened.ids.contains(added) {
            if reopened.signature(of: added) == pending.signature(of: added) { tally.newPageKept += 1 }
        }
        if reopened.notices.contains(where: { $0.hasPrefix("Recovered") }) { tally.recovered += 1 }
        return problems
    }
}
