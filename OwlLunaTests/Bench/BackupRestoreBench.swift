import XCTest
import SwiftData
import PencilKit
import PDFKit
import AVFoundation
@testable import OwlLuna

/// A known library backed up with the app's own backup and restored into an empty storage root, as on a new install,
/// then compared file by file and opened.
@MainActor
final class BackupRestoreBench: XCTestCase {
    private var containers: [ModelContainer] = []

    private func makeStore() throws -> LibraryStore {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        containers.append(container)
        let suite = "owlluna-bench-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        return LibraryStore(root: temporaryRoot(self), context: container.mainContext, defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
    }

    private struct Library {
        var ids: [UUID] = []
        var transcripts: [UUID: Transcript] = [:]
        var folder: UUID?
        var folders = 1
    }

    /// A lecture notebook with ink, two pictures, a recording and its transcript; a PDF textbook with notes on it;
    /// and a 100-page notebook of dense handwriting.
    private func makeLibrary(in store: LibraryStore) async throws -> Library {
        var library = Library()
        var rng = SplitMix64(state: 63)
        let biology = try XCTUnwrap(store.createFolder(name: "Biology", cloth: .jade))
        library.folder = biology.id

        var pages = (0..<24).map { _ in SavingBench.paper.newPage() }
        pages = Array(pages.suffix(4) + pages.prefix(20))
        var lecture = NotebookManifest(title: "Biology Lecture", defaults: SavingBench.paper, pages: pages)
        lecture.library.folderID = biology.id
        let package = NotebookPackage(root: store.root, id: lecture.id)
        try await package.create(lecture)
        for (index, page) in [(1, 0), (6, 1)] {
            let file = try await package.writeAsset(SavingBench.picture(seed: page), ext: "png")
            lecture.pages[index].items = [PageItem(content: .image(file: file), center: CGPoint(x: 306, y: 300), size: CGSize(width: 400, height: 300))]
        }
        let audio = "\(UUID().uuidString).m4a"
        _ = try SavingBench.tone(seconds: 60, at: package.assetURL(audio))
        let duration = try XCTUnwrap(RecordingFile.duration(of: package.assetURL(audio)))
        var recording = RecordingEntry(id: UUID(), file: audio, createdAt: .now, duration: duration)
        recording.startedAt = Date.now.addingTimeInterval(-duration)
        recording.inkedPages = Array(lecture.pages.prefix(3).map(\.id))
        let words = "The membrane decides what goes in and out of the cell".split(separator: " ")
        let transcript = Transcript(locale: "en_GB", words: words.enumerated().map { Transcript.Word(text: String($1), start: Double($0) * 0.6, duration: 0.5) })
        recording.transcriptFile = try await package.writeTranscript(transcript, recordingID: recording.id)
        library.transcripts[recording.id] = transcript
        lecture.recordings = [recording]
        var ink: [UUID: PKDrawing] = [:]
        for page in lecture.pages { ink[page.id] = PKDrawing(strokes: SavingBench.handwriting(Int.random(in: 120...250, using: &rng), rng: &rng)) }
        let saved = try await package.write(SaveSnapshot(manifest: lecture, ink: ink))
        for page in lecture.pages.prefix(3) { try await package.writeText("#ink:none\nmembrane mitosis", pageID: page.id) }
        try await package.writeThumbnail(SavingBench.picture(width: 60, height: 80, seed: 1), pageID: lecture.pages[0].id, key: "cache")
        store.index(saved.manifest)
        library.ids.append(lecture.id)

        let source = temporaryRoot(self).url.appending(path: "Cell Biology Textbook.pdf")
        try SavingBench.pdf(pages: 40, at: source)
        let textbook = try await store.importPDF(from: source, folder: biology)
        let read = Date.now.addingTimeInterval(180)
        while store.searchText(for: textbook).isEmpty, Date.now < read { try await Task.sleep(for: .milliseconds(200)) }
        XCTAssertFalse(store.searchText(for: textbook).isEmpty, "the PDF was read for search before the backups")
        let document = try await NotebookDocument.open(textbook, root: store.root)
        for index in [0, 19, 39] {
            document.canvasDidChangeInk(document.pages[index].id, to: PKDrawing(strokes: SavingBench.handwriting(60, rng: &rng)))
        }
        let annotated = await document.save()
        XCTAssertTrue(annotated)
        store.index(document.manifest)
        library.ids.append(textbook)

        let heavy = try await V2StressFixture.write(pages: 100, strokes: { _ in 500 }, root: store.root)
        store.index(try await NotebookPackage(root: store.root, id: heavy).readManifest().manifest)
        library.ids.append(heavy)
        await store.finishWritingShelves()
        await store.finishWritingNotebooks()
        return library
    }

    private struct Course {
        let name: String
        let cloth: ClothColor
        let pages: Int
        /// Minutes of each lecture recorded.
        let recordings: [Int]
        let textbook: (title: String, pages: Int)?
    }

    private static let courses = [
        Course(name: "Biology", cloth: .jade, pages: 100, recordings: [50, 50, 75], textbook: ("Cell Biology Textbook", 300)),
        Course(name: "Chemistry", cloth: .cobalt, pages: 92, recordings: [50, 50], textbook: ("Organic Chemistry Textbook", 250)),
        Course(name: "History", cloth: .oxblood, pages: 84, recordings: [90], textbook: ("Modern History Reader", 200)),
        Course(name: "Mathematics", cloth: .navy, pages: 76, recordings: [50, 50], textbook: nil),
        Course(name: "Literature", cloth: .plum, pages: 68, recordings: [75], textbook: nil),
        Course(name: "Physics", cloth: .mustard, pages: 60, recordings: [50, 50], textbook: ("Physics Problem Sets", 150)),
    ]
    private static let picturesPerCourse = 4
    private static let vocabulary = ["membrane", "energy", "the", "cell", "reaction", "and", "of", "equation", "a", "therefore", "protein", "model",
                                     "period", "so", "this", "force", "essay", "is", "evidence", "theory", "we", "can", "see", "that"]

    /// A semester's library: a folder for each of six courses, a lecture notebook of handwriting with pictures and recorded lectures,
    /// and four of the courses with a PDF textbook with notes on it.
    private func makeSemesterLibrary(in store: LibraryStore) async throws -> Library {
        var library = Library()
        var rng = SplitMix64(state: 63)
        let masters = try (0..<3).map { try SavingBench.voice(seconds: 60, at: temporaryRoot(self).url.appending(path: "minute-\($0).aac")) }
        var seed = 0, recorded = 0
        for course in Self.courses {
            let folder = try XCTUnwrap(store.createFolder(name: course.name, cloth: course.cloth))
            var pages = (0..<course.pages).map { _ in SavingBench.paper.newPage() }
            pages = Array(pages.suffix(4) + pages.prefix(course.pages - 4))
            var notebook = NotebookManifest(title: "\(course.name) Lecture Notes", defaults: SavingBench.paper, pages: pages)
            notebook.library.folderID = folder.id
            let package = NotebookPackage(root: store.root, id: notebook.id)
            try await package.create(notebook)
            for slot in 0..<Self.picturesPerCourse {
                seed += 1
                let picture = SavingBench.photo(width: 2000, height: 1500, block: 2, seed: seed)
                let file = try await package.writeAsset(try XCTUnwrap(picture.pngData()), ext: "png")
                notebook.pages[1 + slot * course.pages / Self.picturesPerCourse].items = [
                    PageItem(content: .image(file: file), center: CGPoint(x: 306, y: 300), size: CGSize(width: 400, height: 300))]
            }
            for minutes in course.recordings {
                let audio = "\(UUID().uuidString).m4a"
                try SavingBench.recording(minutes: minutes, master: masters[recorded % masters.count], at: package.assetURL(audio))
                let duration = try XCTUnwrap(RecordingFile.duration(of: package.assetURL(audio)))
                var recording = RecordingEntry(id: UUID(), file: audio, createdAt: .now, duration: duration)
                recording.startedAt = Date.now.addingTimeInterval(-duration)
                recording.inkedPages = Array(notebook.pages.prefix(3).map(\.id))
                let words = (0..<Int(duration * 2.3)).map { index in
                    Transcript.Word(text: Self.vocabulary[(index * 7 + recorded) % Self.vocabulary.count], start: Double(index) / 2.3, duration: 0.4)
                }
                recorded += 1
                let transcript = Transcript(locale: "en_GB", words: words)
                recording.transcriptFile = try await package.writeTranscript(transcript, recordingID: recording.id)
                library.transcripts[recording.id] = transcript
                notebook.recordings.append(recording)
            }
            var ink: [UUID: PKDrawing] = [:]
            for page in notebook.pages { ink[page.id] = PKDrawing(strokes: SavingBench.handwriting(Int.random(in: 120...250, using: &rng), rng: &rng)) }
            let saved = try await package.write(SaveSnapshot(manifest: notebook, ink: ink))
            for (number, page) in notebook.pages.enumerated() {
                try await package.writeText("#ink:none\n\(course.name) lecture notes page \(number + 1) membrane", pageID: page.id)
            }
            store.index(saved.manifest)
            library.ids.append(notebook.id)

            guard let book = course.textbook else { continue }
            let source = temporaryRoot(self).url.appending(path: "\(book.title).pdf")
            try SavingBench.textbook(pages: book.pages, at: source) { page in
                SavingBench.photo(width: 1200, height: 900, block: 2, seed: page).jpegData(compressionQuality: 0.7) ?? Data()
            }
            let textbook = try await store.importPDF(from: source, folder: folder)
            try? FileManager.default.removeItem(at: source)
            let read = Date.now.addingTimeInterval(240)
            let textFolder = NotebookPackage(root: store.root, id: textbook).textDirectory.path(percentEncoded: false)
            func textFiles() -> Int { (try? FileManager.default.contentsOfDirectory(atPath: textFolder))?.count ?? 0 }
            while textFiles() < book.pages, Date.now < read { try await Task.sleep(for: .milliseconds(200)) }
            XCTAssertGreaterThanOrEqual(textFiles(), book.pages, "\(book.title) was read for search before the backups")
            let document = try await NotebookDocument.open(textbook, root: store.root)
            for index in (0..<12).map({ $0 * book.pages / 12 }) + [book.pages - 1] {
                document.canvasDidChangeInk(document.pages[index].id, to: PKDrawing(strokes: SavingBench.handwriting(60, rng: &rng)))
            }
            let annotated = await document.save()
            XCTAssertTrue(annotated)
            store.index(document.manifest)
            library.ids.append(textbook)
        }
        library.folders = Self.courses.count
        await store.finishWritingShelves()
        await store.finishWritingNotebooks()
        return library
    }

    /// What the library holds by file type, in MB, largest first.
    private func breakdown(of folder: URL) -> String {
        var sizes: [String: Int] = [:]
        for case let file as URL in FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey]) ?? NSEnumerator()
        where !file.pathComponents.contains("thumbs") {
            sizes[file.pathExtension, default: 0] += (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return sizes.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value / 1_000_000)" }.joined(separator: ", ")
    }

    private func files(in folder: URL) -> [String: Data] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        return Dictionary(uniqueKeysWithValues: names.compactMap { name in (try? Data(contentsOf: folder.appending(path: name), options: .alwaysMapped)).map { (name, $0) } })
    }

    private struct Checks {
        var rounds = 0
        var passed: [String: Int] = [:]
        var failures: [String: [String]] = [:]

        mutating func record(_ id: String, round: Int, _ problems: [String]) {
            if problems.isEmpty { passed[id, default: 0] += 1 } else { failures[id, default: []].append("round \(round): " + problems.joined(separator: "; ")) }
        }
    }

    private struct Outcome {
        var backupTimes: [Double] = [], restoreTimes: [Double] = [], sizes: [Double] = []
        var backupMemory: [Double] = [], restoreMemory: [Double] = [], startMemory: [Double] = []
        var checks = Checks()
        var pageTotal = 0, librarySize = 0
    }

    /// Backs up `library` and restores it into an empty library `rounds` times, comparing each restore with the original.
    private func measure(_ library: Library, in store: LibraryStore, rounds: Int) async throws -> Outcome {
        var outcome = Outcome()
        var originals: [UUID: NotebookManifest] = [:]
        for id in library.ids { originals[id] = try await NotebookPackage(root: store.root, id: id).readManifest().manifest }
        outcome.pageTotal = originals.values.reduce(0) { $0 + $1.pages.count }
        outcome.librarySize = SavingBench.size(of: store.root.library, skipping: ["thumbs"])
        let meter = SavingBench.MemoryMeter()
        defer { meter.stop() }
        for round in 1...rounds {
            let backupStart = meter.reset()
            var start = ContinuousClock.now
            let backup = try await store.makeBackup()
            outcome.backupTimes.append(SavingBench.milliseconds(since: start))
            outcome.backupMemory.append(meter.peak - backupStart)
            outcome.startMemory.append(backupStart)
            outcome.sizes.append(Double(try XCTUnwrap(try backup.resourceValues(forKeys: [.fileSizeKey]).fileSize)) / 1_000_000)
            let fresh = try makeStore()
            let restoreStart = meter.reset()
            start = ContinuousClock.now
            let summary = try await fresh.restoreBackup(from: backup)
            outcome.restoreTimes.append(SavingBench.milliseconds(since: start))
            outcome.restoreMemory.append(meter.peak - restoreStart)
            try? FileManager.default.removeItem(at: backup.deletingLastPathComponent())
            outcome.checks.rounds += 1
            await compare(library, originals: originals, from: store.root, to: fresh, summary: summary, round: round, checks: &outcome.checks)
            try? FileManager.default.removeItem(at: fresh.root.url)
        }
        return outcome
    }

    /// `suffix` goes on every id and `subject` on every name, so a second library's results sit beside the first's.
    private func report(_ outcome: Outcome, suffix: String, subject: String, conditions: [String: String]) {
        func megabytes(_ bytes: Int) -> Double { Double(bytes) / 1_000_000 }
        let area = BenchReport.Area.backupRestore
        var memory = conditions
        memory["footprintAtStartMB"] = String(format: "%.0f to %.0f", outcome.startMemory.min() ?? 0, outcome.startMemory.max() ?? 0)
        memory["measure"] = "phys_footprint of the test process, sampled every 20 ms, highest above where the call started"
        BenchReport.value(area, "backup-size" + suffix, "Backup file size" + subject, unit: "MB", samples: outcome.sizes, conditions: conditions)
        BenchReport.value(area, "library-size" + suffix, "Library on disk, thumbnails left out" + subject, unit: "MB",
                          samples: [megabytes(outcome.librarySize)], conditions: conditions)
        BenchReport.timing(area, "backup" + suffix, "Back up the library (save open notebooks, archive, read back)" + subject,
                           samples: outcome.backupTimes, conditions: conditions)
        BenchReport.timing(area, "restore" + suffix, "Restore into an empty library (unpack, move in, index)" + subject,
                           samples: outcome.restoreTimes, conditions: conditions)
        BenchReport.value(area, "backup-memory" + suffix, "Memory added while backing up" + subject, unit: "MB", samples: outcome.backupMemory, conditions: memory)
        BenchReport.value(area, "restore-memory" + suffix, "Memory added while restoring" + subject, unit: "MB", samples: outcome.restoreMemory, conditions: memory)
        let names = [
            ("counts", "Notebook, page and folder counts match"), ("page-order", "Page order matches"),
            ("ink", "Ink files byte for byte and stroke data equal"), ("pictures", "Pictures byte for byte, still decode at their size"),
            ("pdfs", "PDF byte for byte, same page count and text"), ("audio", "Audio byte for byte, same duration, still plays"),
            ("transcripts", "Transcripts equal and searchable"), ("search-text", "Recognised text kept"),
            ("opens", "Every restored notebook opens with no notice and every page reads"),
        ]
        for (id, name) in names {
            BenchReport.check(area, id + suffix, name + subject, successes: outcome.checks.passed[id] ?? 0, attempts: outcome.checks.rounds,
                              failures: outcome.checks.failures[id] ?? [], conditions: conditions)
            XCTAssertEqual(outcome.checks.passed[id] ?? 0, outcome.checks.rounds, "\(id + suffix): \((outcome.checks.failures[id] ?? []).joined(separator: "; "))")
        }
    }

    func testBackupAndRestoreIntoAnEmptyLibrary() async throws {
        try BenchReport.skipUnlessOn()
        let store = try makeStore()
        let library = try await makeLibrary(in: store)
        let outcome = try await measure(library, in: store, rounds: 5)
        let conditions = ["notebooks": "\(library.ids.count)", "pages": "\(outcome.pageTotal)", "pictures": "2", "pdfPages": "40",
                          "recordings": "1 (60 s, with transcript)", "librarySizeMB": String(format: "%.2f", Double(outcome.librarySize) / 1_000_000),
                          "restoreInto": "empty storage root, same process", "thumbnails": "left out by design, made again when needed"]
        report(outcome, suffix: "", subject: "", conditions: conditions)
    }

    func testBackupAndRestoreOfASemesterLibrary() async throws {
        try BenchReport.skipUnlessOn()
        let store = try makeStore()
        var start = ContinuousClock.now
        let library = try await makeSemesterLibrary(in: store)
        print("backup-bench: semester library made in \(Int(SavingBench.milliseconds(since: start) / 1000)) s, MB by type: \(breakdown(of: store.root.library))")
        start = ContinuousClock.now
        let outcome = try await measure(library, in: store, rounds: 3)
        print("backup-bench: semester rounds took \(Int(SavingBench.milliseconds(since: start) / 1000)) s")
        let courses = Self.courses
        let textbooks = courses.compactMap { $0.textbook }
        let textbookPages = textbooks.map { $0.pages }
        let minutes = courses.flatMap(\.recordings).reduce(0, +)
        let conditions = [
            "notebooks": "\(library.ids.count): \(courses.count) lecture notebooks and \(textbooks.count) PDF textbooks with notes",
            "folders": "\(courses.count), one a course",
            "pages": "\(outcome.pageTotal)",
            "handwritingPages": "\(courses.reduce(0) { $0 + $1.pages }) (\(courses.map(\.pages).min() ?? 0) to \(courses.map(\.pages).max() ?? 0) a notebook, 120 to 250 strokes a page)",
            "pictures": "\(courses.count * Self.picturesPerCourse), about 3 MB each",
            "pdfPages": "\(textbookPages.reduce(0, +)) (\(textbooks.count) PDFs of \(textbookPages.min() ?? 0) to \(textbookPages.max() ?? 0) pages, a figure on each page, ink on 13 pages of each)",
            "recordings": "\(courses.flatMap(\.recordings).count), \(String(format: "%.1f", Double(minutes) / 60)) h in all, each with a transcript",
            "librarySizeMB": String(format: "%.0f", Double(outcome.librarySize) / 1_000_000),
            "restoreInto": "empty storage root, same process", "thumbnails": "left out by design, made again when needed",
        ]
        report(outcome, suffix: "-semester", subject: ", semester library", conditions: conditions)
    }

    private func compare(_ library: Library, originals: [UUID: NotebookManifest], from root: StorageRoot, to fresh: LibraryStore,
                         summary: LibraryBackup.Summary, round: Int, checks: inout Checks) async {
        var counts: [String] = [], order: [String] = [], ink: [String] = [], pictures: [String] = [], pdfs: [String] = []
        var audio: [String] = [], transcripts: [String] = [], text: [String] = [], opens: [String] = []
        if summary.added != library.ids.count { counts.append("\(summary.added) of \(library.ids.count) notebooks added") }
        if summary.unreadable + summary.copies > 0 { counts.append("\(summary.unreadable) unreadable, \(summary.copies) copies") }
        if summary.folders != library.folders { counts.append("\(summary.folders) of \(library.folders) folders added") }
        for id in library.ids {
            guard let original = originals[id] else { continue }
            let before = NotebookPackage(root: root, id: id), after = NotebookPackage(root: fresh.root, id: id)
            guard let restored = try? await after.readManifest().manifest else {
                counts.append("\(original.title) is missing")
                continue
            }
            let record = fresh.record(id)
            if restored.pages.count != original.pages.count || record?.pageCount != original.pages.count {
                counts.append("\(original.title) has \(restored.pages.count) pages, \(record?.pageCount ?? -1) in the library")
            }
            if record?.folder?.id != original.library.folderID { counts.append("\(original.title) isn't in its folder") }
            if restored.pages.map(\.id) != original.pages.map(\.id) { order.append("\(original.title) pages are in a different order") }
            if restored.pages != original.pages || restored.title != original.title || restored.recordings != original.recordings {
                counts.append("\(original.title) manifest changed")
            }

            for page in original.pages {
                let was = try? Data(contentsOf: before.inkURL(page.id)), now = try? Data(contentsOf: after.inkURL(page.id))
                if was != now { ink.append("\(original.title) page \(page.id.uuidString.prefix(8)) ink file differs") }
                if case .ink(let a, _) = await before.readInk(page.id), case .ink(let b, _) = await after.readInk(page.id) {
                    if SavingBench.signature(a) != SavingBench.signature(b) { ink.append("\(original.title) strokes differ") }
                } else if was != nil {
                    ink.append("\(original.title) page \(page.id.uuidString.prefix(8)) ink unreadable")
                }
            }
            let assetsBefore = files(in: before.assetsDirectory), assetsAfter = files(in: after.assetsDirectory)
            for (name, data) in assetsBefore {
                let restoredData = assetsAfter[name]
                switch (name as NSString).pathExtension {
                case "png":
                    if restoredData != data { pictures.append("\(name) differs or is missing") }
                    else if UIImage(data: data)?.size != restoredData.flatMap(UIImage.init(data:))?.size { pictures.append("\(name) doesn't decode") }
                case "pdf":
                    let document = PDFDocument(url: after.assetURL(name))
                    if restoredData != data { pdfs.append("\(name) differs or is missing") }
                    else if document?.pageCount != PDFDocument(url: before.assetURL(name))?.pageCount { pdfs.append("\(name) page count differs") }
                    else if document?.page(at: 0)?.string?.contains("Chapter 1") != true { pdfs.append("\(name) text can't be read") }
                case "m4a", "aac":
                    let was = RecordingFile.duration(of: before.assetURL(name)), now = RecordingFile.duration(of: after.assetURL(name))
                    if restoredData != data { audio.append("\(name) differs or is missing") }
                    else if was == nil || was != now { audio.append("\(name) runs \(now ?? -1) s, was \(was ?? -1) s") }
                case "json":
                    if restoredData != data { transcripts.append("\(name) differs or is missing") }
                default:
                    if restoredData != data { counts.append("asset \(name) differs or is missing") }
                }
            }
            for recording in original.recordings {
                guard let file = recording.transcriptFile else { continue }
                if after.readTranscript(file) != library.transcripts[recording.id] { transcripts.append("transcript of \(recording.id.uuidString.prefix(8)) changed") }
                if (try? String(contentsOf: after.transcriptTextURL(recording.id), encoding: .utf8))?.contains("membrane") != true {
                    transcripts.append("transcript words aren't kept for search")
                }
            }
            let textBefore = files(in: before.textDirectory), textAfter = files(in: after.textDirectory)
            let textDiffers = Set(textBefore.keys).union(textAfter.keys).filter { textBefore[$0] != textAfter[$0] }
            if !textDiffers.isEmpty { text.append("\(original.title): \(textDiffers.count) recognised text files missing or different") }

            if let document = try? await NotebookDocument.open(id, root: fresh.root) {
                for page in document.pages { _ = await document.ink(page.id) }
                if !document.notices.isEmpty { opens.append("\(original.title): " + document.notices.map(\.message).joined(separator: " ")) }
                if !document.damagedPages.isEmpty { opens.append("\(original.title): \(document.damagedPages.count) pages unreadable") }
            } else {
                opens.append("\(original.title) didn't open")
            }
        }
        checks.record("counts", round: round, counts)
        checks.record("page-order", round: round, order)
        checks.record("ink", round: round, ink)
        checks.record("pictures", round: round, pictures)
        checks.record("pdfs", round: round, pdfs)
        checks.record("audio", round: round, audio)
        checks.record("transcripts", round: round, transcripts)
        checks.record("search-text", round: round, text)
        checks.record("opens", round: round, opens)
    }
}
