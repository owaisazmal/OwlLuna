import XCTest
import PencilKit
@testable import OwlLuna

/// A page shows only its own ink when its canvas comes from a page that had some, a page of another size above all.
@MainActor
final class ReusedCanvasTests: XCTestCase {
    private let portrait = CGSize(width: 834, height: 1194)

    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.pageFlow) }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private func letter() -> NotebookPage { .template(.blank, color: .white, size: .letter) }

    /// A blank page as tall as a scanned A4 sheet is on a page of letter width.
    private func tall() -> NotebookPage {
        var page = letter()
        page.size = CGSize(width: page.size.width, height: 866)
        return page
    }

    private func open(_ pages: [NotebookPage], flow: PageFlow, at page: Int = 0) async throws -> (NotebookDocument, EditorSession, PageStackController, UIWindow) {
        UserDefaults.standard.set(flow.rawValue, forKey: SettingsKey.pageFlow)
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Reuse", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), pages: pages)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let session = EditorSession(document: document, initialPageID: pages[page].id)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: portrait)
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        for _ in 0..<100 where controller.canvas(forPage: page)?.isLoaded != true { await pause(0.05) }
        return (document, session, controller, window)
    }

    /// Black lines across the page, or down it.
    private func lines(down: Bool = false) -> [PKStroke] {
        (0..<5).map { line in
            let points = stride(from: CGFloat(100), through: 520, by: 8).map { along in
                let across = 150 + CGFloat(line) * 80
                return PKStrokePoint(location: down ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across), timeOffset: 0,
                                     size: CGSize(width: 5, height: 5), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
            }
            return PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSinceNow: Double(line))))
        }
    }

    private func write(_ strokes: [PKStroke], onPage index: Int, of document: NotebookDocument) async {
        let page = document.pages[index].id
        _ = await document.ink(page)
        XCTAssertTrue(document.updateInk([page: PKDrawing(strokes: strokes)], actionName: "Draw"))
    }

    /// What the screen shows of a page: the dark pixels away from `strokes`, and how many points along them show only paper.
    private func screen(_ strokes: [PKStroke], on canvas: PageCanvasView, in window: UIWindow) throws -> (stray: Int, missing: Int) {
        let slot = try XCTUnwrap(canvas.superview)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let cgImage = try XCTUnwrap(image.cgImage)
        let width = cgImage.width, height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        func isDark(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < width, y < height else { return false }
            let i = (y * width + x) * 4
            return Int(pixels[i]) + Int(pixels[i + 1]) + Int(pixels[i + 2]) < 300
        }
        var near = [Bool](repeating: false, count: width * height)
        let scale = canvas.zoomScale, inside = window.bounds.insetBy(dx: 8, dy: 8)
        var missing = 0
        for stroke in strokes {
            for point in stroke.path.interpolatedPoints(by: .distance(2)) {
                let spot = slot.convert(CGPoint(x: point.location.x * scale, y: point.location.y * scale), to: window)
                guard inside.contains(spot) else { continue }
                let x = Int(spot.x), y = Int(spot.y)
                for dy in -7...7 { for dx in -7...7 { near[(y + dy) * width + x + dx] = true } }
                if !(-2...2).contains(where: { dy in (-2...2).contains { dx in isDark(x + dx, y + dy) } }) { missing += 1 }
            }
        }
        let page = slot.convert(slot.bounds, to: window).intersection(window.bounds).insetBy(dx: 6, dy: 6).integral
        guard !page.isNull, page.width >= 1, page.height >= 1 else { return (0, missing) }
        var stray = 0
        for y in Int(page.minY)..<Int(page.maxY) { for x in Int(page.minX)..<Int(page.maxX) where isDark(x, y) && !near[y * width + x] { stray += 1 } }
        return (stray, missing)
    }

    /// Waits up to five seconds for the page to show `strokes` whole and nothing else, and returns what it shows then.
    private func settled(_ strokes: [PKStroke], on canvas: PageCanvasView, in window: UIWindow) async throws -> (stray: Int, missing: Int) {
        var shown = try screen(strokes, on: canvas, in: window)
        for _ in 0..<50 where shown.stray > 0 || shown.missing > 0 {
            await pause(0.1)
            shown = try screen(strokes, on: canvas, in: window)
        }
        return shown
    }

    /// PencilKit's tiles that hold a picture, on the canvases of a page that hold no strokes.
    private func staleTiles(_ canvas: PageCanvasView) -> Int {
        func holders(in view: UIView) -> [UIView] {
            guard NSStringFromClass(type(of: view)) == "PKCanvasAttachmentView" else { return view.subviews.flatMap { holders(in: $0) } }
            return view.subviews
        }
        return canvas.both.filter { $0.drawing.strokes.isEmpty }.reduce(0) { count, canvas in
            count + holders(in: canvas).flatMap { ($0.layer.sublayers ?? []).filter { $0.delegate == nil && $0.contents != nil } }.count
        }
    }

    /// Waits up to three seconds for PencilKit to drop those pictures, and returns how many are left.
    private func staleTiles(_ canvases: [PageCanvasView]) async -> Int {
        for _ in 0..<30 where canvases.contains(where: { staleTiles($0) > 0 }) { await pause(0.1) }
        return canvases.reduce(0) { $0 + staleTiles($1) }
    }

    private func sheet() -> UIImage {
        let size = CGSize(width: 1240, height: 1754)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    func testAScanShowsNoneOfTheInkOfThePageBeforeIt() async throws {
        let (document, session, controller, window) = try await open([letter(), letter()], flow: .single)
        let written = lines()
        await write(written, onPage: 0, of: document)
        let first = try XCTUnwrap(controller.canvas(forPage: 0))
        var shown = try await settled(written, on: first, in: window)
        XCTAssertEqual(shown.missing, 0)

        let scans = try await DocumentScan.pages(from: [sheet()], in: document.package)
        XCTAssertNotEqual(scans[0].size, document.pages[0].size, "a scanned sheet makes a page of its own shape")
        session.insert(scans, at: 1, actionName: "Scan Documents")
        var scan = try XCTUnwrap(controller.canvas(forPage: 1))
        XCTAssertTrue(scan === first, "one page at a time, the scan takes over the canvas of the page before it")
        shown = try await settled([], on: scan, in: window)
        XCTAssertEqual(shown.stray, 0, "the scan shows none of the ink of the page before it")

        session.go(to: 0, animated: false)
        shown = try await settled(written, on: try XCTUnwrap(controller.canvas(forPage: 0)), in: window)
        XCTAssertEqual(shown.missing, 0, "the page before still shows its ink whole")
        XCTAssertEqual(shown.stray, 0)

        session.go(to: 1, animated: false)
        scan = try XCTUnwrap(controller.canvas(forPage: 1))
        shown = try await settled([], on: scan, in: window)
        XCTAssertEqual(shown.stray, 0, "and the scan shows none of it when turned to again")
        let stale = await staleTiles([scan])
        XCTAssertEqual(stale, 0)
    }

    func testInkStillLoadingIsDrawnWholeOnACanvasThatHadAnotherPages() async throws {
        let (document, session, controller, window) = try await open([letter(), tall()], flow: .single)
        let across = lines(), down = lines(down: true)
        await write(across, onPage: 0, of: document)
        await write(down, onPage: 1, of: document)
        let first = try XCTUnwrap(controller.canvas(forPage: 0))
        var shown = try await settled(across, on: first, in: window)
        XCTAssertEqual(shown.missing, 0)
        let saved = await document.save()
        XCTAssertTrue(saved)
        document.releaseCleanInk()
        XCTAssertNil(document.loadedInk(document.pages[1].id), "the second page's ink has to be read again")

        session.go(to: 1, animated: false)
        let second = try XCTUnwrap(controller.canvas(forPage: 1))
        XCTAssertTrue(second === first)
        shown = try await settled(down, on: second, in: window)
        XCTAssertEqual(shown.missing, 0, "the page's own ink is drawn whole once it has loaded")
        XCTAssertEqual(shown.stray, 0, "and none of the ink of the page before shows")
    }

    func testEmptyPagesOfAnotherSizeShowNoInkAfterAJumpInTheStack() async throws {
        let pages = (0..<3).map { _ in letter() } + (0..<5).map { _ in tall() }
        let (document, session, controller, window) = try await open(pages, flow: .continuous, at: 1)
        let written = lines()
        for index in 0..<3 { await write(written, onPage: index, of: document) }
        let shown = try await settled(written, on: try XCTUnwrap(controller.canvas(forPage: 1)), in: window)
        XCTAssertEqual(shown.missing, 0)
        let inked = (0..<3).compactMap { controller.canvas(forPage: $0) }
        XCTAssertEqual(inked.count, 3)

        session.go(to: 6, animated: false)
        let empty = (3..<8).compactMap { controller.canvas(forPage: $0) }
        XCTAssertTrue(empty.contains { canvas in inked.contains { $0 === canvas } }, "the pages jumped to take over canvases that had ink")
        for canvas in empty {
            let shown = try await settled([], on: canvas, in: window)
            XCTAssertEqual(shown.stray, 0, "an empty page shows none of the ink its canvas had")
        }
        let stale = await staleTiles(empty)
        XCTAssertEqual(stale, 0, "and no canvas keeps a picture of it out of sight")
    }
}
