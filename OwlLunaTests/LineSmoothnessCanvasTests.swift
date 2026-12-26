import XCTest
import PencilKit
import UIKit.UIGestureRecognizerSubclass
@testable import OwlLuna

/// Line Smoothness on a real page: the page holds a stroke reshaped from the pass it lands in, and its canvas shows it so once it can be given a drawing.
@MainActor
final class LineSmoothnessCanvasTests: XCTestCase {
    override func setUp() async throws {
        set(.roundest)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: SettingsKey.lineSmoothness)
    }

    private func set(_ level: LineSmoothness) {
        UserDefaults.standard.set(level.rawValue, forKey: SettingsKey.lineSmoothness)
    }

    private func pause(_ seconds: Double = 0.3) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// Waits until the canvas shows what the page holds, which it puts off while PencilKit is still drawing.
    private func catchUp(_ canvas: PageCanvasView, after pause: Double = 0.3) async {
        await waitUntil(after: pause) { !canvas.isHolding && !canvas.canvasRest.isWaiting }
    }

    /// A stroke as a hand writes it: straight legs between `corners`, a point every two points of line.
    private func written(_ corners: [CGPoint], stamp: TimeInterval, ink: PKInkingTool.InkType = .pen, size: CGFloat = 3.2) -> PKStroke {
        var points: [PKStrokePoint] = []
        for (a, b) in zip(corners, corners.dropFirst()) {
            let steps = max(Int(hypot(b.x - a.x, b.y - a.y) / 2), 1)
            for step in (points.isEmpty ? 0 : 1)...steps {
                let t = CGFloat(step) / CGFloat(steps)
                points.append(PKStrokePoint(location: CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), timeOffset: Double(points.count) / 60,
                                            size: CGSize(width: size, height: size), opacity: 1, force: 0, azimuth: ink == .marker ? .pi / 2 : 0, altitude: .pi / 2))
            }
        }
        return PKStroke(ink: PKInk(ink, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 1_790_000_000 + stamp)))
    }

    /// A letter with three sharp corners, 28 pt tall.
    private func zigzag(at origin: CGPoint, stamp: TimeInterval, ink: PKInkingTool.InkType = .pen) -> PKStroke {
        written([(0, 0), (8, 28), (16, 4), (24, 28), (32, 0)].map { CGPoint(x: origin.x + $0.0, y: origin.y + $0.1) }, stamp: stamp, ink: ink, size: ink == .marker ? 13.3 : 3.2)
    }

    /// A stroke lands on a canvas as PencilKit hands it over, the pen having rested `rest` seconds before it lifted.
    private func land(_ stroke: PKStroke, on open: OpenPage, in canvas: PageCanvasView? = nil, resting rest: TimeInterval? = nil) {
        open.controller.strokeHold.nextRest = rest
        let canvas = canvas ?? open.canvas
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [stroke])
    }

    private func places(_ stroke: PKStroke?) -> [CGPoint] {
        stroke.map { $0.path.map(\.location) } ?? []
    }

    private func isSame(_ a: PKStroke?, _ b: PKStroke?) -> Bool {
        let p = places(a), q = places(b)
        return !p.isEmpty && p.count == q.count && zip(p, q).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 0.001 } && a?.path.creationDate == b?.path.creationDate
    }

    private func assertSame(_ a: PKStroke?, _ b: PKStroke?, _ message: String, line: UInt = #line) {
        XCTAssertTrue(isSame(a, b), "\(message): \(places(a).count) points against \(places(b).count)", line: line)
    }

    /// `stroke` as the level set reshapes it on `canvas`.
    private func reshaped(_ stroke: PKStroke, on canvas: PageCanvasView, _ level: LineSmoothness = .roundest) throws -> PKStroke {
        let made = try XCTUnwrap(LineSmoothing.reshaped(stroke, level, zoom: canvas.zoomScale), "the stroke is one the level reshapes")
        XCTAssertFalse(isSame(made, stroke))
        return made
    }

    func testThePageHoldsAStrokeReshapedFromThePassItLandsInAndItsCanvasShowsItOnceAtRest() async throws {
        for level in [LineSmoothness.sharper, .rounder, .roundest] {
            set(level)
            let open = try await OpenPage.open(self, ink: [])
            let canvas = open.canvas, drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), wanted = try reshaped(drawn, on: canvas, level)
            land(drawn, on: open)
            assertSame(open.ink.last, wanted, "\(level): the page has the stroke reshaped at once")
            assertSame(canvas.drawing.strokes.last, drawn, "\(level): its canvas still shows it as drawn")
            XCTAssertTrue(canvas.isHolding)
            XCTAssertTrue(canvas.canvasRest.isWaiting)
            assertSame(canvas.ink.strokes.last, wanted, "\(level): whoever asks the canvas for the page's ink gets the page's")
            XCTAssertEqual(open.ink.count, 1)
            XCTAssertEqual(open.ink.last?.randomSeed, drawn.randomSeed)
            XCTAssertEqual(open.ink.last?.path.last?.timeOffset ?? -1, drawn.path.last?.timeOffset ?? 0, accuracy: 0.0001, "it took as long to write")

            await catchUp(canvas)
            assertSame(canvas.drawing.strokes.last, wanted, "\(level): at rest the canvas shows it reshaped")
            XCTAssertEqual(canvas.drawing.strokes.count, 1)
            XCTAssertFalse(canvas.isHolding)
            XCTAssertFalse(canvas.canvasRest.isWaiting)
            if #available(iOS 27.0, *) { XCTAssertEqual(canvas.drawing.strokes.last?.id, drawn.id, "the same stroke to PencilKit, with another path") }
            XCTAssertTrue(open.document.hasUnsavedInk(open.page))
            (canvas.window)?.isHidden = true
        }
    }

    func testUndoTakesTheWholeStrokeAwayInOneStepAndRedoBringsItBackReshaped() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, undo = open.document.undoManager
        let first = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), second = zigzag(at: CGPoint(x: 160, y: 100), stamp: 2)
        let wanted = [try reshaped(first, on: canvas), try reshaped(second, on: canvas)]
        land(first, on: open)
        await catchUp(canvas)
        let name = undo.undoActionName
        land(second, on: open)
        await catchUp(canvas)
        XCTAssertEqual(undo.undoActionName, name, "a reshaped stroke is the same one step as any stroke")

        undo.undo()
        XCTAssertEqual(open.ink.count, 1, "one undo takes the whole stroke away, not its reshaping")
        assertSame(open.ink.last, wanted[0], "and leaves the one before as the page held it")
        XCTAssertEqual(canvas.drawing.strokes.count, 1)
        undo.undo()
        XCTAssertEqual(open.ink.count, 0)
        XCTAssertEqual(canvas.drawing.strokes.count, 0)
        XCTAssertFalse(undo.canUndo)
        undo.redo()
        undo.redo()
        XCTAssertEqual(open.ink.count, 2)
        assertSame(open.ink.last, wanted[1], "redo brings the reshaped stroke back")
        assertSame(canvas.drawing.strokes.last, wanted[1], "to the canvas too")
        assertSame(canvas.drawing.strokes.first, wanted[0], "with the first")
        XCTAssertFalse(undo.canRedo)
    }

    func testUndoWhileStrokesStillWaitLeavesTheCanvasAndThePageAgreeing() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, undo = open.document.undoManager
        let strokes = (0..<3).map { zigzag(at: CGPoint(x: 100 + 50 * CGFloat($0), y: 100), stamp: Double($0)) }
        let wanted = try strokes.map { try reshaped($0, on: canvas) }
        // Two strokes land one after the other before the canvas has rested.
        land(strokes[0], on: open)
        land(strokes[1], on: open)
        XCTAssertTrue(canvas.isHolding)
        assertSame(open.ink.first, wanted[0], "the page holds both reshaped")
        assertSame(open.ink.last, wanted[1], "the page holds both reshaped")
        assertSame(canvas.drawing.strokes.first, strokes[0], "and the canvas shows both as drawn")
        assertSame(canvas.drawing.strokes.last, strokes[1], "and the canvas shows both as drawn")

        undo.undo()
        XCTAssertEqual(open.ink.count, 0, "both landed in one pass here, so they are one step")
        XCTAssertEqual(canvas.drawing.strokes.count, 0, "the canvas is given what the page holds")
        XCTAssertFalse(canvas.isHolding, "and nothing waits for it any more")
        XCTAssertFalse(canvas.canvasRest.isWaiting)
        await pause()
        XCTAssertEqual(canvas.drawing.strokes.count, 0, "the wait that was running puts nothing back")

        undo.redo()
        XCTAssertEqual(open.ink.count, 2)
        assertSame(canvas.drawing.strokes.first, wanted[0], "redo gives the canvas the reshaped strokes")
        assertSame(canvas.drawing.strokes.last, wanted[1], "redo gives the canvas the reshaped strokes")

        // A stroke undone while it alone waits: the one before stays as the page holds it.
        await pause()
        land(strokes[2], on: open)
        XCTAssertTrue(canvas.isHolding)
        undo.undo()
        XCTAssertEqual(open.ink.count, 2)
        XCTAssertEqual(canvas.drawing.strokes.count, 2)
        assertSame(canvas.drawing.strokes.last, wanted[1], "the canvas agrees with the page")
        XCTAssertFalse(canvas.isHolding)
        await pause()
        XCTAssertEqual(canvas.drawing.strokes.count, 2)
        XCTAssertEqual(open.ink.count, 2)
    }

    func testStandardAndStrokesTheLevelLeavesAloneChangeNothingAndAskForNoRest() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1)
        set(.standard)
        land(drawn, on: open)
        assertSame(open.ink.last, drawn, "Standard is PencilKit's own line")
        XCTAssertFalse(canvas.isHolding)
        XCTAssertFalse(canvas.canvasRest.isWaiting, "with no drawing to give the canvas, nothing waits")

        set(.roundest)
        let tick = written([CGPoint(x: 200, y: 100), CGPoint(x: 203, y: 104)], stamp: 2)
        land(tick, on: open)
        assertSame(open.ink.last, tick, "a tick is left as drawn")
        XCTAssertFalse(canvas.isHolding)
        XCTAssertFalse(canvas.canvasRest.isWaiting)

        canvas.take(PKInkingTool(.marker, color: .yellow, width: 20), ruler: false, highlighterOnly: false)
        let mark = zigzag(at: CGPoint(x: 100, y: 200), stamp: 3, ink: .marker)
        XCTAssertNil(LineSmoothing.reshaped(mark, .roundest, zoom: canvas.zoomScale))
        land(mark, on: open, in: canvas.ground)
        assertSame(open.ink.last, mark, "the highlighter is left as drawn")
        XCTAssertFalse(canvas.isHolding)
        XCTAssertFalse(canvas.canvasRest.isWaiting)
        await pause()
        XCTAssertEqual(open.ink.count, 3)
        assertSame(canvas.ink.strokes.first, drawn, "and nothing was reshaped afterwards")
    }

    func testAStrokeAlongTheRulerAndWritingThatIsToBecomeTypeAreLeftAsDrawn() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, pen = PKInkingTool(.pen, color: .black, width: 3)
        canvas.take(pen, ruler: true, highlighterOnly: false)
        XCTAssertTrue(canvas.rulerIsOut)
        let ruled = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1)
        land(ruled, on: open)
        assertSame(open.ink.last, ruled, "a line drawn along the ruler is left alone")
        XCTAssertFalse(canvas.isHolding)

        canvas.take(pen, ruler: false, highlighterOnly: false)
        let toolbox = Toolbox.shared
        addTeardownBlock { @MainActor in toolbox.typesHandwriting = false }
        toolbox.typesHandwriting = true
        let letter = zigzag(at: CGPoint(x: 100, y: 200), stamp: 2)
        land(letter, on: open)
        assertSame(open.ink.last, letter, "writing that waits to be read is read as it was written")
        XCTAssertFalse(canvas.isHolding)
        toolbox.typesHandwriting = false
        let after = zigzag(at: CGPoint(x: 100, y: 300), stamp: 3)
        land(after, on: open)
        assertSame(open.ink.last, try reshaped(after, on: canvas), "with the helper off again a stroke is reshaped")
    }

    func testDrawAndHoldJudgesTheStrokeAsDrawnAndItsShapeIsNotReshaped() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, undo = open.document.undoManager
        let loop = written(roughLoop(centre: CGPoint(x: 200, y: 200), width: 160, height: 100), stamp: 1)
        let shape = try XCTUnwrap(ShapeSnap.snapped(loop), "the loop as drawn reads as a shape")
        XCTAssertNotNil(LineSmoothing.reshaped(loop, .roundest, zoom: canvas.zoomScale), "and is a stroke the level would reshape")
        land(loop, on: open, resting: 0.6)
        assertSame(open.ink.last, loop, "a stroke Draw and Hold is about to redraw reaches the page as drawn")
        XCTAssertFalse(canvas.isHolding)
        await waitUntil(after: 0.3) { undo.undoActionName == "Straighten Shape" }
        XCTAssertEqual(undo.undoActionName, "Straighten Shape")
        assertSame(open.ink.last, shape.stroke, "the shape is the one the stroke as drawn looks like, and is not reshaped")
        assertSame(canvas.drawing.strokes.last, shape.stroke, "on the canvas too")
        undo.undo()
        await pause(0.1)
        assertSame(open.ink.last, loop, "undo gives the stroke back as drawn")
        undo.undo()
        XCTAssertEqual(open.ink.count, 0)

        // A held stroke that is no shape is a stroke like any other.
        let wave = written((0...48).map { step -> CGPoint in
            let along = CGFloat(step), jolt = along.truncatingRemainder(dividingBy: 7) - 3
            return CGPoint(x: 100 + 5 * along, y: 400 + 22 * sin(along * 0.55) + jolt)
        }, stamp: 2)
        XCTAssertNil(ShapeSnap.snapped(wave), "the wave reads as no shape")
        land(wave, on: open, resting: 0.6)
        assertSame(open.ink.last, try reshaped(wave, on: canvas), "so it is reshaped")
        await catchUp(canvas)
        XCTAssertEqual(open.ink.count, 1)
        assertSame(canvas.drawing.strokes.last, open.ink.last, "and stays so")
    }

    func testScribbleToEraseAndCircleAndHoldToSelectBehaveAsWithoutIt() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.scribbleErases)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.scribbleErases) }
        UserDefaults.standard.set(true, forKey: SettingsKey.scribbleErases)
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, undo = open.document.undoManager
        let words = [written((0...12).map { CGPoint(x: 100 + 9 * CGFloat($0), y: $0 % 2 == 0 ? 100 : 124) }, stamp: 1),
                     written((0...12).map { CGPoint(x: 104 + 9 * CGFloat($0), y: $0 % 2 == 0 ? 126 : 104) }, stamp: 2)]
        let far = zigzag(at: CGPoint(x: 400, y: 500), stamp: 3)
        for stroke in words + [far] { land(stroke, on: open) }
        XCTAssertTrue(canvas.isHolding, "the writing still waits to be shown reshaped when the scribble comes")
        let held = open.ink

        let scratch = written((0...8).map { CGPoint(x: $0 % 2 == 0 ? 96 : 224, y: 98 + 28 * CGFloat($0) / 8) }, stamp: 4)
        XCTAssertNotNil(PencilGestures.erasing(scratch, from: PKDrawing(strokes: held)), "the scratch reads as a scribble over the writing")
        land(scratch, on: open)
        XCTAssertEqual(open.ink.count, 1, "the scribble takes the writing under it and never reaches the page")
        assertSame(open.ink.last, held[2], "what is left is as the page held it")
        XCTAssertEqual(undo.undoActionName, "Scribble Erase")
        XCTAssertEqual(canvas.drawing.strokes.count, 1, "the canvas is given what the page holds")
        assertSame(canvas.drawing.strokes.last, held[2], "reshaped")
        XCTAssertFalse(canvas.isHolding)
        await pause()
        XCTAssertEqual(canvas.drawing.strokes.count, 1)
        XCTAssertEqual(open.ink.count, 1)

        let loop = written(roughLoop(centre: CGPoint(x: 416, y: 514), width: 150, height: 110), stamp: 5)
        land(loop, on: open, resting: 0.6)
        await waitUntil(after: 0.3) { open.session.mode == .selecting }
        XCTAssertEqual(open.session.mode, .selecting, "a held loop round ink selects it")
        XCTAssertEqual(open.session.inkSelectionCount, 1)
        XCTAssertEqual(open.ink.count, 1, "and leaves no ink")
        XCTAssertEqual(undo.undoActionName, "Circle to Select")
        undo.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 2)
        assertSame(open.ink.last, loop, "undo gives the loop back as it was drawn")
    }

    func testAStrokeCutWhileItWaitsIsNotPutBackWholeAndAnotherPutOnTheCanvasDropsWhatWaits() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1)
        land(drawn, on: open)
        XCTAssertTrue(canvas.isHolding)
        // PencilKit hands back the stroke with a piece rubbed out: the same points, and a mask.
        let cut = PKStroke(ink: drawn.ink, path: drawn.path, transform: .identity, mask: UIBezierPath(rect: CGRect(x: 90, y: 90, width: 20, height: 60)))
        canvas.drawing = PKDrawing(strokes: [cut])
        XCTAssertEqual(open.ink.count, 1)
        XCTAssertNotNil(open.ink.last?.mask, "the page takes the stroke as cut")
        XCTAssertEqual(open.ink.last?.path.count, drawn.path.count)
        XCTAssertFalse(canvas.isHolding)
        await pause()
        XCTAssertNotNil(canvas.drawing.strokes.last?.mask, "and the whole stroke is not put back on the canvas")

        // With an eraser taken up the ink is laid for it: what waited is laid reshaped.
        let next = zigzag(at: CGPoint(x: 200, y: 100), stamp: 2), wanted = try reshaped(next, on: canvas)
        land(next, on: open)
        XCTAssertTrue(canvas.isHolding)
        canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: false)
        XCTAssertFalse(canvas.isHolding)
        XCTAssertFalse(canvas.canvasRest.isWaiting)
        assertSame(canvas.drawing.strokes.last, wanted, "the ink is laid as the page holds it")
        assertSame(canvas.ink.strokes.last, wanted, "and read back the same")
        await pause(0.6)
        assertSame(open.ink.last, wanted, "nothing changed on the page")
        XCTAssertEqual(canvas.ink.strokes.count, 2)
    }

    func testATouchOnEitherOfThePagesTwoCanvasesKeepsTheCanvasAsDrawnUntilItLifts() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), rest = canvas.canvasRest
        func watch(on view: UIView) throws -> UIGestureRecognizer {
            try XCTUnwrap(view.gestureRecognizers?.first { String(describing: type(of: $0)) == "TouchWatch" }, "the page's rest follows this canvas's touches")
        }
        let over = try watch(on: canvas), under = try watch(on: ground), finger = UITouch()
        let first = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), second = zigzag(at: CGPoint(x: 160, y: 100), stamp: 2)

        // The next stroke begins, on the canvas under, before the pause is over.
        canvas.drawingPolicy = .anyInput
        land(first, on: open)
        under.touchesBegan([finger], with: UIEvent())
        XCTAssertTrue(rest.isTouched, "a touch on the highlighter's canvas is a touch on the page")
        await pause()
        XCTAssertTrue(canvas.isHolding, "with a touch down the canvas is given nothing: that would cost the stroke being drawn")
        assertSame(canvas.drawing.strokes.last, first, "it still shows the stroke as drawn")
        assertSame(open.ink.last, try reshaped(first, on: canvas), "while the page holds it reshaped")
        under.touchesEnded([finger], with: UIEvent())
        land(second, on: open)
        await catchUp(canvas)
        XCTAssertFalse(canvas.isHolding, "the stroke landing for that touch brings both")
        assertSame(canvas.drawing.strokes.first, try reshaped(first, on: canvas), "reshaped, to the canvas")
        assertSame(canvas.drawing.strokes.last, try reshaped(second, on: canvas), "reshaped, to the canvas")

        // A touch that lands no stroke: the canvas catches up once it has lifted.
        let third = zigzag(at: CGPoint(x: 220, y: 100), stamp: 3)
        land(third, on: open)
        over.touchesBegan([finger], with: UIEvent())
        await pause()
        XCTAssertTrue(canvas.isHolding)
        over.touchesEnded([finger], with: UIEvent())
        await catchUp(canvas, after: CanvasRest.liftPause + 0.3)
        XCTAssertFalse(canvas.isHolding)
        assertSame(canvas.drawing.strokes.last, try reshaped(third, on: canvas), "shown once the touch has gone")

        // With Pencil-only drawing a finger scrolls and a palm rests: neither is drawing, so neither holds the canvas up.
        canvas.drawingPolicy = .pencilOnly
        let fourth = zigzag(at: CGPoint(x: 280, y: 100), stamp: 4)
        land(fourth, on: open)
        over.touchesBegan([finger], with: UIEvent())
        XCTAssertFalse(rest.isTouched)
        await catchUp(canvas)
        XCTAssertFalse(canvas.isHolding, "a resting palm does not keep the page as drawn")
        over.touchesEnded([finger], with: UIEvent())
        XCTAssertEqual(open.ink.count, 4)
    }

    func testAPageLockedWhileItsCanvasWaitsStillComesToShowWhatThePageHolds() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), wanted = try reshaped(drawn, on: canvas)
        land(drawn, on: open)
        XCTAssertTrue(canvas.isHolding)
        open.session.enter(.presenting)
        XCTAssertEqual(open.session.mode, .presenting)
        await catchUp(canvas)
        XCTAssertFalse(canvas.isHolding, "presenting locks the page against writing, not against showing its ink")
        assertSame(canvas.ink.strokes.last, wanted, "the canvas shows the stroke as the page holds it")
        XCTAssertEqual(canvas.both.map { $0.drawing.strokes.count }.reduce(0, +), 1)
        open.session.enter(.writing)
        await pause(0.1)
        assertSame(open.ink.last, wanted, "and the page is as it was")
        XCTAssertEqual(open.ink.count, 1)
    }

    func testAStrokeWrittenInTheZoomWindowIsReshapedAtItsZoomAndBothCanvasesShowTheSameInk() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas
        open.session.setZoomWindow(true)
        var views = [open.controller.view!], found: PageCanvasView?
        while found == nil, !views.isEmpty {
            let view = views.removeFirst()
            if let canvas = view as? PageCanvasView, canvas.accessibilityIdentifier == "zoom.canvas" { found = canvas }
            views += view.subviews
        }
        let strip = try XCTUnwrap(found)
        await waitUntil { strip.isLoaded }
        XCTAssertGreaterThan(strip.zoomScale, canvas.zoomScale * 1.3, "the strip is the page enlarged")
        let drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1)
        let wanted = try XCTUnwrap(LineSmoothing.reshaped(drawn, .roundest, zoom: strip.zoomScale))
        XCTAssertFalse(isSame(wanted, LineSmoothing.reshaped(drawn, .roundest, zoom: canvas.zoomScale)), "the zoom decides how far a stroke is reshaped")
        land(drawn, on: open, in: strip)
        assertSame(open.ink.last, wanted, "the page holds the stroke reshaped for the strip's zoom")
        assertSame(canvas.drawing.strokes.last, wanted, "the page's own canvas is given it reshaped at once")
        assertSame(strip.drawing.strokes.last, drawn, "the strip, where it was written, shows it as drawn for now")
        XCTAssertTrue(strip.isHolding)
        XCTAssertFalse(canvas.isHolding)
        await catchUp(strip)
        assertSame(strip.drawing.strokes.last, wanted, "and at rest both show the same ink")
        XCTAssertFalse(strip.isHolding)

        // Written on the page with the strip open, the strip is given the page's ink at once.
        let below = zigzag(at: CGPoint(x: 100, y: 400), stamp: 2), reshapedBelow = try reshaped(below, on: canvas)
        land(below, on: open)
        assertSame(strip.drawing.strokes.last, reshapedBelow, "the strip mirrors the page's ink")
        await catchUp(canvas)
        assertSame(canvas.drawing.strokes.last, reshapedBelow, "and the page's canvas shows it at rest")
        XCTAssertEqual(open.ink.count, 2)
        open.session.setZoomWindow(false)
    }

    func testAStrokeOnAWhiteboardIsReshapedWhereItLies() async throws {
        let root = temporaryRoot(self)
        let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
        let manifest = NotebookManifest(title: "Board", defaults: paper, pages: [NotebookPage.board(template: .blank, color: .white)])
        let package = NotebookPackage(root: root, id: manifest.id)
        try await package.create(manifest)
        let page = manifest.pages[0].id
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [page: PKDrawing()]))
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let session = EditorSession(document: document)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        await waitUntil { controller.canvas(forPage: 0)?.isLoaded == true }
        let canvas = try XCTUnwrap(controller.canvas(forPage: 0))
        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)

        let middle = Whiteboard.center, drawn = zigzag(at: CGPoint(x: middle.x - 40, y: middle.y - 20), stamp: 1)
        let wanted = try reshaped(drawn, on: canvas)
        canvas.drawing = PKDrawing(strokes: [drawn])
        let held = document.loadedInk(page)?.strokes.last
        assertSame(held, wanted, "a board's stroke is reshaped like a page's")
        let moved = zip(places(held), places(held).dropFirst()).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0
        XCTAssertLessThan(moved, 4, "20,000 points from the corner its points are still as close together as they were drawn")
        XCTAssertLessThan(abs((held?.renderBounds.midX ?? 0) - drawn.renderBounds.midX), 2, "and it lies where it was drawn")
        await catchUp(canvas)
        assertSame(canvas.drawing.strokes.last, wanted, "its canvas shows it at rest")
    }

    func testEvenColourAndTheHighlightersCanvasAreLeftAsTheyAre() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.evenHighlights)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.evenHighlights) }
        UserDefaults.standard.set(true, forKey: SettingsKey.evenHighlights)
        let mark = written([CGPoint(x: 100, y: 300), CGPoint(x: 300, y: 300)], stamp: 1, ink: .marker, size: 13.3)
        let open = try await OpenPage.open(self, ink: [mark])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), wash = try XCTUnwrap(canvas.wash)
        XCTAssertEqual(wash.marks.count, 1)
        XCTAssertNotNil(ground.layer.mask)
        let under = ground.drawing.strokes
        let drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 2), wanted = try reshaped(drawn, on: canvas)
        land(drawn, on: open)
        XCTAssertTrue(canvas.isHolding)
        await catchUp(canvas)
        assertSame(canvas.drawing.strokes.last, wanted, "the pen's stroke is shown reshaped")
        XCTAssertEqual(open.ink.count, 2)
        XCTAssertEqual(open.ink.map { $0.ink.inkType }, [.marker, .pen], "in the order the page keeps its ink")
        assertSame(open.ink.first, mark, "the highlight is as it was")
        XCTAssertEqual(wash.marks.count, 1, "the wash still shows the one highlight")
        XCTAssertNotNil(ground.layer.mask, "and the ground is still out of sight")
        XCTAssertEqual(ground.drawing.strokes.count, under.count)
        XCTAssertTrue(ground.drawing.strokes.allSatisfy(UnseenInk.isUnseen), "its ink was not laid again")
        if #available(iOS 27.0, *) { XCTAssertEqual(ground.drawing.strokes.map(\.id), under.map(\.id)) }
        XCTAssertFalse(ground.hasBlankInkTile)
    }

    func testChangingTheSettingNeverTouchesInkAlreadyOnAPage() async throws {
        set(.standard)
        let drawn = [zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), zigzag(at: CGPoint(x: 200, y: 100), stamp: 2)]
        let open = try await OpenPage.open(self, ink: drawn)
        for level in [LineSmoothness.roundest, .sharper, .rounder, .standard] {
            set(level)
            await pause(0.15)
            XCTAssertEqual(open.ink.count, 2)
            for (now, was) in zip(open.ink, drawn) { assertSame(now, was, "\(level): ink on the page stays as it is") }
            for (now, was) in zip(open.canvas.drawing.strokes, drawn) { assertSame(now, was, "\(level): on the canvas too") }
            XCTAssertFalse(open.canvas.isHolding)
            XCTAssertFalse(open.document.undoManager.canUndo)
            XCTAssertFalse(open.document.hasUnsavedInk(open.page))
        }
    }

    // MARK: Lost tiles

    private func tileLayers(in view: UIView) -> [CALayer] {
        guard NSStringFromClass(type(of: view)) == "PKCanvasAttachmentView" else { return view.subviews.flatMap { tileLayers(in: $0) } }
        return view.subviews.flatMap { holder in (holder.layer.sublayers ?? []).filter { $0.delegate == nil } }
    }

    /// The tile at a page point, once PencilKit has drawn it.
    private func drawnTile(at point: CGPoint, of canvas: PageCanvasView) async throws -> CALayer {
        let scale = canvas.zoomScale, place = CGPoint(x: point.x * scale, y: point.y * scale)
        var tile: CALayer?
        await waitUntil {
            tile = tileLayers(in: canvas).first { $0.contents != nil && $0.convert($0.bounds, to: canvas.layer).contains(place) }
            return tile != nil
        }
        return try XCTUnwrap(tile, "the canvas has drawn a tile there")
    }

    /// What PencilKit leaves when memory runs short between drawing a tile and showing it: the tile at a page point loses its picture.
    private func loseTile(at point: CGPoint, of canvas: PageCanvasView) async throws {
        try await drawnTile(at: point, of: canvas).contents = nil
        XCTAssertTrue(canvas.hasBlankInkTile)
    }

    private func touchWatch(on view: UIView) throws -> UIGestureRecognizer {
        try XCTUnwrap(view.gestureRecognizers?.first { String(describing: type(of: $0)) == "TouchWatch" })
    }

    func testALostTileIsDrawnAgainAtTheCanvassRestAndNeverWithATouchDown() async throws {
        set(.standard)
        let ink = [zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), zigzag(at: CGPoint(x: 300, y: 400), stamp: 2)]
        let open = try await OpenPage.open(self, ink: ink)
        let canvas = open.canvas, watch = try touchWatch(on: canvas), finger = UITouch()
        canvas.drawingPolicy = .anyInput
        await waitUntil(after: 0.6) { !canvas.hasBlankInkTile }
        try await loseTile(at: CGPoint(x: 108, y: 128), of: canvas)

        // The render that finds it comes with a finger down: the next stroke has begun.
        watch.touchesBegan([finger], with: UIEvent())
        canvas.tileChecks = 1
        open.controller.canvasViewDidFinishRendering(canvas)
        XCTAssertTrue(canvas.awaitsRedraw, "the canvas is marked to be drawn again")
        XCTAssertTrue(canvas.hasBlankInkTile, "and is not given a drawing from inside the render's own callback")
        XCTAssertEqual(canvas.drawing.strokes.count, 2)
        await pause(0.4)
        XCTAssertTrue(canvas.hasBlankInkTile, "nor while the touch is down: a repair is two drawings, and the first would cost the stroke being drawn")
        XCTAssertTrue(canvas.awaitsRedraw)

        // Another drawing put on the canvas meanwhile does not make it forget.
        canvas.ink = PKDrawing(strokes: canvas.ink.strokes)
        XCTAssertTrue(canvas.awaitsRedraw)
        XCTAssertTrue(canvas.canvasRest.isWaiting)

        watch.touchesEnded([finger], with: UIEvent())
        await waitUntil { !canvas.hasBlankInkTile && !canvas.awaitsRedraw }
        XCTAssertFalse(canvas.hasBlankInkTile, "once the touch has lifted the tile is drawn again")
        XCTAssertFalse(canvas.awaitsRedraw)
        XCTAssertEqual(canvas.drawing.strokes.count, 2)
        for (now, was) in zip(open.ink, ink) { assertSame(now, was, "the page's ink is left as it was") }
        XCTAssertFalse(open.document.undoManager.canUndo)
        XCTAssertFalse(open.document.hasUnsavedInk(open.page))
    }

    func testWithNoTouchDownALostTileIsDrawnAgainAMomentAfterTheRenderThatFoundIt() async throws {
        set(.standard)
        let ink = [zigzag(at: CGPoint(x: 100, y: 100), stamp: 1)]
        let open = try await OpenPage.open(self, ink: ink)
        let canvas = open.canvas
        await waitUntil(after: 0.6) { !canvas.hasBlankInkTile }
        try await loseTile(at: CGPoint(x: 108, y: 128), of: canvas)
        canvas.tileChecks = 2
        open.controller.canvasViewDidFinishRendering(canvas)
        XCTAssertTrue(canvas.hasBlankInkTile, "a canvas given a drawing from inside the render's callback is never told it was drawn, so the repair waits a moment")
        XCTAssertTrue(canvas.awaitsRedraw)
        XCTAssertEqual(canvas.tileChecks, 1, "and the render after the repair is looked over too")
        await waitUntil { !canvas.hasBlankInkTile && !canvas.awaitsRedraw }
        XCTAssertFalse(canvas.hasBlankInkTile)
        XCTAssertFalse(canvas.awaitsRedraw)
        await waitUntil(after: 0.4) { canvas.tileChecks == 0 }
        XCTAssertEqual(canvas.tileChecks, 0, "the repair's own render found nothing more to do")
        XCTAssertFalse(canvas.canvasRest.isWaiting)

        // A canvas emptied has nothing to draw again.
        try await loseTile(at: CGPoint(x: 108, y: 128), of: canvas)
        let watch = try touchWatch(on: canvas), finger = UITouch()
        canvas.drawingPolicy = .anyInput
        watch.touchesBegan([finger], with: UIEvent())
        canvas.tileChecks = 1
        open.controller.canvasViewDidFinishRendering(canvas)
        XCTAssertTrue(canvas.awaitsRedraw)
        canvas.ink = PKDrawing()
        XCTAssertFalse(canvas.awaitsRedraw)
        XCTAssertFalse(canvas.canvasRest.isWaiting)
        watch.touchesEnded([finger], with: UIEvent())
    }

    func testTheCanvasIsGivenAHeldStrokeOnlyOncePencilKitHasDrawnItAsItLanded() async throws {
        let open = try await OpenPage.open(self, ink: [])
        let canvas = open.canvas, watch = try touchWatch(on: canvas), finger = UITouch()
        canvas.drawingPolicy = .anyInput

        // The first stroke on an empty page lands, and its tile has no picture yet: PencilKit is still drawing it.
        watch.touchesBegan([finger], with: UIEvent())
        let drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 1), wanted = try reshaped(drawn, on: canvas)
        land(drawn, on: open)
        await pause(0.4)
        let tile = try await drawnTile(at: CGPoint(x: 108, y: 128), of: canvas)
        let picture = tile.contents
        tile.contents = nil
        XCTAssertFalse(canvas.isReadyToShowHeld())
        watch.touchesEnded([finger], with: UIEvent())
        await pause(CanvasRest.liftPause + 0.2)
        XCTAssertTrue(canvas.isHolding, "given a drawing now the canvas would show nothing of the stroke for a moment, so it waits")
        assertSame(canvas.drawing.strokes.last, drawn, "and goes on showing the stroke as drawn")
        assertSame(open.ink.last, wanted, "while the page holds it reshaped")

        // PencilKit has drawn the tile: the next rest gives the canvas its drawing.
        tile.contents = picture
        await waitUntil { !canvas.isHolding }
        XCTAssertFalse(canvas.isHolding)
        assertSame(canvas.drawing.strokes.last, wanted, "once the stroke is on its tiles the canvas is given it reshaped")

        // A tile that never gets its picture does not hold the canvas up for good.
        let next = zigzag(at: CGPoint(x: 160, y: 100), stamp: 2)
        watch.touchesBegan([finger], with: UIEvent())
        land(next, on: open)
        await pause(0.4)
        try await loseTile(at: CGPoint(x: 168, y: 128), of: canvas)
        watch.touchesEnded([finger], with: UIEvent())
        await waitUntil { !canvas.isHolding }
        XCTAssertFalse(canvas.isHolding, "after twenty rests the canvas is given the drawing whatever its tiles say")
        assertSame(canvas.drawing.strokes.last, try reshaped(next, on: canvas), "reshaped")
        XCTAssertEqual(open.ink.count, 2)
    }

    func testACatchUpSetHasItsRenderLookedOverAndTheRestShowsWhatIsHeldAndRepairsTogether() async throws {
        let far = zigzag(at: CGPoint(x: 300, y: 400), stamp: 1)
        set(.standard)
        let open = try await OpenPage.open(self, ink: [far])
        set(.roundest)
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), watch = try touchWatch(on: canvas), finger = UITouch()
        canvas.drawingPolicy = .anyInput
        await waitUntil(after: 0.6) { !canvas.hasBlankInkTile }

        // A stroke lands with the next touch already down, and the canvas loses a tile elsewhere.
        watch.touchesBegan([finger], with: UIEvent())
        let drawn = zigzag(at: CGPoint(x: 100, y: 100), stamp: 2), wanted = try reshaped(drawn, on: canvas)
        land(drawn, on: open)
        XCTAssertTrue(canvas.isHolding)
        await pause(0.3)
        try await loseTile(at: CGPoint(x: 308, y: 428), of: canvas)
        canvas.tileChecks = 1
        open.controller.canvasViewDidFinishRendering(canvas)
        XCTAssertTrue(canvas.isHolding)
        XCTAssertTrue(canvas.awaitsRedraw)

        // The one rest does both: the stroke is shown reshaped and the tile is drawn again.
        watch.touchesEnded([finger], with: UIEvent())
        let start = Date()
        while canvas.isHolding, Date().timeIntervalSince(start) < 60 { await Task.yield() }
        XCTAssertFalse(canvas.isHolding)
        XCTAssertFalse(canvas.awaitsRedraw, "the same rest took the repair")
        XCTAssertEqual(canvas.tileChecks, 1, "the canvas that was given a drawing has its next render looked over for a lost tile")
        XCTAssertEqual(ground.tileChecks, 0, "the one that was not is left alone")
        await waitUntil { !canvas.hasBlankInkTile && canvas.tileChecks == 0 }
        XCTAssertFalse(canvas.hasBlankInkTile)
        XCTAssertEqual(canvas.tileChecks, 0)
        assertSame(canvas.drawing.strokes.last, wanted, "the stroke is on the canvas reshaped")
        assertSame(canvas.drawing.strokes.first, far, "with the other as it was")
        XCTAssertEqual(open.ink.count, 2)
    }

    func testATileLeftOutsideTheCanvassWindowHoldsNothingUpAndAsksForNoRepair() async throws {
        set(.standard)
        let ink = (0..<24).map { zigzag(at: CGPoint(x: 60 + CGFloat($0 % 4) * 130, y: 60 + CGFloat($0 / 4) * 120), stamp: Double($0)) }
        let open = try await OpenPage.open(self, ink: ink)
        let more = (1..<5).map { _ in open.document.newPage(after: 0) }
        open.document.insertPages(more, at: 1, ink: Dictionary(uniqueKeysWithValues: more.map { ($0.id, PKDrawing(strokes: ink)) }))
        await pause(0.3)
        open.controller.setZoom(3)
        await waitUntil(after: 0.6) { !open.canvas.hasBlankInkTile }

        // The first page's canvas, drawn on screen at the top of its page, goes to page 2 or 3 as the pool hands it out, above the screen at the foot of its page.
        open.controller.scrollToPage(4)
        let canvas = open.canvas
        await waitUntil(after: 0.8) { !canvas.hasBlankInkTile }
        XCTAssertTrue([2, 3].contains { open.controller.canvas(forPage: $0) === canvas })
        XCTAssertGreaterThan(canvas.frame.minY, 0)
        let left = tileLayers(in: canvas).filter { $0.contents == nil && !$0.convert($0.bounds, to: canvas.layer).intersects(canvas.bounds) }
        XCTAssertFalse(left.isEmpty, "PencilKit keeps the tiles of the window the canvas had, without a picture")
        XCTAssertFalse(canvas.hasBlankInkTile, "nothing on screen is missing")
        XCTAssertTrue(canvas.isReadyToShowHeld(), "so a catch-up is not put off for them")
        canvas.tileChecks = 1
        open.controller.canvasViewDidFinishRendering(canvas)
        XCTAssertFalse(canvas.awaitsRedraw, "and no repair is asked for")
        XCTAssertEqual(canvas.tileChecks, 0)

        // A tile in the window that loses its picture still counts.
        try await loseTile(at: CGPoint(x: 68, y: 60 + 5 * 120 + 28), of: canvas)
    }

    /// A long page: what a landing and the canvas's catching up cost with 2,000 strokes on it.
    func testAPageOfTwoThousandStrokesTakesAStrokeWithoutAHitch() async throws {
        let page = (0..<2000).map { index -> PKStroke in
            let x = 30 + CGFloat(index % 50) * 11, y = 60 + CGFloat(index / 50) * 16
            return written([CGPoint(x: x, y: y), CGPoint(x: x + 8, y: y + 10)], stamp: Double(index))
        }
        let open = try await OpenPage.open(self, ink: page)
        let canvas = open.canvas
        await pause(1)
        // Standard first, for what a landing costs with nothing reshaped.
        set(.standard)
        var plain: [Double] = []
        for round in 0..<5 {
            let start = CACurrentMediaTime()
            land(zigzag(at: CGPoint(x: 100 + 40 * CGFloat(round), y: 790), stamp: 2500 + Double(round)), on: open)
            plain.append(CACurrentMediaTime() - start)
            await pause(0.1)
        }
        set(.roundest)
        var landing: [Double] = [], reading: [Double] = [], setting: [Double] = [], drawing: [Double] = []
        for round in 0..<5 {
            let drawn = zigzag(at: CGPoint(x: 100 + 40 * CGFloat(round), y: 740), stamp: 3000 + Double(round)), wanted = try reshaped(drawn, on: canvas)
            var start = CACurrentMediaTime()
            land(drawn, on: open)
            landing.append(CACurrentMediaTime() - start)
            assertSame(open.ink.last, wanted, "the page holds it reshaped")
            canvas.canvasRest.cancel()
            start = CACurrentMediaTime()
            _ = canvas.ink
            reading.append(CACurrentMediaTime() - start)
            for canvas in canvas.both { canvas.tileChecks = 1 }
            start = CACurrentMediaTime()
            canvas.showHeld()
            setting.append(CACurrentMediaTime() - start)
            for _ in 0..<600 where canvas.tileChecks > 0 { await pause(0.005) }
            drawing.append(CACurrentMediaTime() - start)
            assertSame(canvas.drawing.strokes.last, wanted, "and the canvas shows it")
            XCTAssertEqual(canvas.drawing.strokes.count, 2006 + round)
        }
        func middle(_ times: [Double]) -> Double { times.sorted()[times.count / 2] * 1000 }
        print(String(format: "SMOOTH-TIMING 2000 strokes: landing pass %.1f ms (%.1f ms at Standard), reading the page's ink with a stroke waiting %.1f ms, giving the canvas its drawing %.1f ms, drawn %.0f ms after that",
                     middle(landing), middle(plain), middle(reading), middle(setting), middle(drawing)))
        XCTAssertLessThan(middle(landing), 250)
        XCTAssertLessThan(middle(setting), 250)
        XCTAssertLessThan(middle(drawing), 3000)
        XCTAssertEqual(open.ink.count, 2010)
    }
}
