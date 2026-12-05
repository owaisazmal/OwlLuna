import XCTest
import SwiftData
import PencilKit
@testable import OwlLuna

/// Handwriting recognition and search along the path a closed notebook takes: time to searchable, words read, pages found.
@MainActor
final class HandwritingSearchBench: XCTestCase {
    private static let timeout: Duration = .seconds(240)
    private static let stallMS = 30_000.0
    private static let recognition = "Vision accurate, language correction on, language detected"
    private let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
    private let clock = ContinuousClock()

    func testPrintHandwriting() async throws { try await synthetic(.print) }

    func testCursiveHandwriting() async throws { try await synthetic(.cursive) }

    /// Pages written by hand from the transcript on an iPad, from an extracted library backup. See the procedure.
    func testRealHandwritingLibrary() async throws {
        try BenchReport.skipUnlessOn()
        let path = ProcessInfo.processInfo.environment["OWLLUNA_BENCH_REAL_LIBRARY"]
        try XCTSkipIf(path == nil, "Set TEST_RUNNER_OWLLUNA_BENCH_REAL_LIBRARY to an extracted library backup")
        let root = temporaryRoot(self)
        try FileManager.default.copyItem(at: StorageRoot(url: URL(filePath: path ?? "", directoryHint: .isDirectory)).library, to: root.library)
        let (store, container) = try makeStore(root)
        var tallies: [String: Tally] = [:], notebooks: [(id: UUID, language: String, style: String, pages: [UUID])] = []
        var manifests: [NotebookManifest] = []
        for id in root.packageIDs() {
            if let manifest = try? await NotebookPackage(root: root, id: id).readManifest().manifest { manifests.append(manifest) }
        }
        for manifest in manifests.sorted(by: { $0.title < $1.title }) {
            let id = manifest.id, package = NotebookPackage(root: root, id: id)
            let words = manifest.title.lowercased().split(separator: " ").map(String.init)
            guard words.count == 3, words[0] == "bench", HandwritingFixture.languages.contains(words[1]),
                  HandwritingFixture.Style(rawValue: words[2]) != nil else { continue }
            store.index(manifest)
            let key = "\(words[2])-\(words[1])"
            var tally = tallies[key] ?? Tally()
            for page in manifest.pages {
                if await package.readText(page.id) == nil { tally.reread += 1 }
            }
            store.updateSearchText(await HandwritingIndexer.shared.index(HandwritingIndexer.Job(package: package, pages: manifest.pages)), for: id)
            for (index, page) in manifest.pages.prefix(3).enumerated() {
                guard let fixture = HandwritingFixture.pages.first(where: { $0.language == words[1] && $0.number == index + 1 }) else { continue }
                score(SearchQuery.searchable(await package.readText(page.id) ?? ""), against: fixture, into: &tally)
            }
            tallies[key] = tally
            notebooks.append((id, words[1], words[2], manifest.pages.map(\.id)))
        }
        try XCTSkipIf(notebooks.isEmpty, "No notebooks named \"Bench <language> <style>\" in the backup")
        let order = notebooks.map(\.id)
        for notebook in notebooks {
            let key = "\(notebook.style)-\(notebook.language)"
            var tally = tallies[key] ?? Tally()
            for (index, expected) in notebook.pages.prefix(3).enumerated() {
                guard let fixture = HandwritingFixture.pages.first(where: { $0.language == notebook.language && $0.number == index + 1 }) else { continue }
                for term in fixture.terms {
                    let (_, hits) = await search(term, order: order, store: store, container: container)
                    tally.record(term, expected: expected, hits: hits, place: "\(notebook.style), \(fixture.label)")
                }
            }
            tallies[key] = tally
        }
        for (key, tally) in tallies.sorted(by: { $0.key < $1.key }) {
            let parts = key.split(separator: "-").map(String.init)
            let conditions = ["handwriting": "real", "style": parts[0], "language": parts[1], "pages": "\(tally.pages)", "words": "\(tally.words)",
                              "recognised": tally.reread == 0 ? "when the notebook was closed" : "\(tally.reread) pages read again by the test",
                              "recognition": Self.recognition, "library": "\(notebooks.count) notebooks from a backup"]
            emitScores(tally, suffix: "real-\(key)", conditions: conditions)
        }
    }

    private struct Tally {
        var searchable: [Double] = []
        var accuracy: [Double] = []
        var errorRate: [Double] = []
        var pages = 0, words = 0, stalls = 0, reread = 0
        var unsearchable: [String] = []
        var found = 0, first = 0, terms = 0
        var missed: [String] = []
        var notFirst: [String] = []

        mutating func record(_ term: String, expected: UUID, hits: [UUID], place: String) {
            terms += 1
            if hits.first == expected {
                found += 1
                first += 1
            } else if let rank = hits.firstIndex(of: expected) {
                found += 1
                notFirst.append("\(place): \(term) listed it \(rank + 1) of \(hits.count)")
            } else {
                missed.append("\(place): \(term)")
                notFirst.append("\(place): \(term) didn't list it")
            }
        }
    }

    private final class Arrivals {
        var times: [UUID: ContinuousClock.Instant] = [:]
    }

    private func synthetic(_ style: HandwritingFixture.Style) async throws {
        try BenchReport.skipUnlessOn()
        try checkTermsAreUnique()
        let faces = HandwritingFixture.faces.filter { $0.style == style }
        let pagesFolder = ProcessInfo.processInfo.environment["OWLLUNA_BENCH_PAGES"].map { URL(filePath: $0, directoryHint: .isDirectory) }
        var tallies: [String: Tally] = [:], byFace: [String: [Double]] = [:], searchTimes: [Double] = []
        await warmUpVision()

        for face in faces {
            let (store, container) = try makeStore(temporaryRoot(self))
            let arrivals = Arrivals()
            store.onSearchTextChanged = { [clock] in arrivals.times[$0] = clock.now }
            var manifests: [String: NotebookManifest] = [:], order: [UUID] = [], placed: [Int: UUID] = [:]

            for (index, fixture) in HandwritingFixture.pages.enumerated() {
                let seed = UInt64(HandwritingFixture.faces.firstIndex { $0.name == face.name } ?? 0) * 1000 + UInt64(index) + 1
                var manifest = manifests[fixture.language] ?? NotebookManifest(title: "Bench \(fixture.language) \(style.rawValue)", defaults: paper, pages: [])
                let package = NotebookPackage(root: store.root, id: manifest.id)
                if manifests[fixture.language] == nil {
                    try await package.create(manifest)
                    order.append(manifest.id)
                }
                let page = paper.newPage()
                let ink = PKDrawing(strokes: try HandwritingFixture.strokes(fixture, face: face, seed: seed, pageSize: page.size))
                manifest.pages.append(page)
                manifest = try await package.write(SaveSnapshot(manifest: manifest, ink: [page.id: ink])).manifest
                manifests[fixture.language] = manifest
                placed[index] = page.id

                arrivals.times[manifest.id] = nil
                let saved = clock.now
                store.index(manifest)
                store.indexHandwriting(package: package, pages: manifest.pages)
                let arrived = await waitForText(of: manifest.pages[manifest.pages.count - 1], in: package, notebook: manifest.id, arrivals: arrivals)

                var tally = tallies[fixture.language] ?? Tally()
                let place = "\(face.name), \(fixture.label)"
                if let arrived {
                    let indexing = milliseconds(saved, arrived)
                    if indexing > Self.stallMS { tally.stalls += 1 }
                    let read = SearchQuery.searchable(await package.readText(page.id) ?? "")
                    byFace[face.name, default: []].append(score(read, against: fixture, into: &tally))
                    var searchable: Double?
                    for term in fixture.terms {
                        let (time, hits) = await search(term, order: order, store: store, container: container)
                        if hits.contains(page.id) { searchable = indexing + time; break }
                    }
                    if let searchable {
                        tally.searchable.append(searchable)
                    } else {
                        tally.unsearchable.append("\(place): none of its search words found it; read as \"\(read)\"")
                    }
                    if let pagesFolder { try save(page, ink: ink, read: read, named: "\(face.name)-\(fixture.language)-\(fixture.number)", in: pagesFolder) }
                } else {
                    tally.pages += 1
                    tally.words += TranscriptScore.words(fixture.transcript).count
                    tally.unsearchable.append("\(place): no text in the search index after \(Self.timeout); Vision stalled or failed")
                }
                tallies[fixture.language] = tally
            }

            for (index, fixture) in HandwritingFixture.pages.enumerated() {
                guard let expected = placed[index] else { continue }
                var tally = tallies[fixture.language] ?? Tally()
                for term in fixture.terms {
                    let (time, hits) = await search(term, order: order, store: store, container: container)
                    searchTimes.append(time)
                    tally.record(term, expected: expected, hits: hits, place: "\(face.name), \(fixture.label)")
                }
                tallies[fixture.language] = tally
            }
            if let pagesFolder {
                let kept = pagesFolder.appending(path: "\(face.name) library", directoryHint: .isDirectory)
                try? FileManager.default.removeItem(at: kept)
                try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: store.root.library, to: StorageRoot(url: kept).library)
            }
        }

        let fontNames = faces.map(\.name).joined(separator: ", ")
        for language in HandwritingFixture.languages {
            guard let tally = tallies[language] else { continue }
            let conditions = ["handwriting": "synthetic", "style": style.rawValue, "language": language, "fonts": fontNames,
                              "pages": "\(tally.pages)", "words": "\(tally.words)", "paper": "Letter, blank", "recognition": Self.recognition]
            let suffix = "\(style.rawValue)-\(language)"
            BenchReport.timing(.handwritingSearch, "searchable-time-\(suffix)", "Time from saving a closed notebook's new page to a search returning it",
                               samples: tally.searchable, conditions: conditions.merging(["stalls over 30 s": "\(tally.stalls)"]) { $1 })
            BenchReport.check(.handwritingSearch, "searchable-pages-\(suffix)", "New pages a search for one of their own words returned",
                              successes: tally.searchable.count, attempts: tally.pages, failures: tally.unsearchable, conditions: conditions)
            emitScores(tally, suffix: suffix, conditions: conditions)
        }
        for face in faces {
            BenchReport.value(.handwritingSearch, "word-accuracy-\(style.rawValue)-\(face.name.lowercased().replacingOccurrences(of: " ", with: "-"))",
                              "Transcript words read exactly, per page, in one font", unit: "%", samples: byFace[face.name] ?? [],
                              conditions: ["handwriting": "synthetic", "style": style.rawValue, "font": face.name,
                                           "languages": HandwritingFixture.languages.joined(separator: ", ")])
        }
        BenchReport.timing(.handwritingSearch, "search-time-\(style.rawValue)", "Time for one library search, notebooks then pages",
                           samples: searchTimes, conditions: ["handwriting": "synthetic", "style": style.rawValue,
                                                              "library": "\(HandwritingFixture.languages.count) notebooks, \(HandwritingFixture.pages.count) handwritten pages"])
    }

    private static var visionLoaded = false

    /// The first read in the process loads Vision's model, as the first page read after a launch does. Timed apart from the pages.
    private func warmUpVision() async {
        guard !Self.visionLoaded else { return }
        Self.visionLoaded = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 80)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 80))
            ("Warm up" as NSString).draw(at: CGPoint(x: 20, y: 20), withAttributes: [.font: UIFont.systemFont(ofSize: 32)])
        }
        let start = clock.now
        _ = await NotebookFind.readInBackground(image)
        BenchReport.timing(.handwritingSearch, "vision-first-read", "First Vision read in the test process, one printed line",
                           samples: [milliseconds(start, clock.now)], conditions: ["recognition": Self.recognition])
    }

    private func makeStore(_ root: StorageRoot) throws -> (LibraryStore, ModelContainer) {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        return (LibraryStore(root: root, context: container.mainContext), container)
    }

    /// Adds the page's word accuracy and character error rate to the tally, and returns the word accuracy.
    @discardableResult
    private func score(_ read: String, against fixture: HandwritingFixture.Page, into tally: inout Tally) -> Double {
        let accuracy = TranscriptScore.wordAccuracy(read: read, transcript: fixture.transcript) * 100
        tally.pages += 1
        tally.words += TranscriptScore.words(fixture.transcript).count
        tally.accuracy.append(accuracy)
        tally.errorRate.append(TranscriptScore.characterErrorRate(read: read, transcript: fixture.transcript) * 100)
        return accuracy
    }

    private func emitScores(_ tally: Tally, suffix: String, conditions: [String: String]) {
        BenchReport.value(.handwritingSearch, "word-accuracy-\(suffix)", "Transcript words read exactly, per page", unit: "%",
                          samples: tally.accuracy, conditions: conditions)
        BenchReport.value(.handwritingSearch, "character-error-rate-\(suffix)", "Character edits per transcript character, per page", unit: "%",
                          samples: tally.errorRate, conditions: conditions)
        BenchReport.check(.handwritingSearch, "search-found-\(suffix)", "Searches that list the expected page",
                          successes: tally.found, attempts: tally.terms, failures: tally.missed, conditions: conditions)
        BenchReport.check(.handwritingSearch, "search-first-\(suffix)", "Searches that list the expected page first",
                          successes: tally.first, attempts: tally.terms, failures: tally.notFirst, conditions: conditions)
    }

    /// When the notebook's text in the index changed after the save, or, if Vision read nothing new, when the page's own text was stamped.
    private func waitForText(of page: NotebookPage, in package: NotebookPackage, notebook: UUID, arrivals: Arrivals) async -> ContinuousClock.Instant? {
        let deadline = clock.now + Self.timeout
        var stamped: ContinuousClock.Instant?
        while clock.now < deadline {
            if let time = arrivals.times[notebook] { return time }
            if stamped == nil, let text = await package.readText(page.id), text.hasPrefix(HandwritingIndexer.header(for: page)) { stamped = clock.now }
            if let stamped, clock.now - stamped > .seconds(1) { return stamped }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return nil
    }

    /// The library's search as the shelf runs it: matching notebooks from the index, then their pages, in notebook order.
    private func search(_ query: String, order: [UUID], store: LibraryStore, container: ModelContainer) async -> (Double, [UUID]) {
        let start = clock.now
        let found = await Task.detached(priority: .userInitiated) { LibraryIndex.notebookIDs(matching: query, in: ModelContext(container)) }.value
        let ordered = order.filter(found.contains)
        let hits = await PageSearch.hits(for: query, in: ordered, root: store.root)
        let time = milliseconds(start, clock.now)
        return (time, ordered.flatMap { hits.pages[$0] ?? [] }.filter { $0.recording == nil }.map(\.page.id))
    }

    private func milliseconds(_ start: ContinuousClock.Instant, _ end: ContinuousClock.Instant) -> Double {
        let parts = (end - start).components
        return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
    }

    private func checkTermsAreUnique() throws {
        for (index, page) in HandwritingFixture.pages.enumerated() {
            for term in page.terms {
                let query = SearchQuery(term)
                let holders = HandwritingFixture.pages.indices.filter { query.matches(SearchQuery.searchable(HandwritingFixture.pages[$0].transcript)) }
                XCTAssertEqual(holders, [index], "\(term) should be on \(page.label) only")
            }
        }
    }

    /// The page as recognition sees it and what was read from it, for looking at by hand.
    private func save(_ page: NotebookPage, ink: PKDrawing, read: String, named name: String, in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let piece = Whiteboard.whole(page, ink: ink)
        let image = PageRenderer.image(of: piece, ink: ink, assets: folder, width: Whiteboard.readingWidth(for: piece), includeBackground: true)
        try image.pngData()?.write(to: folder.appending(path: "\(name).png"))
        try Data(read.utf8).write(to: folder.appending(path: "\(name).txt"))
    }
}
