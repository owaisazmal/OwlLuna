import XCTest
import PDFKit
import PencilKit
import SwiftData
import os
@testable import OwlLuna

/// Runs a PDF through import, open, annotate, reorder and export, then checks the export; see docs/benchmarks/procedures/pdf.md.
@MainActor
final class PDFBench: XCTestCase {
    private static let runs = 3
    private static let readInFullLimit: CFTimeInterval = 600
    private var container: ModelContainer?

    func testTextHeavyPDF() async throws {
        try BenchReport.skipUnlessOn()
        try await measure(.text)
    }

    func testImageHeavyScan() async throws {
        try BenchReport.skipUnlessOn()
        try await measure(.scan)
    }

    private struct Plant {
        var number: Int
        var drawnMark: Int
        var bars = true
        var mirrored = false
        var upsideDown = false
        var landscape = false
        var annotated = true
        var expect: (order: Bool, orientation: Bool, ink: Bool)
    }

    func testCheckersCatchPlantedFaults() throws {
        try BenchReport.skipUnlessOn()
        let plants = [
            Plant(number: 1, drawnMark: 1, expect: (true, true, true)),
            Plant(number: 2, drawnMark: 7, expect: (false, true, true)),
            Plant(number: 3, drawnMark: 3, mirrored: true, expect: (true, true, false)),
            Plant(number: 4, drawnMark: 4, bars: false, expect: (true, true, false)),
            Plant(number: 6, drawnMark: 6, upsideDown: true, expect: (false, false, false)),
            Plant(number: 7, drawnMark: 7, bars: false, landscape: true, annotated: false, expect: (true, false, true)),
            Plant(number: 8, drawnMark: 8, annotated: false, expect: (true, true, false)),
        ]
        let url = FileManager.default.temporaryDirectory.appending(path: "pdf-bench-faults-\(UUID().uuidString).pdf")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792)).writePDF(to: url) { context in
            for plant in plants {
                let size = plant.landscape ? CGSize(width: 792, height: 612) : CGSize(width: 612, height: 792)
                context.beginPage(withBounds: CGRect(origin: .zero, size: size), pageInfo: [:])
                let ctx = context.cgContext
                ctx.saveGState()
                if plant.upsideDown {
                    ctx.translateBy(x: size.width, y: size.height)
                    ctx.rotate(by: .pi)
                }
                PDFBenchFixture.drawMark(number: plant.drawnMark, in: ctx)
                if plant.bars {
                    if plant.mirrored {
                        ctx.translateBy(x: size.width, y: 0)
                        ctx.scaleBy(x: -1, y: 1)
                    }
                    // Light, so the device's appearance can't recolour the planted ink.
                    UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                        PKDrawing(strokes: PDFBenchFixture.annotationStrokes(for: size)).image(from: CGRect(origin: .zero, size: size), scale: 1).draw(at: .zero)
                    }
                }
                ctx.restoreGState()
            }
        }
        var caught = 0, attempts = 0
        var failures: [String] = []
        for engine in PDFBenchReader.Engine.allCases {
            PDFBenchReader.pages(engine, of: url) { index, read in
                let plant = plants[index]
                let verdict = PDFBenchFixture.judge(read, number: plant.number, annotated: plant.annotated)
                let matched = verdict.order == plant.expect.order && verdict.orientation == plant.expect.orientation && verdict.ink == plant.expect.ink
                attempts += 1
                if matched { caught += 1 } else { failures.append("\(engine.rawValue) judged planted page \(plant.number) as order \(verdict.order), orientation \(verdict.orientation), ink \(verdict.ink)") }
            }
        }
        BenchReport.check(.pdf, "selftest-planted-faults", "Checkers: planted faults caught and good pages passed", successes: caught, attempts: attempts, failures: failures,
                          conditions: ["pages": "7 made by hand: a good page, a wrong number, mirrored ink, missing ink, an upside-down page, a landscape page, ink on an unannotated page", "readers": "CGPDFDocument, PDFKit"])
        XCTAssertEqual(caught, attempts, failures.joined(separator: "\n"))
    }

    private struct Collected {
        var importMs: [Double] = [], readingMs: [Double] = [], readInFullMs: [Double] = [], inkReadyMs: [Double] = [], pageDrawnMs: [Double] = [], usableMs: [Double] = []
        var jumpFarMs: [Double] = [], jumpOtherMs: [Double] = [], exportMs: [Double] = [], exportMB: [Double] = []
        var baselineMB: [Double] = [], growthMB: [Double] = [], importPeak: [Double] = [], readingPeak: [Double] = [], openPeak: [Double] = [], editPeak: [Double] = []
        var exportPeak: [Double] = [], overallPeak: [Double] = []
        var readingUnfinished = 0, readInFullUnfinished = 0
        var counts = Tally(), order = [PDFBenchReader.Engine: Tally](), orientation = [PDFBenchReader.Engine: Tally](), ink = [PDFBenchReader.Engine: Tally]()
        var text = Tally(), reorder = Tally(), kept = Tally(), source = Tally()
    }

    private struct Tally {
        var successes = 0, attempts = 0, failures: [String] = []

        mutating func record(_ passed: Bool, _ failure: @autoclosure () -> String) {
            attempts += 1
            if passed { successes += 1 } else if failures.count < 12 { failures.append(failure()) }
        }
    }

    private final class MemoryMeter: @unchecked Sendable {
        private let peakValue = OSAllocatedUnfairLock(initialState: 0.0)
        private let timer: DispatchSourceTimer

        init() {
            timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "pdf-bench.memory", qos: .userInteractive))
            let peak = peakValue
            timer.schedule(deadline: .now(), repeating: .milliseconds(20))
            timer.setEventHandler { let now = V2StressFixture.footprintMB(); peak.withLock { $0 = max($0, now) } }
            timer.resume()
        }

        func reset() { peakValue.withLock { $0 = V2StressFixture.footprintMB() } }
        var peak: Double { peakValue.withLock { max($0, V2StressFixture.footprintMB()) } }
        func stop() { timer.cancel() }
    }

    private func makeStore() throws -> LibraryStore {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        self.container = container
        return LibraryStore(root: temporaryRoot(self), context: container.mainContext)
    }

    private func hostWindow() throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        return window
    }

    private func milliseconds(since start: CFTimeInterval) -> Double { (CACurrentMediaTime() - start) * 1000 }

    private func fileMB(_ url: URL) -> Double {
        Double((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) / 1_048_576
    }

    private func wait(_ limit: TimeInterval, _ condition: () -> Bool) async -> Bool {
        let deadline = CACurrentMediaTime() + limit
        while !condition() {
            if CACurrentMediaTime() > deadline { return false }
            try? await Task.sleep(for: .milliseconds(2))
        }
        return true
    }

    private func stage(_ strokes: [PKStroke], on canvas: PKCanvasView) {
        let delegate = canvas.delegate
        canvas.delegate = nil
        var drawing = canvas.drawing
        drawing.strokes.append(contentsOf: strokes)
        canvas.drawing = drawing
        canvas.delegate = delegate
        delegate?.canvasViewDrawingDidChange?(canvas)
    }

    private func measure(_ kind: PDFBenchFixture.Kind) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "pdf-bench-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let source = try PDFBenchFixture.make(kind, in: directory)
        let pageCount = kind.pageCount
        var collected = Collected()
        let sourcePages = try await readBack(source, expecting: (1...pageCount).map { $0 }, annotated: [], into: &collected, source: true)
        XCTAssertEqual(sourcePages, 0, "the fixture must read back as it was made")
        let window = try hostWindow()
        for run in 0..<Self.runs {
            try await oneRun(kind, source: source, run: run, window: window, into: &collected)
        }
        report(kind, source: source, collected)
    }

    private func oneRun(_ kind: PDFBenchFixture.Kind, source: URL, run: Int, window: UIWindow, into collected: inout Collected) async throws {
        let pageCount = kind.pageCount
        let store = try makeStore()
        let meter = MemoryMeter()
        defer { meter.stop() }
        await Task.yield()
        let baseline = V2StressFixture.footprintMB()
        collected.baselineMB.append(baseline)
        meter.reset()

        let importStart = CACurrentMediaTime()
        let id = try await store.importPDF(from: source, folder: nil)
        collected.importMs.append(milliseconds(since: importStart))
        let afterImport = CACurrentMediaTime()
        collected.importPeak.append(meter.peak)
        let package = NotebookPackage(root: store.root, id: id)
        let textDirectory = package.textDirectory
        var finishedReading = false
        while CACurrentMediaTime() - afterImport < Self.readInFullLimit {
            finishedReading = ((try? FileManager.default.contentsOfDirectory(atPath: textDirectory.path(percentEncoded: false)))?.count ?? 0) >= pageCount
            if finishedReading { break }
            try? await Task.sleep(for: .milliseconds(10))
        }
        if finishedReading { collected.readingMs.append(milliseconds(since: afterImport)) } else { collected.readingUnfinished += 1 }
        // A scan's pages may first get a quick reading; the run goes on once each has its careful one, so it doesn't slow what follows.
        let pages = try await package.readManifest().manifest.pages
        var readInFull = false
        while CACurrentMediaTime() - afterImport < Self.readInFullLimit {
            readInFull = pages.allSatisfy { page in
                (try? String(contentsOf: package.textURL(page.id), encoding: .utf8))?.hasPrefix(HandwritingIndexer.header(for: page)) == true
            }
            if readInFull { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        if readInFull { collected.readInFullMs.append(milliseconds(since: afterImport)) } else { collected.readInFullUnfinished += 1 }
        collected.readingPeak.append(meter.peak)

        meter.reset()
        let openStart = CACurrentMediaTime()
        let document = try await NotebookDocument.open(id, root: store.root)
        document.saveDelay = .seconds(600)
        let session = EditorSession(document: document)
        let controller = PageStackController(session: session)
        session.canvas = controller
        var inkReadyAt: CFTimeInterval?
        controller.onFirstInk = { _ in inkReadyAt = CACurrentMediaTime() }
        window.rootViewController = controller
        controller.view.layoutIfNeeded()
        var paperAt: CFTimeInterval?
        let usable = await wait(60) {
            if paperAt == nil, controller.liveCanvasCount > 0, controller.isPaperDrawn { paperAt = CACurrentMediaTime() }
            return inkReadyAt != nil && paperAt != nil
        }
        XCTAssertTrue(usable, "the first page never became usable")
        if let inkReadyAt, let paperAt {
            collected.inkReadyMs.append((inkReadyAt - openStart) * 1000)
            collected.pageDrawnMs.append((paperAt - openStart) * 1000)
            collected.usableMs.append((max(inkReadyAt, paperAt) - openStart) * 1000)
        }
        collected.openPeak.append(meter.peak)
        XCTAssertEqual(document.pages.count, pageCount)

        var numberOf: [UUID: Int] = [:]
        for (index, page) in document.pages.enumerated() {
            if case .pdf(_, let original) = page.background { numberOf[page.id] = original + 1 } else { numberOf[page.id] = -(index + 1) }
        }
        let layouts = (1...pageCount).map(PDFBenchPage.layout)
        let distant = pageCount * 3 / 4 + 1
        let others = [PDFBenchPage.Kind.landscape, .rotated90, .rotated270, .rotated180].compactMap { kind in layouts.first { $0.kind == kind && $0.number > 1 }?.number }
        let annotated = [1, distant] + others.sorted(by: >)

        meter.reset()
        var pageIDs: [Int: UUID] = [:]
        for (id, number) in numberOf { pageIDs[number] = id }
        for number in annotated {
            let index = document.index(of: try XCTUnwrap(pageIDs[number])) ?? 0
            let jumpStart = CACurrentMediaTime()
            if number != 1 { controller.scrollToPage(index) }
            let landed = await wait(30) { controller.canvas(forPage: index)?.isLoaded == true && controller.isPaperDrawn }
            let elapsed = milliseconds(since: jumpStart)
            if number == distant { collected.jumpFarMs.append(elapsed) } else if number != 1 { collected.jumpOtherMs.append(elapsed) }
            let canvas = try XCTUnwrap(controller.canvas(forPage: index))
            XCTAssertTrue(landed, "page \(number) never became ready for ink")
            stage(PDFBenchFixture.annotationStrokes(for: layouts[number - 1].displaySize), on: canvas)
        }
        collected.editPeak.append(meter.peak)
        for number in annotated {
            let strokes = document.loadedInk(pageIDs[number]!)?.strokes.count ?? 0
            collected.kept.record(strokes == 2, "run \(run + 1): page \(number) held \(strokes) of its 2 strokes in the document before export")
        }

        let moves = [(2, pageCount - 11), (pageCount / 2, 4), (pageCount - 2, 0), (pageCount / 3, 7)]
        var model = Array(1...pageCount)
        for (from, to) in moves {
            document.movePage(from: from, to: to)
            model.insert(model.remove(at: from), at: to)
        }
        let appOrder = document.pages.compactMap { numberOf[$0.id] }
        collected.reorder.record(appOrder == model, "run \(run + 1): the document's page order after the moves differed from the order the moves should give")
        try? await Task.sleep(for: .milliseconds(300))

        meter.reset()
        let exportStart = CACurrentMediaTime()
        let input = NotebookExporter.Input(document: document)
        let exported = try await NotebookExporter.export(input) { _ in }
        collected.exportMs.append(milliseconds(since: exportStart))
        collected.exportPeak.append(meter.peak)
        collected.overallPeak.append(max(collected.readingPeak.last ?? 0, collected.openPeak.last ?? 0, collected.editPeak.last ?? 0, collected.exportPeak.last ?? 0))
        collected.growthMB.append((collected.overallPeak.last ?? 0) - baseline)
        collected.exportMB.append(fileMB(exported))
        defer { try? FileManager.default.removeItem(at: exported.deletingLastPathComponent()) }
        if let keep = ProcessInfo.processInfo.environment["OWLLUNA_BENCH_KEEP"], !keep.isEmpty {
            let folder = URL(fileURLWithPath: keep, isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? FileManager.default.copyItem(at: exported, to: folder.appending(path: "\(kind.rawValue)-run\(run + 1).pdf"))
        }

        window.rootViewController = UIViewController()
        meter.stop()
        _ = try await readBack(exported, expecting: model, annotated: Set(annotated), into: &collected, run: run + 1, layouts: layouts)
    }

    /// Reads the PDF at `url` with both readers and records what each saw. Returns how many pages failed when `source`.
    @discardableResult
    private func readBack(_ url: URL, expecting order: [Int], annotated: Set<Int>, into collected: inout Collected, run: Int = 0, source: Bool = false,
                          layouts: [PDFBenchPage]? = nil) async throws -> Int {
        let layouts = layouts ?? (1...max(order.count, 1)).map(PDFBenchPage.layout)
        var failed = 0
        let prefix = source ? "source" : "run \(run)"
        for engine in PDFBenchReader.Engine.allCases {
            let pages = PDFBenchReader.count(engine, of: url)
            if source {
                collected.source.record(pages == order.count, "\(engine.rawValue) counted \(pages.map(String.init) ?? "no") pages in the fixture, not \(order.count)")
            } else {
                collected.counts.record(pages == order.count, "\(prefix): \(engine.rawValue) counted \(pages.map(String.init) ?? "no") pages, not \(order.count)")
            }
            var seen = 0
            PDFBenchReader.pages(engine, of: url, readsText: !source && url.lastPathComponent.hasPrefix("Bench Text")) { index, read in
                seen += 1
                guard order.indices.contains(index) else { return }
                let number = order[index], expected = layouts[number - 1]
                let verdict = PDFBenchFixture.judge(read, number: number, annotated: annotated.contains(number))
                if source {
                    if !(verdict.order && verdict.orientation) { failed += 1 }
                    return
                }
                collected.order[engine, default: Tally()].record(verdict.order, "\(prefix): \(engine.rawValue) read \(read.number.map { "page \($0)" } ?? "no readable mark") at exported page \(index + 1), where original page \(number) belongs")
                collected.orientation[engine, default: Tally()].record(verdict.orientation,
                    "\(prefix): \(engine.rawValue) showed exported page \(index + 1) (original \(number), \(expected.kind.rawValue)) at \(Int(read.size.width))x\(Int(read.size.height)) pt\(read.number == nil ? " with its mark not upright at the top left" : ""), expected \(Int(expected.displaySize.width))x\(Int(expected.displaySize.height))")
                collected.ink[engine, default: Tally()].record(verdict.ink, "\(prefix): \(engine.rawValue) at exported page \(index + 1) (original \(number)):\(verdict.inkWhy)")
                if let text = read.text, kind(of: url) == .text {
                    collected.text.record(text.contains(PDFBenchFixture.label(number)), "\(prefix): PDFKit found no text \"\(PDFBenchFixture.label(number))\" on exported page \(index + 1)")
                }
            }
            if seen != order.count, !source { collected.counts.record(false, "\(prefix): \(engine.rawValue) could draw \(seen) of \(order.count) pages") }
        }
        return failed
    }

    private func kind(of url: URL) -> PDFBenchFixture.Kind { url.lastPathComponent.hasPrefix("Bench Text") ? .text : .scan }

    private func report(_ kind: PDFBenchFixture.Kind, source: URL, _ c: Collected) {
        let area = BenchReport.Area.pdf
        let prefix = kind.rawValue
        let pages = kind.pageCount
        let layouts = (1...pages).map(PDFBenchPage.layout)
        let sideways = layouts.filter { $0.rotation != 0 }.count, landscape = layouts.filter { $0.kind == .landscape }.count
        let base: [String: String] = [
            "fixture": kind == .text ? "text-heavy PDF" : "image-heavy scan", "pages": "\(pages)", "runs": "\(Self.runs)",
            "layout": "\(landscape) landscape pages, \(sideways) pages with /Rotate", "export": "NotebookExporter defaults (paper, sharper, searchable)",
        ]
        func with(_ extra: [String: String]) -> [String: String] { base.merging(extra) { _, new in new } }

        BenchReport.value(area, "\(prefix)-file-size", "\(kind.title): file size", unit: "MB", samples: [fileMB(source)], conditions: base)
        BenchReport.value(area, "\(prefix)-page-count", "\(kind.title): page count", unit: "pages", samples: [Double(pages)], conditions: base)
        BenchReport.timing(area, "\(prefix)-import", "\(kind.title): import", samples: c.importMs,
                           conditions: with(["start": "importPDF called", "stop": "notebook written and indexed; background text reading not included"]))
        BenchReport.timing(area, "\(prefix)-search-ready", "\(kind.title): time after import until every page has been read for search", samples: c.readingMs,
                           conditions: with(["start": "importPDF returned", "stop": "a text file exists for every page", "polling": "10 ms",
                                             "limit": "\(Int(Self.readInFullLimit)) s, then the run moves on", "runs unfinished": "\(c.readingUnfinished)"]))
        BenchReport.timing(area, "\(prefix)-read-in-full", "\(kind.title): time after import until every page has its careful reading", samples: c.readInFullMs,
                           conditions: with(["start": "importPDF returned", "stop": "every page's text is stamped as read in full, not quickly",
                                             "limit": "\(Int(Self.readInFullLimit)) s, then the run moves on", "runs unfinished": "\(c.readInFullUnfinished)"]))
        BenchReport.timing(area, "\(prefix)-open-ink-ready", "\(kind.title): open to first page ready for ink", samples: c.inkReadyMs,
                           conditions: with(["start": "NotebookDocument.open called", "stop": "first page's canvas loaded (onFirstInk)", "reading": "finished before opening"]))
        BenchReport.timing(area, "\(prefix)-open-page-drawn", "\(kind.title): open to first page drawn", samples: c.pageDrawnMs,
                           conditions: with(["start": "NotebookDocument.open called", "stop": "paper tiles of the pages in view drawn", "polling": "2 ms"]))
        BenchReport.timing(area, "\(prefix)-open-usable", "\(kind.title): open to first page usable", samples: c.usableMs,
                           conditions: with(["start": "NotebookDocument.open called", "stop": "later of ink-ready and page-drawn", "reading": "finished before opening"]))
        BenchReport.timing(area, "\(prefix)-jump-distant", "\(kind.title): jump to a distant page", samples: c.jumpFarMs,
                           conditions: with(["start": "scrollToPage called", "stop": "page's canvas loaded and paper drawn", "from": "page 1", "to": "page \(pages * 3 / 4 + 1)"]))
        BenchReport.timing(area, "\(prefix)-jump-other", "\(kind.title): jump to the other annotated pages", samples: c.jumpOtherMs,
                           conditions: with(["start": "scrollToPage called", "stop": "page's canvas loaded and paper drawn"]))
        BenchReport.timing(area, "\(prefix)-export", "\(kind.title): export", samples: c.exportMs,
                           conditions: with(["start": "NotebookExporter.Input made from the open document", "stop": "export returned the PDF's URL", "annotated pages": "6"]))
        BenchReport.value(area, "\(prefix)-export-size", "\(kind.title): exported file size", unit: "MB", samples: c.exportMB, conditions: base)
        BenchReport.value(area, "\(prefix)-memory-baseline", "\(kind.title): memory before the run", unit: "MB", samples: c.baselineMB,
                          conditions: with(["measure": "phys_footprint of the test process, after the fixture was made"]))
        BenchReport.value(area, "\(prefix)-memory-peak-import", "\(kind.title): peak memory during import", unit: "MB", samples: c.importPeak,
                          conditions: with(["measure": "phys_footprint, sampled every 20 ms"]))
        BenchReport.value(area, "\(prefix)-memory-peak-reading", "\(kind.title): peak memory from import until every page was read in full", unit: "MB",
                          samples: c.readingPeak, conditions: with(["measure": "phys_footprint, sampled every 20 ms"]))
        BenchReport.value(area, "\(prefix)-memory-peak-open", "\(kind.title): peak memory during open", unit: "MB", samples: c.openPeak,
                          conditions: with(["measure": "phys_footprint, sampled every 20 ms"]))
        BenchReport.value(area, "\(prefix)-memory-peak-annotate", "\(kind.title): peak memory while jumping and annotating", unit: "MB", samples: c.editPeak,
                          conditions: with(["measure": "phys_footprint, sampled every 20 ms"]))
        BenchReport.value(area, "\(prefix)-memory-peak-export", "\(kind.title): peak memory during export", unit: "MB", samples: c.exportPeak,
                          conditions: with(["measure": "phys_footprint, sampled every 20 ms"]))
        BenchReport.value(area, "\(prefix)-memory-peak", "\(kind.title): peak memory over the whole run", unit: "MB", samples: c.overallPeak,
                          conditions: with(["measure": "highest of the phase peaks"]))
        BenchReport.value(area, "\(prefix)-memory-growth", "\(kind.title): peak memory above the start of the run", unit: "MB", samples: c.growthMB,
                          conditions: with(["measure": "overall peak minus the memory before the run; run 1 starts clean, later runs start with what earlier ones left"]))

        BenchReport.check(area, "\(prefix)-check-source", "\(kind.title): the fixture reads back as made", successes: c.source.successes, attempts: c.source.attempts,
                          failures: c.source.failures, conditions: with(["readers": "CGPDFDocument, PDFKit"]))
        BenchReport.check(area, "\(prefix)-check-reorder", "\(kind.title): pages moved as asked", successes: c.reorder.successes, attempts: c.reorder.attempts,
                          failures: c.reorder.failures, conditions: with(["moves": "4 single-page moves"]))
        BenchReport.check(area, "\(prefix)-check-ink-kept", "\(kind.title): annotated pages kept both strokes until export", successes: c.kept.successes, attempts: c.kept.attempts,
                          failures: c.kept.failures, conditions: base)
        BenchReport.check(area, "\(prefix)-check-page-count", "\(kind.title): exported page count", successes: c.counts.successes, attempts: c.counts.attempts,
                          failures: c.counts.failures, conditions: with(["readers": "CGPDFDocument, PDFKit", "attempt": "one reader, one run"]))
        for engine in PDFBenchReader.Engine.allCases {
            let key = engine == .cgpdf ? "cgpdf" : "pdfkit"
            let readers = ["reader": engine.rawValue]
            let order = c.order[engine] ?? Tally(), orientation = c.orientation[engine] ?? Tally(), ink = c.ink[engine] ?? Tally()
            BenchReport.check(area, "\(prefix)-check-order-\(key)", "\(kind.title): page order after the moves, read with \(engine.rawValue)", successes: order.successes,
                              attempts: order.attempts, failures: order.failures, conditions: with(readers.merging(["attempt": "one exported page, one run", "method": "coded mark read from rendered pixels"]) { _, n in n }))
            BenchReport.check(area, "\(prefix)-check-orientation-\(key)", "\(kind.title): page orientation, read with \(engine.rawValue)", successes: orientation.successes,
                              attempts: orientation.attempts, failures: orientation.failures,
                              conditions: with(readers.merging(["attempt": "one exported page, one run", "method": "shown size and an upright mark at the top left"]) { _, n in n }))
            BenchReport.check(area, "\(prefix)-check-annotations-\(key)", "\(kind.title): annotation placement, read with \(engine.rawValue)", successes: ink.successes,
                              attempts: ink.attempts, failures: ink.failures,
                              conditions: with(readers.merging(["attempt": "one exported page, one run", "method": "colour bars found in rendered pixels, within 6 pt of where drawn; no ink on other pages"]) { _, n in n }))
        }
        if kind == .text {
            BenchReport.check(area, "\(prefix)-check-text-pdfkit", "\(kind.title): page text survives export, read with PDFKit", successes: c.text.successes,
                              attempts: c.text.attempts, failures: c.text.failures, conditions: with(["attempt": "one exported page, one run"]))
        }
    }
}
