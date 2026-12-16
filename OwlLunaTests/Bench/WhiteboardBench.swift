import XCTest
import PencilKit
@testable import OwlLuna

/// Whiteboard navigation: pans and pinches between handwriting and pictures far apart on a board, then comes back to where it began.
@MainActor
final class WhiteboardBench: XCTestCase {
    private let start = CGPoint(x: 20_000, y: 20_000)
    private let near = CGPoint(x: 26_000, y: 20_000)
    private let far = CGPoint(x: 32_000, y: 32_000)
    private let clusters = [CGPoint(x: 20_000, y: 20_000), CGPoint(x: 26_000, y: 20_000), CGPoint(x: 8_000, y: 8_000),
                            CGPoint(x: 32_000, y: 32_000), CGPoint(x: 8_000, y: 32_000), CGPoint(x: 32_000, y: 8_000)]
    private let pictures = [CGPoint(x: 20_000, y: 20_700), CGPoint(x: 14_000, y: 20_000), CGPoint(x: 26_000, y: 20_700), CGPoint(x: 32_000, y: 32_700)]
    private let strokesPerCluster = 300
    private let rounds = 3
    /// Screen points a second while panning.
    private let panSpeed: CGFloat = 3000

    private var editor: BenchEditor!
    private var gaps = BenchGapMonitor()
    private var panBlocks: [Double] = [], zoomBlocks: [Double] = [], zoomEnds: [Double] = []
    private var sharpIn: [Double] = [], sharpOut: [Double] = []
    private var untimed: [String] = [], blankStops: [String] = []
    private var stops = 0

    func testPanningAndZoomingBetweenThingsFarApart() async throws {
        try BenchReport.skipUnlessOn()
        let url = FileManager.default.temporaryDirectory.appending(path: "bench-board-\(UUID().uuidString)", directoryHint: .isDirectory)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let root = StorageRoot(url: url)
        let (id, board) = try await writeBoard(root: root)
        editor = try await BenchEditor.open(id, root: root, in: self)
        XCTAssertEqual(editor.controller.openBoardID, board.id)
        let originalInk = StrokeSignature.of(editor.document.loadedInk(board.id))
        let originalItems = editor.document.pages[0].items

        try await goTo(start, zoom: 1)
        await settle()
        let before = try snapshot()

        gaps.start()
        for _ in 0..<4 {
            try await pinch(to: 2.5)
            try await pinch(to: 1)
        }
        gaps.stop()
        try await goTo(start, zoom: 1)

        var returned: [String] = [], inkKept: [String] = [], picturesKept: [String] = [], screen: [String] = []
        for round in 1...rounds {
            gaps.start()
            try await pan(to: near)
            try await pinch(to: Whiteboard.minimumZoom)
            try await pan(to: far)
            try await pinch(to: 5)
            try await pinch(to: 1)
            try await pinch(to: Whiteboard.minimumZoom)
            try await pan(to: start)
            try await pinch(to: 1)
            gaps.stop()
            try await goTo(start, zoom: 1)
            await settle()
            checkInkShown("Round \(round), back at the start at 1x")

            let middle = try XCTUnwrap(editor.controller.visibleCenter(ofPage: 0))
            if hypot(middle.x - start.x, middle.y - start.y) > 2 || abs(editor.controller.zoom - 1) > 0.001 {
                returned.append("Round \(round) came back to \(Int(middle.x)), \(Int(middle.y)) at \(editor.controller.zoom)x.")
            }
            let ink = StrokeSignature.of(editor.document.loadedInk(board.id)), shown = StrokeSignature.of(editor.controller.canvas(forPage: 0)?.ink)
            if ink != originalInk || shown != originalInk {
                inkKept.append("Round \(round): the document holds \(ink.count) strokes and the canvas \(shown.count), of \(originalInk.count); \(Set(originalInk).subtracting(shown).count) are missing or moved on the canvas.")
            }
            picturesKept += try picturesOutOfPlace(originalItems, round: round)
            let after = try snapshot()
            let changed = difference(before, after)
            if changed > 0.005 { screen.append("Round \(round): \(String(format: "%.2f", changed * 100))% of the screen differs from the start.") }
        }

        var conditions = BenchHost.conditions
        conditions["board"] = "40,000 pt square whiteboard, dotted"
        conditions["objects"] = "\(clusters.count * strokesPerCluster) strokes in \(clusters.count) groups of \(strokesPerCluster), \(pictures.count) pictures (1600x1200 JPEG shown 480x360 pt)"
        conditions["zoom levels"] = "first 1x to 2.5x and back four times at the start; then 1x, 0.15x, 5x, 1x, 0.15x, 1x each round"
        conditions["route"] = "pan 6,000 pt at 1x, out to 0.15x, pan 17,000 pt, in to 5x, out to 1x and 0.15x, pan back 17,000 pt, in to 1x"
        conditions["driving"] = "contentOffset and zoomScale set every 1/60 s; pan \(Int(panSpeed)) pt/s on screen; pinch 0.6 s"
        conditions["rounds"] = "\(rounds)"
        BenchReport.timing(.whiteboard, "longest-block-pan", "Longest main-thread block in each pan", samples: panBlocks, conditions: conditions)
        BenchReport.timing(.whiteboard, "longest-block-zoom", "Longest main-thread block in each pinch, its end included", samples: zoomBlocks, conditions: conditions)
        BenchReport.timing(.whiteboard, "zoom-end-sync", "Time the end of a pinch holds the main thread while the board is laid out at the new scale", samples: zoomEnds, conditions: conditions)
        BenchReport.timing(.whiteboard, "ink-sharp-after-zoom-in", "From the end of a pinch in until the board's canvas has drawn what it shows at the new scale", samples: sharpIn, conditions: conditions)
        BenchReport.timing(.whiteboard, "ink-sharp-after-zoom-out", "From the end of a pinch out until the board's canvas has drawn what it shows at the new scale", samples: sharpOut, conditions: conditions)
        BenchReport.check(.whiteboard, "ink-sharp-timed", "The ink in the middle of the screen settled within 3 s of each pinch ending, so it could be timed",
                          successes: sharpIn.count + sharpOut.count, attempts: sharpIn.count + sharpOut.count + untimed.count, failures: untimed, conditions: conditions)
        BenchReport.check(.whiteboard, "ink-drawn-at-stops", "After each pinch, and back at the start, the canvas shows at least 90% of the ink PencilKit draws for that part of the board",
                          successes: stops - blankStops.count, attempts: stops, failures: blankStops, conditions: conditions)
        BenchReport.check(.whiteboard, "returned-to-start", "The board comes back to the starting point at 1x", successes: rounds - returned.count, attempts: rounds, failures: returned, conditions: conditions)
        BenchReport.check(.whiteboard, "ink-in-place", "Every stroke is still there with the same points, in the document and on the canvas", successes: rounds - inkKept.count, attempts: rounds, failures: inkKept, conditions: conditions)
        BenchReport.check(.whiteboard, "pictures-in-place", "Every picture is shown, drawn, and at its saved centre and size", successes: rounds - Set(picturesKept.map { $0.prefix(8) }).count, attempts: rounds, failures: picturesKept, conditions: conditions)
        BenchReport.check(.whiteboard, "screen-matches-start", "The screen at the start point looks as it did before the round (under 0.5% of pixels differ)", successes: rounds - screen.count, attempts: rounds, failures: screen, conditions: conditions)
    }

    // MARK: Fixture

    private func writeBoard(root: StorageRoot) async throws -> (UUID, NotebookPage) {
        var board = NotebookPage.board(template: .dotted, color: .white)
        let manifestID = UUID()
        let package = NotebookPackage(root: root, id: manifestID)
        var rng = SplitMix64(state: 11)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        var items: [PageItem] = []
        for (index, center) in pictures.enumerated() {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1200), format: format).image { context in
                UIColor(hue: CGFloat(index) / 4, saturation: 0.3, brightness: 0.95, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: 0, width: 1600, height: 1200))
                for _ in 0..<200 {
                    UIColor(hue: .random(in: 0...1, using: &rng), saturation: 0.6, brightness: 0.7, alpha: 1).setFill()
                    context.fill(CGRect(x: .random(in: 0...1500, using: &rng), y: .random(in: 0...1100, using: &rng), width: 100, height: 80))
                }
            }
            let source = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).jpg")
            try XCTUnwrap(image.jpegData(compressionQuality: 0.85)).write(to: source)
            let file = try await package.importAsset(from: source, ext: "jpg")
            try? FileManager.default.removeItem(at: source)
            items.append(PageItem(content: .image(file: file), center: center, size: CGSize(width: 480, height: 360)))
        }
        board.items = items
        var strokes: [PKStroke] = []
        for center in clusters {
            let written = V2StressFixture.handwriting(count: strokesPerCluster, pageSize: PageSize.letter.points, rng: &rng)
            let bounds = PKDrawing(strokes: written).bounds
            let shift = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
            strokes += written.map { stroke in
                let points = stroke.path.map { point in
                    PKStrokePoint(location: CGPoint(x: point.location.x + shift.x, y: point.location.y + shift.y), timeOffset: point.timeOffset, size: point.size,
                                  opacity: point.opacity, force: point.force, azimuth: point.azimuth, altitude: point.altitude)
                }
                return PKStroke(ink: stroke.ink, path: PKStrokePath(controlPoints: points, creationDate: stroke.path.creationDate))
            }
        }
        let manifest = NotebookManifest(id: manifestID, title: "Board", defaults: PageDefaults(template: .dotted, paperColor: .white, pageSize: .letter), pages: [board])
        try await package.create(manifest)
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [board.id: PKDrawing(strokes: strokes)]))
        return (manifestID, board)
    }

    // MARK: Moving about

    private var scale: CGFloat {
        get throws {
            let rect = try XCTUnwrap(editor.controller.visibleRect(ofPage: 0))
            return editor.controller.view.bounds.width / rect.width
        }
    }

    /// Moves the scroll so `point` of the board is in the middle of what shows.
    private func center(on point: CGPoint) throws {
        let scroll = try editor.scrollView
        for _ in 0..<3 {
            let middle = try XCTUnwrap(editor.controller.visibleCenter(ofPage: 0)), s = try scale
            let delta = CGPoint(x: (point.x - middle.x) * s, y: (point.y - middle.y) * s)
            if abs(delta.x) < 0.25, abs(delta.y) < 0.25 { return }
            scroll.contentOffset = CGPoint(x: scroll.contentOffset.x + delta.x, y: scroll.contentOffset.y + delta.y)
        }
    }

    private func goTo(_ point: CGPoint, zoom: CGFloat) async throws {
        if abs(editor.controller.zoom - zoom) > 0.001 { editor.controller.setZoom(zoom) }
        try center(on: point)
        await BenchEditor.pause(0.1)
    }

    private func pan(to target: CGPoint) async throws {
        gaps.reset()
        let from = try XCTUnwrap(editor.controller.visibleCenter(ofPage: 0)), s = try scale
        let distance = hypot(target.x - from.x, target.y - from.y) * s
        let steps = max(Int((distance / panSpeed * 60).rounded(.up)), 1)
        let scroll = try editor.scrollView
        var last = CGPoint(x: from.x * s, y: from.y * s)
        for step in 1...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let next = CGPoint(x: (from.x + (target.x - from.x) * t) * s, y: (from.y + (target.y - from.y) * t) * s)
            scroll.contentOffset = CGPoint(x: scroll.contentOffset.x + next.x - last.x, y: scroll.contentOffset.y + next.y - last.y)
            last = next
            await BenchEditor.pause(1.0 / 60)
        }
        await BenchEditor.pause(0.1)
        panBlocks.append(gaps.longest * 1000)
    }

    /// A pinch about the middle of the screen to `zoom`, in 36 steps, then its end as UIKit reports it, and the wait for sharp ink.
    /// The block is taken before the bench compares its snapshots, which holds the main thread itself.
    private func pinch(to zoom: CGFloat) async throws {
        gaps.reset()
        let scroll = try editor.scrollView
        let middle = try XCTUnwrap(editor.controller.visibleCenter(ofPage: 0))
        let from = editor.controller.zoom, steps = 36
        editor.controller.scrollViewWillBeginZooming(scroll, with: nil)
        for step in 1...steps {
            let t = CGFloat(step) / CGFloat(steps)
            scroll.zoomScale = pow(zoom / from, t)
            try center(on: middle)
            await BenchEditor.pause(1.0 / 60)
        }
        let ended = CACurrentMediaTime()
        editor.controller.scrollViewDidEndZooming(scroll, with: nil, atScale: scroll.zoomScale)
        zoomEnds.append((CACurrentMediaTime() - ended) * 1000)
        try center(on: middle)
        let (frames, settled) = try await inkFrames(since: ended)
        zoomBlocks.append(gaps.longest * 1000)
        let name = "At \(Int(middle.x)), \(Int(middle.y)) after \(String(format: "%.2f", from))x to \(String(format: "%.2f", zoom))x"
        switch sharpTime(frames, settled: settled) {
        case .success(let ms): zoom > from ? sharpIn.append(ms) : sharpOut.append(ms)
        case .failure(let why): untimed.append("\(name): \(why.text)")
        }
        checkInkShown(name)
        await BenchEditor.pause(0.1)
    }

    /// Waits for the paper to be drawn where the board now is, and for the ink to settle.
    private func settle() async {
        for _ in 0..<100 where !editor.controller.isPaperDrawn { await BenchEditor.pause(0.05) }
        await BenchEditor.pause(1)
    }

    /// A stop fails when over 10% of the 8-pixel blocks inked in PencilKit's own picture have no ink on screen in or beside them.
    private func checkInkShown(_ place: String) {
        stops += 1
        guard let canvas = editor.controller.canvas(forPage: 0) else { return blankStops.append("\(place): no canvas.") }
        guard let (shown, expected, width) = try? gaps.excluding({ try inkInView(canvas) }) else { return blankStops.append("\(place): no snapshot.") }
        let block = 8, columns = width / block, rows = shown.count / width / block
        func inked(_ pixels: [UInt8]) -> [Bool] {
            var cells = [Bool](repeating: false, count: columns * rows)
            for row in 0..<rows * block {
                for column in 0..<columns * block where pixels[row * width + column] < 230 { cells[(row / block) * columns + column / block] = true }
            }
            return cells
        }
        let have = inked(shown), want = inked(expected)
        var wanted = 0, missing = 0
        for row in 0..<rows {
            for column in 0..<columns where want[row * columns + column] {
                wanted += 1
                let near = (max(row - 1, 0)...min(row + 1, rows - 1)).contains { r in (max(column - 1, 0)...min(column + 1, columns - 1)).contains { have[r * columns + $0] } }
                if !near { missing += 1 }
            }
        }
        if wanted == 0 {
            let zoom = canvas.zoomScale, b = canvas.bounds
            let view = CGRect(x: b.minX / zoom, y: b.minY / zoom, width: b.width / zoom, height: b.height / zoom)
            if canvas.drawing.strokes.contains(where: { $0.renderBounds.intersects(view) }) {
                blankStops.append("\(place): strokes are in view but PencilKit's own picture of them is blank, so nothing could be compared.")
            }
            return
        }
        guard Double(missing) > 0.1 * Double(wanted) else { return }
        blankStops.append("\(place): \(missing * 100 / wanted)% of the ink in view is not drawn\(canvas.hasBlankInkTile ? ", and PencilKit has a blank tile over strokes" : "").")
    }

    /// The canvas's layers as they are now, and PencilKit's own picture of the same part of the board, both in brightness at 1 pixel a point.
    private func inkInView(_ canvas: PageCanvasView) throws -> ([UInt8], [UInt8], Int) {
        let bounds = canvas.bounds, zoom = canvas.zoomScale
        let rect = CGRect(x: bounds.minX / zoom, y: bounds.minY / zoom, width: bounds.width / zoom, height: bounds.height / zoom)
        var expected = UIImage()
        canvas.traitCollection.performAsCurrent { expected = canvas.drawing.image(from: rect, scale: zoom) }
        return (try gray(bounds.size) { context in
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            canvas.layer.render(in: context)
        }, try gray(bounds.size) { _ in expected.draw(in: CGRect(origin: .zero, size: bounds.size)) }, Int(bounds.width))
    }

    private func gray(_ size: CGSize, scale: CGFloat = 1, _ draw: (CGContext) -> Void) throws -> [UInt8] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            draw(context.cgContext)
        }
        let cgImage = try XCTUnwrap(image.cgImage)
        let width = cgImage.width, height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels
    }

    private struct Unsharp: Error { let text: String }

    /// A snapshot every frame for 3 s from `ended`, and the settled one 0.5 s later.
    private func inkFrames(since ended: CFTimeInterval) async throws -> ([(time: Double, pixels: [UInt8])], [UInt8]) {
        var frames: [(time: Double, pixels: [UInt8])] = []
        while CACurrentMediaTime() - ended < 3 {
            let time = (CACurrentMediaTime() - ended) * 1000
            frames.append((time, try gaps.excluding { try inkSnapshot() }))
            await BenchEditor.pause(1.0 / 60)
        }
        await BenchEditor.pause(0.5)
        return (frames, try gaps.excluding { try inkSnapshot() })
    }

    /// Sharp from the first frame after which every snapshot matches the settled one: changed pixels under 5% of the ink pixels.
    private func sharpTime(_ frames: [(time: Double, pixels: [UInt8])], settled: [UInt8]) -> Result<Double, Unsharp> {
        let ink = settled.filter { $0 < 230 }.count
        guard ink >= 100 else { return .failure(Unsharp(text: "no ink drawn in the middle of the screen to time (\(ink) pixels).")) }
        var first = frames.count
        for index in frames.indices.reversed() {
            guard Double(changedPixels(frames[index].pixels, settled)) < 0.05 * Double(ink) else { break }
            first = index
        }
        guard first < frames.count else { return .failure(Unsharp(text: "the ink was still changing 3 s after the pinch ended.")) }
        return .success(frames[first].time)
    }

    /// Pixels whose brightness differs by over 15%.
    private func changedPixels(_ a: [UInt8], _ b: [UInt8]) -> Int {
        a.withUnsafeBufferPointer { a in
            b.withUnsafeBufferPointer { b in
                var changed = 0
                for index in 0..<min(a.count, b.count) where abs(Int(a[index]) - Int(b[index])) > 38 { changed += 1 }
                return changed
            }
        }
    }

    /// The brightness of the canvas's layers as they are now, tiles and all, over white, in a 160 pt square about the middle of the screen at the screen's scale.
    private func inkSnapshot() throws -> [UInt8] {
        let canvas = try XCTUnwrap(editor.controller.canvas(forPage: 0))
        let middle = canvas.convert(CGPoint(x: editor.controller.view.bounds.midX, y: editor.controller.view.bounds.midY), from: editor.controller.view)
        let crop = CGRect(x: middle.x - 80, y: middle.y - 80, width: 160, height: 160)
        return try gray(crop.size, scale: editor.window.screen.scale) { context in
            context.translateBy(x: -crop.minX, y: -crop.minY)
            canvas.layer.render(in: context)
        }
    }

    // MARK: Checks

    private func picturesOutOfPlace(_ items: [PageItem], round: Int) throws -> [String] {
        let slot = try XCTUnwrap(slots(in: editor.controller.view).first { $0.page.id == editor.document.pages[0].id })
        let s = try scale
        var problems: [String] = []
        for item in items {
            guard let view = slot.itemViews[item.id], view.superview === slot else {
                problems.append("Round \(round): the picture at \(Int(item.center.x)), \(Int(item.center.y)) has no view.")
                continue
            }
            let center = CGPoint(x: view.center.x / s, y: view.center.y / s)
            let size = CGSize(width: view.bounds.width / s, height: view.bounds.height / s)
            if hypot(center.x - item.center.x, center.y - item.center.y) > 1 || abs(size.width - item.size.width) > 1 || abs(size.height - item.size.height) > 1 {
                problems.append("Round \(round): the picture saved at \(Int(item.center.x)), \(Int(item.center.y)) is shown at \(Int(center.x)), \(Int(center.y)), \(Int(size.width))x\(Int(size.height)).")
            } else if view.shownPicture == nil, hypot(item.center.x - start.x, item.center.y - start.y) < 2000 {
                problems.append("Round \(round): the picture at \(Int(item.center.x)), \(Int(item.center.y)) is in view but not drawn.")
            }
        }
        return problems
    }

    private func slots(in view: UIView) -> [PageSlotView] {
        (view as? PageSlotView).map { [$0] } ?? view.subviews.flatMap(slots)
    }

    private func snapshot() throws -> [UInt8] {
        let view = editor.controller.view!
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
            _ = view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let cgImage = try XCTUnwrap(image.cgImage)
        let width = cgImage.width, height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels
    }

    /// The share of pixels whose brightness differs by more than a tenth.
    private func difference(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 1 }
        var changed = 0
        for index in stride(from: 0, to: a.count, by: 4) {
            let la = 0.299 * Double(a[index]) + 0.587 * Double(a[index + 1]) + 0.114 * Double(a[index + 2])
            let lb = 0.299 * Double(b[index]) + 0.587 * Double(b[index + 1]) + 0.114 * Double(b[index + 2])
            if abs(la - lb) > 25.5 { changed += 1 }
        }
        return Double(changed) / Double(a.count / 4)
    }
}
