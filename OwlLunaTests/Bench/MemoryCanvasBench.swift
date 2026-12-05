import XCTest
import PencilKit
@testable import OwlLuna

/// Memory and canvas recycling: scrolls the heavy notebook down and back at 1× and 5×, then goes back to page 2 and undoes a stroke there.
@MainActor
final class MemoryCanvasBench: XCTestCase {
    private let pages = 100
    private let revisited = 1

    private struct Pass {
        var peak = 0.0
        var live = 0
        var recycled = false
        var released = false
        var steps = 0
    }

    func testScrollingTheHeavyNotebookAndUndoingOnARecycledPage() async throws {
        try BenchReport.skipUnlessOn()
        let url = FileManager.default.temporaryDirectory.appending(path: "bench-memory-\(UUID().uuidString)", directoryHint: .isDirectory)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let root = StorageRoot(url: url)
        let id = try await V2StressFixture.write(pages: pages, strokes: { $0 == 0 ? 1000 : 500 }, root: root)
        await BenchEditor.pause(0.5)
        let beforeOpen = V2StressFixture.footprintMB()
        let editor = try await BenchEditor.open(id, root: root, in: self)
        let afterOpen = V2StressFixture.footprintMB()
        editor.document.undoManager.groupsByEvent = false
        let page = editor.document.pages[revisited].id

        var conditions = BenchHost.conditions
        conditions["pages"] = "\(pages)"
        conditions["strokes"] = "1,000 on page 1, 500 on each other page, 50,500 in all"
        conditions["fixture"] = "V2StressFixture, narrow ruled Letter pages"
        conditions["scroll"] = "0.6 of the viewport every 30 ms, top to bottom and back"
        BenchReport.value(.memoryCanvas, "footprint-before-open", "Memory before the notebook opens", unit: "MB", samples: [beforeOpen], conditions: conditions)
        BenchReport.value(.memoryCanvas, "footprint-after-open", "Memory with the notebook open at page 1", unit: "MB", samples: [afterOpen], conditions: conditions)

        var inkChecks: [String] = [], undoChecks: [String] = [], recycleChecks: [String] = []
        var attempts = 0

        for (zoom, passes) in [(CGFloat(1), 3), (CGFloat(5), 2)] {
            let label = "\(Int(zoom))x"
            editor.controller.setZoom(zoom)
            editor.controller.scrollToPage(revisited)
            await BenchEditor.pause(0.5)
            let probe = try await writeProbe(editor, page: page, y: zoom == 1 ? 70 : 110)
            editor.controller.scrollToPage(0)
            await BenchEditor.pause(0.3)

            var peaks: [Double] = [], after: [Double] = [], live: [Double] = [], held: [Double] = []
            var recycled = true, released = false
            for _ in 0..<passes {
                let pass = await scrollDownAndBack(editor, page: page)
                await BenchEditor.pause(1)
                peaks.append(pass.peak)
                after.append(V2StressFixture.footprintMB())
                live.append(Double(pass.live))
                held.append(Double(editor.document.pages.filter { editor.document.loadedInk($0.id) != nil }.count))
                recycled = recycled && pass.recycled
                released = released || pass.released
            }
            var passConditions = conditions
            passConditions["zoom"] = label
            passConditions["passes"] = "\(passes)"
            BenchReport.value(.memoryCanvas, "peak-footprint-\(label)", "Peak memory during each pass at \(label)", unit: "MB", samples: peaks, conditions: passConditions)
            BenchReport.value(.memoryCanvas, "footprint-after-pass-\(label)", "Memory 1 s after each pass at \(label), in pass order", unit: "MB", samples: after, conditions: passConditions)
            BenchReport.value(.memoryCanvas, "live-canvases-max-\(label)", "Most page canvases attached at once in each pass at \(label)", unit: "canvases", samples: live, conditions: passConditions)
            BenchReport.value(.memoryCanvas, "ink-pages-held-\(label)", "Pages whose ink is held in memory after each pass at \(label)", unit: "pages", samples: held, conditions: passConditions)

            attempts += 1
            if !recycled { recycleChecks.append("At \(label), page 2 kept its canvas through a pass.") }
            try await revisitAndUndo(editor, page: page, probe: probe, label: "\(label), ink \(released ? "reloaded" : "kept in memory")",
                                     inkChecks: &inkChecks, undoChecks: &undoChecks)
        }

        // Once more after a memory warning, so page 2's ink has to come back from disk.
        editor.controller.setZoom(1)
        editor.controller.scrollToPage(revisited)
        await BenchEditor.pause(0.5)
        let probe = try await writeProbe(editor, page: page, y: 150)
        editor.controller.scrollToPage(60)
        await BenchEditor.pause(0.5)
        editor.controller.didReceiveMemoryWarning()
        attempts += 1
        if editor.controller.canvas(forPage: revisited) != nil { recycleChecks.append("After the memory warning, page 2 kept its canvas.") }
        if editor.document.loadedInk(page) != nil { recycleChecks.append("After the memory warning, page 2's ink was still in memory.") }
        try await revisitAndUndo(editor, page: page, probe: probe, label: "1x after a memory warning", inkChecks: &inkChecks, undoChecks: &undoChecks)

        var checkConditions = conditions
        checkConditions["attempts"] = "1x after 3 passes, 5x after 2 passes, 1x after a memory warning"
        BenchReport.check(.memoryCanvas, "canvas-recycled", "Page 2's canvas was recycled before it was revisited",
                          successes: attempts - recycleChecks.count, attempts: attempts, failures: recycleChecks, conditions: checkConditions)
        BenchReport.check(.memoryCanvas, "revisited-ink-matches-saved", "Page 2's ink on its new canvas matches the ink saved on disk",
                          successes: attempts - inkChecks.count, attempts: attempts, failures: inkChecks, conditions: checkConditions)
        BenchReport.check(.memoryCanvas, "undo-after-recycle", "Undo on the revisited page removes the stroke written before it was recycled, and only that",
                          successes: attempts - undoChecks.count, attempts: attempts, failures: undoChecks, conditions: checkConditions)
    }

    /// Writes a stroke on the page and saves, returning the page's strokes before and the new stroke's date.
    private func writeProbe(_ editor: BenchEditor, page: UUID, y: CGFloat) async throws -> (before: [StrokeSignature], created: Date) {
        let before = StrokeSignature.of(editor.document.loadedInk(page))
        let stroke = V2StressFixture.probe(at: CGPoint(x: 80, y: y))
        try editor.write(stroke, onPage: revisited)
        let saved = await editor.document.save()
        XCTAssertTrue(saved)
        return (before, stroke.path.creationDate)
    }

    private func scrollDownAndBack(_ editor: BenchEditor, page: UUID) async -> Pass {
        var pass = Pass()
        let controller = editor.controller
        func step(_ fraction: CGFloat) async -> Bool {
            let before = (try? editor.scrollView.contentOffset) ?? .zero
            controller.scrollBy(viewportFraction: fraction)
            await BenchEditor.pause(0.03)
            pass.steps += 1
            pass.peak = max(pass.peak, V2StressFixture.footprintMB())
            pass.live = max(pass.live, controller.liveCanvasCount)
            if controller.canvas(forPage: revisited) == nil { pass.recycled = true }
            if editor.document.loadedInk(page) == nil { pass.released = true }
            return ((try? editor.scrollView.contentOffset) ?? .zero) != before
        }
        var guardSteps = 0
        while await step(0.6), guardSteps < 5000 { guardSteps += 1 }
        XCTAssertEqual(controller.currentPage, pages - 1, "the pass reaches the last page")
        guardSteps = 0
        while await step(-0.6), guardSteps < 5000 { guardSteps += 1 }
        XCTAssertEqual(controller.currentPage, 0, "and comes back to the first")
        return pass
    }

    private func revisitAndUndo(_ editor: BenchEditor, page: UUID, probe: (before: [StrokeSignature], created: Date), label: String,
                                inkChecks: inout [String], undoChecks: inout [String]) async throws {
        editor.controller.scrollToPage(revisited)
        let deadline = Date.now.addingTimeInterval(10)
        while editor.controller.canvas(forPage: revisited)?.isLoaded != true, Date.now < deadline { await BenchEditor.pause(0.02) }
        guard let canvas = editor.controller.canvas(forPage: revisited), canvas.isLoaded else {
            inkChecks.append("At \(label), page 2's canvas did not load within 10 s.")
            undoChecks.append("At \(label), there was no canvas to undo on.")
            return
        }
        await BenchEditor.pause(0.3)
        let saved: [StrokeSignature]
        if case .ink(let drawing, _) = await editor.document.package.readInk(page) { saved = StrokeSignature.of(drawing) } else { saved = [] }
        let shown = StrokeSignature.of(canvas.ink), held = StrokeSignature.of(editor.document.loadedInk(page))
        if shown != saved || held != saved {
            inkChecks.append("At \(label), the canvas shows \(shown.count) strokes and the document holds \(held.count), against \(saved.count) saved; \(Set(saved).subtracting(shown).count) saved strokes are not shown.")
        }

        guard editor.document.undoManager.canUndo else {
            undoChecks.append("At \(label), there was nothing to undo.")
            return
        }
        editor.document.undoManager.undo()
        await BenchEditor.pause(0.3)
        let after = StrokeSignature.of(editor.document.loadedInk(page)), onCanvas = StrokeSignature.of(editor.controller.canvas(forPage: revisited)?.ink)
        let removed = shown.filter { !after.contains($0) }
        let created = Int64((probe.created.timeIntervalSinceReferenceDate * 1000).rounded())
        if after != probe.before || onCanvas != probe.before || removed.count != 1 || removed.first?.created != created {
            undoChecks.append("At \(label), undo left \(after.count) strokes in the document and \(onCanvas.count) on the canvas, against \(probe.before.count) before the stroke; it removed \(removed.count) strokes.")
        }
        _ = await editor.document.save()
    }
}
