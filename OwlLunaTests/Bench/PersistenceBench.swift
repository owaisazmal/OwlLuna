import XCTest
import PencilKit
@testable import OwlLuna

/// Saving and recovery in process: save and reopen times, and saves cut short at each named point, with the files
/// copied as they stood there and opened as the app would after a kill.
@MainActor
final class PersistenceBench: XCTestCase {
    private typealias Point = SaveInterruption.Point

    func testSaveAndReopenTimes() async throws {
        try BenchReport.skipUnlessOn()
        try await measureSaveAndReopen(label: "small", pages: 10, strokes: 150)
        try await measureSaveAndReopen(label: "heavy", pages: 100, strokes: 500)
    }

    private func measureSaveAndReopen(label: String, pages count: Int, strokes: Int) async throws {
        let root = temporaryRoot(self)
        let id = try await V2StressFixture.write(pages: count, strokes: { _ in strokes }, root: root)
        let package = NotebookPackage(root: root, id: id)
        let edited = Array(Set([0, count / 4, count / 2, 3 * count / 4, count - 1])).sorted()
        var rng = SplitMix64(state: 42)
        var saves: [Double] = [], firstPage: [Double] = [], allPages: [Double] = []
        var failures: [String] = []
        var successes = 0
        var expected: [UUID: String] = [:]
        let rounds = 10
        for round in 0...rounds {
            let start = ContinuousClock.now
            let document = try await NotebookDocument.open(id, root: root)
            let ids = document.pages.map(\.id)
            _ = await document.ink(ids[0])
            let first = SavingBench.milliseconds(since: start)
            var loaded: [UUID: PKDrawing] = [:]
            for pageID in ids { loaded[pageID] = await document.ink(pageID) }
            let all = SavingBench.milliseconds(since: start)
            if round > 0 {
                firstPage.append(first)
                allPages.append(all)
                let wrong = expected.keys.filter { SavingBench.signature(loaded[$0] ?? PKDrawing()) != expected[$0] }
                let damaged = document.damagedPages.count + document.notices.count
                if wrong.isEmpty, damaged == 0, ids.count == count { successes += 1 } else {
                    failures.append("round \(round): \(wrong.count) of \(expected.count) edited pages came back different, \(damaged) notices or damaged pages, \(ids.count) pages")
                }
            }
            guard round < rounds else { break }
            expected = [:]
            for index in edited {
                var drawing = loaded[ids[index]] ?? PKDrawing()
                drawing.strokes += SavingBench.handwriting(20, rng: &rng)
                document.canvasDidChangeInk(ids[index], to: drawing)
                expected[ids[index]] = SavingBench.signature(drawing)
            }
            let saveStart = ContinuousClock.now
            let saved = await document.save()
            saves.append(SavingBench.milliseconds(since: saveStart))
            if !saved { failures.append("round \(round + 1): the save didn't finish") }
        }
        let firstID = try await package.readManifest().manifest.pages[0].id
        let pageBytes = (try? Data(contentsOf: package.inkURL(firstID)))?.count ?? 0
        let conditions = ["pages": "\(count)", "strokesPerPage": "\(strokes)+", "editedPages": "\(edited.count)", "strokesAddedPerPage": "20",
                          "inkBytesPerPage": "\(pageBytes)", "fileCache": "warm, same process"]
        BenchReport.timing(.persistence, "save-\(label)", "Save of \(edited.count) edited pages, \(label) notebook", samples: saves, conditions: conditions)
        BenchReport.timing(.persistence, "reopen-first-page-\(label)", "Reopen until the first page's ink is loaded, \(label) notebook",
                           samples: firstPage, conditions: conditions)
        BenchReport.timing(.persistence, "reopen-all-pages-\(label)", "Reopen until every page's ink is loaded, \(label) notebook",
                           samples: allPages, conditions: conditions)
        BenchReport.check(.persistence, "save-reopen-\(label)", "Saved edits found on reopening, \(label) notebook",
                          successes: successes, attempts: rounds, failures: failures, conditions: conditions)
        XCTAssertEqual(successes, rounds, failures.joined(separator: "; "))
    }

    // MARK: Cut short

    /// What a notebook held at one moment, to compare what comes back with.
    private struct Held {
        var title: String
        var pageIDs: [UUID]
        var ink: [UUID: String]
        var items: [UUID: [PageItem]]

        @MainActor
        init(_ document: NotebookDocument) async {
            title = document.title
            pageIDs = document.pages.map(\.id)
            items = Dictionary(uniqueKeysWithValues: document.pages.map { ($0.id, $0.items) })
            var ink: [UUID: String] = [:]
            for pageID in pageIDs { ink[pageID] = SavingBench.signature(await document.ink(pageID)) }
            self.ink = ink
        }
    }

    private struct Outcome {
        var attempts = 0
        var successes = 0
        var failures: [String] = []
        var inkAdded = 0, inkCleared = 0, newPage = 0, recovered = 0, picture = 0, title = 0
        var notices: Set<String> = []
        var paperDiffers = 0
    }

    /// Copies a package as it stands, dates and all, into a library of its own beside the device id, as a kill leaves it.
    nonisolated private static func copy(_ package: URL, root: StorageRoot, to folder: URL) {
        let fileManager = FileManager.default
        let target = folder.appending(path: "Library", directoryHint: .isDirectory).appending(path: package.lastPathComponent, directoryHint: .isDirectory)
        try? fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fileManager.copyItem(at: package, to: target)
        try? fileManager.copyItem(at: root.url.appending(path: "device-id"), to: folder.appending(path: "device-id"))
        let files = fileManager.enumerator(at: package, includingPropertiesForKeys: [.contentModificationDateKey])?.compactMap { $0 as? URL } ?? []
        for file in files {
            guard let date = file.contentModificationDate else { continue }
            let relative = String(file.path(percentEncoded: false).dropFirst(package.path(percentEncoded: false).count))
            try? fileManager.setAttributes([.modificationDate: date], ofItemAtPath: target.path(percentEncoded: false) + relative)
        }
    }

    func testSavesCutShortAtEachPoint() async throws {
        try BenchReport.skipUnlessOn()
        let attempts = 20
        var outcomes = Dictionary(uniqueKeysWithValues: Point.allCases.map { ($0, Outcome()) })
        for attempt in 0..<attempts {
            var rng = SplitMix64(state: UInt64(attempt + 1) * 7919)
            let root = temporaryRoot(self)
            _ = root.deviceID
            let manifest = NotebookManifest(title: "Interrupted \(attempt)", defaults: SavingBench.paper, pages: (0..<6).map { _ in SavingBench.paper.newPage() })
            try await NotebookPackage(root: root, id: manifest.id).create(manifest)
            let document = try await NotebookDocument.open(manifest.id, root: root)
            for page in document.pages {
                document.canvasDidChangeInk(page.id, to: PKDrawing(strokes: SavingBench.handwriting(Int.random(in: 40...80, using: &rng), rng: &rng)))
            }
            let firstSave = await document.save()
            XCTAssertTrue(firstSave)
            let confirmed = await Held(document)

            let pages = document.pages
            for index in [0, 2, 4] {
                var drawing = await document.ink(pages[index].id)
                drawing.strokes += SavingBench.handwriting(12, rng: &rng)
                document.canvasDidChangeInk(pages[index].id, to: drawing)
            }
            _ = await document.ink(pages[5].id)
            document.canvasDidChangeInk(pages[5].id, to: PKDrawing())
            let added = document.newPageAtEnd()
            document.insertPages([added], at: document.pages.count, ink: [added.id: PKDrawing(strokes: SavingBench.handwriting(30, rng: &rng))])
            let pictureData = SavingBench.picture(width: 400, height: 300, seed: attempt)
            let pictureFile = try await document.package.writeAsset(pictureData, ext: "png")
            document.updatePage(pages[1].id, actionName: "Add Picture") {
                $0.items.append(PageItem(content: .image(file: pictureFile), center: CGPoint(x: 300, y: 400), size: CGSize(width: 320, height: 240)))
            }
            document.rename("Interrupted \(attempt), renamed")

            let cuts = root.url.appending(path: "cuts", directoryHint: .isDirectory)
            SaveInterruption.observe { point, package in
                Self.copy(package, root: root, to: cuts.appending(path: point.rawValue, directoryHint: .isDirectory))
            }
            let secondSave = await document.save()
            SaveInterruption.observe(nil)
            XCTAssertTrue(secondSave)
            let pending = await Held(document)

            for point in Point.allCases {
                let copyRoot = StorageRoot(url: cuts.appending(path: point.rawValue, directoryHint: .isDirectory))
                var outcome = outcomes[point] ?? Outcome()
                outcome.attempts += 1
                let failures = await compare(copyRoot, id: manifest.id, confirmed: confirmed, pending: pending, added: added,
                                             picture: (pages[1].id, pictureFile, pictureData), outcome: &outcome)
                if failures.isEmpty { outcome.successes += 1 } else { outcome.failures.append("attempt \(attempt + 1): " + failures.joined(separator: "; ")) }
                outcomes[point] = outcome
            }
        }
        for point in Point.allCases {
            guard let outcome = outcomes[point] else { continue }
            let n = outcome.attempts
            let conditions = [
                "level": "unit (files copied at the point, opened in the same process)",
                "pending": "ink added on 3 pages, 1 page cleared, a new page with ink, a picture, a new title",
                "inkAddedKept": SavingBench.tally(outcome.inkAdded, of: n * 3), "pageClearedKept": SavingBench.tally(outcome.inkCleared, of: n),
                "newPageKept": SavingBench.tally(outcome.newPage, of: n), "newPageRecoveredAtEnd": SavingBench.tally(outcome.recovered, of: n),
                "recoveredPaperDiffers": SavingBench.tally(outcome.paperDiffers, of: n),
                "pictureKept": SavingBench.tally(outcome.picture, of: n), "titleKept": SavingBench.tally(outcome.title, of: n),
                "notices": outcome.notices.sorted().joined(separator: " | "),
            ]
            BenchReport.check(.persistence, "cut-unit-\(point.rawValue)", "Save cut short at \(point.rawValue), unit level",
                              successes: outcome.successes, attempts: n, failures: outcome.failures, conditions: conditions)
            XCTAssertEqual(outcome.successes, n, "\(point.rawValue): \(outcome.failures.joined(separator: "; "))")
        }
    }

    /// Opens the copy, checks every page is as last saved or as edited, saves and closes it, and opens it once more.
    private func compare(_ root: StorageRoot, id: UUID, confirmed: Held, pending: Held, added: NotebookPage,
                         picture: (page: UUID, file: String, data: Data), outcome: inout Outcome) async -> [String] {
        var failures: [String] = []
        guard let document = try? await NotebookDocument.open(id, root: root) else { return ["the notebook didn't open"] }
        let reopened = await Held(document)
        let ids = reopened.pageIDs
        if Set(ids).count != ids.count { failures.append("a page is listed twice") }
        for pageID in confirmed.pageIDs where !ids.contains(pageID) { failures.append("a saved page is missing") }
        for pageID in ids {
            let ink = reopened.ink[pageID]
            if ink != confirmed.ink[pageID], ink != pending.ink[pageID] {
                failures.append("page \((ids.firstIndex(of: pageID) ?? 0) + 1) holds ink that is neither the last save nor the pending edits")
            }
            let items = reopened.items[pageID] ?? []
            if items != (confirmed.items[pageID] ?? []), items != (pending.items[pageID] ?? []) {
                failures.append("page \((ids.firstIndex(of: pageID) ?? 0) + 1) holds items that are neither the last save nor the pending edits")
            }
        }
        if !document.damagedPages.isEmpty { failures.append("\(document.damagedPages.count) pages couldn't be read") }
        let quarantined = await document.package.quarantinedFiles()
        if !quarantined.isEmpty { failures.append("files set aside: \(quarantined.joined(separator: ", "))") }
        if reopened.title != confirmed.title, reopened.title != pending.title { failures.append("the title is \(reopened.title)") }

        let changed = Array(Set(pending.pageIDs).intersection(confirmed.pageIDs)).filter { pending.ink[$0] != confirmed.ink[$0] }
        for pageID in changed where reopened.ink[pageID] == pending.ink[pageID] {
            if pending.ink[pageID] == SavingBench.signature(PKDrawing()) { outcome.inkCleared += 1 } else { outcome.inkAdded += 1 }
        }
        if ids.contains(added.id) {
            if reopened.ink[added.id] == pending.ink[added.id] { outcome.newPage += 1 }
            if let page = document.pages.first(where: { $0.id == added.id }), page.background != added.background || page.size != added.size { outcome.paperDiffers += 1 }
        }
        if document.notices.contains(where: { $0.kind == .recovered }) { outcome.recovered += 1 }
        if reopened.items[picture.page] == pending.items[picture.page] {
            if (try? Data(contentsOf: document.package.assetURL(picture.file))) == picture.data { outcome.picture += 1 } else { failures.append("the picture is listed but its file is missing or changed") }
        }
        if reopened.title == pending.title { outcome.title += 1 }
        for notice in document.notices { outcome.notices.insert(notice.message) }

        let flushed = await document.flush()
        if !flushed { failures.append("the reopened notebook couldn't save") }
        await document.collectGarbage()
        guard let again = try? await NotebookDocument.open(id, root: root) else { return failures + ["it didn't open a second time"] }
        let second = await Held(again)
        if second.pageIDs != reopened.pageIDs || second.ink != reopened.ink || second.items != reopened.items || second.title != reopened.title {
            failures.append("what came back changed after it was saved and closed")
        }
        if reopened.items[picture.page] == pending.items[picture.page], (try? Data(contentsOf: again.package.assetURL(picture.file))) != picture.data {
            failures.append("the picture's file was removed after closing")
        }
        return failures
    }

    func testRecordingCutShort() async throws {
        try BenchReport.skipUnlessOn()
        let attempts = 8
        var successes = 0, adopted = 0
        var failures: [String] = [], notices: Set<String> = [], errors: [Double] = []
        for attempt in 0..<attempts {
            let root = temporaryRoot(self)
            _ = root.deviceID
            let manifest = NotebookManifest(title: "Lecture \(attempt)", defaults: SavingBench.paper, pages: [SavingBench.paper.newPage(), SavingBench.paper.newPage()])
            try await NotebookPackage(root: root, id: manifest.id).create(manifest)
            let document = try await NotebookDocument.open(manifest.id, root: root)
            var rng = SplitMix64(state: UInt64(attempt + 3))
            document.canvasDidChangeInk(document.pages[0].id, to: PKDrawing(strokes: SavingBench.handwriting(30, rng: &rng)))
            let started = Date.now
            var entry = RecordingEntry(id: UUID(), file: "\(UUID().uuidString).\(RecordingFile.recordingExtension)", createdAt: started, duration: 0)
            entry.startedAt = started
            document.beginRecording(entry)
            let begun = await document.save()
            XCTAssertTrue(begun)
            let seconds = 2 + attempt % 3
            _ = try SavingBench.tone(seconds: seconds, at: document.package.assetURL(entry.file), closed: false)

            let folder = root.url.appending(path: "cut", directoryHint: .isDirectory)
            Self.copy(document.package.url, root: root, to: folder)
            var problems: [String] = []
            let copyRoot = StorageRoot(url: folder)
            if let reopened = try? await NotebookDocument.open(manifest.id, root: copyRoot) {
                if let recording = reopened.manifest.recordings.first(where: { $0.id == entry.id }) {
                    adopted += 1
                    errors.append(abs(recording.duration - Double(seconds)) * 1000)
                    let url = reopened.package.assetURL(recording.file)
                    if RecordingFile.duration(of: url) == nil { problems.append("the kept recording doesn't play") }
                    if abs(recording.duration - Double(seconds)) > 0.3 { problems.append("it runs \(recording.duration) s of \(seconds) s") }
                } else {
                    problems.append("the recording wasn't brought back")
                }
                if !reopened.manifest.unfinishedRecordings.isEmpty { problems.append("it is still listed as unfinished") }
                if SavingBench.signature(await reopened.ink(reopened.pages[0].id)) != SavingBench.signature(await document.ink(document.pages[0].id)) {
                    problems.append("the ink saved with it changed")
                }
                for notice in reopened.notices { notices.insert(notice.message) }
                if !(await reopened.flush()) { problems.append("the recovered notebook couldn't save") }
            } else {
                problems.append("the notebook didn't open")
            }
            if problems.isEmpty { successes += 1 } else { failures.append("attempt \(attempt + 1): " + problems.joined(separator: "; ")) }
        }
        let conditions = ["level": "unit (sound file copied while still open, opened in the same process)", "seconds": "2 to 4",
                          "adopted": SavingBench.tally(adopted, of: attempts), "notices": notices.sorted().joined(separator: " | ")]
        BenchReport.check(.persistence, "cut-unit-recording", "Recording cut off before Stop, then reopened",
                          successes: successes, attempts: attempts, failures: failures, conditions: conditions)
        BenchReport.value(.persistence, "cut-unit-recording-length-error", "Recovered recording length against what was written",
                          unit: "ms", samples: errors, conditions: conditions)
        XCTAssertEqual(successes, attempts, failures.joined(separator: "; "))
    }
}
