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

    private func files(in folder: URL) -> [String: Data] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        return Dictionary(uniqueKeysWithValues: names.compactMap { name in (try? Data(contentsOf: folder.appending(path: name))).map { (name, $0) } })
    }

    private struct Checks {
        var rounds = 0
        var passed: [String: Int] = [:]
        var failures: [String: [String]] = [:]

        mutating func record(_ id: String, round: Int, _ problems: [String]) {
            if problems.isEmpty { passed[id, default: 0] += 1 } else { failures[id, default: []].append("round \(round): " + problems.joined(separator: "; ")) }
        }
    }

    func testBackupAndRestoreIntoAnEmptyLibrary() async throws {
        try BenchReport.skipUnlessOn()
        let store = try makeStore()
        let library = try await makeLibrary(in: store)
        var originals: [UUID: NotebookManifest] = [:]
        for id in library.ids { originals[id] = try await NotebookPackage(root: store.root, id: id).readManifest().manifest }
        let pageTotal = originals.values.reduce(0) { $0 + $1.pages.count }
        let librarySize = SavingBench.size(of: store.root.library, skipping: ["thumbs"])

        var backupTimes: [Double] = [], restoreTimes: [Double] = [], sizes: [Double] = []
        var checks = Checks()
        let rounds = 5
        for round in 1...rounds {
            var start = ContinuousClock.now
            let backup = try await store.makeBackup()
            backupTimes.append(SavingBench.milliseconds(since: start))
            sizes.append(Double(try XCTUnwrap(try backup.resourceValues(forKeys: [.fileSizeKey]).fileSize)) / 1_000_000)
            let fresh = try makeStore()
            start = ContinuousClock.now
            let summary = try await fresh.restoreBackup(from: backup)
            restoreTimes.append(SavingBench.milliseconds(since: start))
            try? FileManager.default.removeItem(at: backup.deletingLastPathComponent())
            checks.rounds += 1
            await compare(library, originals: originals, from: store.root, to: fresh, summary: summary, round: round, checks: &checks)
        }

        let conditions = ["notebooks": "\(library.ids.count)", "pages": "\(pageTotal)", "pictures": "2", "pdfPages": "40",
                          "recordings": "1 (60 s, with transcript)", "librarySizeMB": String(format: "%.2f", Double(librarySize) / 1_000_000),
                          "restoreInto": "empty storage root, same process", "thumbnails": "left out by design, made again when needed"]
        BenchReport.value(.backupRestore, "backup-size", "Backup file size", unit: "MB", samples: sizes, conditions: conditions)
        BenchReport.value(.backupRestore, "library-size", "Library on disk, thumbnails left out", unit: "MB",
                          samples: [Double(librarySize) / 1_000_000], conditions: conditions)
        BenchReport.timing(.backupRestore, "backup", "Back up the library (save open notebooks, archive, read back)", samples: backupTimes, conditions: conditions)
        BenchReport.timing(.backupRestore, "restore", "Restore into an empty library (unpack, move in, index)", samples: restoreTimes, conditions: conditions)
        let names = [
            ("counts", "Notebook, page and folder counts match"), ("page-order", "Page order matches"),
            ("ink", "Ink files byte for byte and stroke data equal"), ("pictures", "Pictures byte for byte, still decode at their size"),
            ("pdfs", "PDF byte for byte, same page count and text"), ("audio", "Audio byte for byte, same duration, still plays"),
            ("transcripts", "Transcripts equal and searchable"), ("search-text", "Recognised text kept"),
            ("opens", "Every restored notebook opens with no notice and every page reads"),
        ]
        for (id, name) in names {
            BenchReport.check(.backupRestore, id, name, successes: checks.passed[id] ?? 0, attempts: checks.rounds,
                              failures: checks.failures[id] ?? [], conditions: conditions)
            XCTAssertEqual(checks.passed[id] ?? 0, checks.rounds, "\(id): \((checks.failures[id] ?? []).joined(separator: "; "))")
        }
    }

    private func compare(_ library: Library, originals: [UUID: NotebookManifest], from root: StorageRoot, to fresh: LibraryStore,
                         summary: LibraryBackup.Summary, round: Int, checks: inout Checks) async {
        var counts: [String] = [], order: [String] = [], ink: [String] = [], pictures: [String] = [], pdfs: [String] = []
        var audio: [String] = [], transcripts: [String] = [], text: [String] = [], opens: [String] = []
        if summary.added != library.ids.count { counts.append("\(summary.added) of \(library.ids.count) notebooks added") }
        if summary.unreadable + summary.copies > 0 { counts.append("\(summary.unreadable) unreadable, \(summary.copies) copies") }
        if summary.folders != 1 { counts.append("\(summary.folders) folders added") }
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
