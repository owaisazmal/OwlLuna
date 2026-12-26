import XCTest
import PencilKit
@testable import OwlLuna

/// The highlighter's ink on a canvas of its own under the page's: multiplied into light paper, in step with the
/// page's ink, and all that an eraser kept to the highlighter can reach.
@MainActor
final class HighlighterCanvasTests: XCTestCase {
    private func mark(y: CGFloat, stamp: TimeInterval) -> PKStroke {
        let line = stroke(from: CGPoint(x: 100, y: y), to: CGPoint(x: 300, y: y), width: 20)
        return PKStroke(ink: PKInk(.marker, color: .yellow), path: PKStrokePath(controlPoints: Array(line.path), creationDate: Date(timeIntervalSince1970: stamp)))
    }

    private func line(y: CGFloat, stamp: TimeInterval) -> PKStroke {
        let line = stroke(from: CGPoint(x: 100, y: y), to: CGPoint(x: 300, y: y))
        return PKStroke(ink: line.ink, path: PKStrokePath(controlPoints: Array(line.path), creationDate: Date(timeIntervalSince1970: stamp)))
    }

    private func pen(_ color: UIColor, y: CGFloat, stamp: TimeInterval, to x: CGFloat = 300) -> PKStroke {
        let line = stroke(from: CGPoint(x: 100, y: y), to: CGPoint(x: x, y: y), width: 12)
        return PKStroke(ink: PKInk(.pen, color: color), path: PKStrokePath(controlPoints: Array(line.path), creationDate: Date(timeIntervalSince1970: stamp)))
    }

    private func stamps(_ ink: PKDrawing?) -> [TimeInterval] {
        (ink?.strokes ?? []).map { $0.path.creationDate.timeIntervalSince1970 }
    }

    private func pause(_ seconds: Double = 0.6) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private func isHighlight(_ stroke: PKStroke) -> Bool { stroke.ink.inkType == .marker }

    /// An eraser's way straight down the page at `x`, as PencilKit takes one.
    private func rub(x: CGFloat, from top: CGFloat, to bottom: CGFloat) -> PKStrokePath {
        let points = stride(from: top, through: bottom, by: 6).enumerated().map { step, y in
            PKStrokePoint(location: CGPoint(x: x, y: y), timeOffset: TimeInterval(step) / 60, size: CGSize(width: 12, height: 12), opacity: 1, force: 1,
                          azimuth: 0, altitude: .pi / 2)
        }
        return PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 9))
    }

    func testTheHighlightersInkLiesUnderThePensAndIsMultipliedIntoLightPaper() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 100, stamp: 2), line(y: 200, stamp: 3), mark(y: 200, stamp: 4)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground)
        XCTAssertEqual(stamps(canvas.drawing), [1, 3], "the pens' ink is on the page's canvas")
        XCTAssertEqual(stamps(ground.drawing), [2, 4], "and the highlighter's on the one under it")
        XCTAssertEqual(stamps(canvas.ink), [1, 2, 3, 4], "between them they hold the page's ink in its order")
        XCTAssertTrue(ground.superview === canvas.superview)
        let views = try XCTUnwrap(canvas.superview?.subviews)
        XCTAssertEqual(views.firstIndex(of: ground).map { $0 + 1 }, views.firstIndex(of: canvas), "right under it")
        XCTAssertEqual(ground.frame, canvas.frame)
        XCTAssertEqual(ground.contentOffset, canvas.contentOffset)
        XCTAssertEqual(ground.zoomScale, canvas.zoomScale)
        XCTAssertEqual(ground.layer.compositingFilter as? String, "multiplyBlendMode")
        XCTAssertNil(canvas.layer.compositingFilter, "the pens are laid over whatever is under them")
        XCTAssertEqual(canvas.accessibilityValue, "4 strokes")
        XCTAssertFalse(ground.isAccessibilityElement)

        canvas.overrideUserInterfaceStyle = .dark
        XCTAssertNil(ground.layer.compositingFilter, "on dark paper the highlighter is laid over it, as it is in what is exported")
        XCTAssertEqual(ground.overrideUserInterfaceStyle, .dark)
        canvas.overrideUserInterfaceStyle = .light
        XCTAssertEqual(ground.layer.compositingFilter as? String, "multiplyBlendMode")
    }

    func testTheHighlighterDrawsUnderThePensAndItsStrokeReachesThePage() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 100, stamp: 2)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), middle = CGPoint(x: canvas.bounds.midX, y: canvas.bounds.midY)
        canvas.take(PKInkingTool(.pen, color: .black, width: 3), ruler: false, highlighterOnly: false)
        XCTAssertNotNil(canvas.hitTest(middle, with: nil), "a pen writes on the page's canvas")
        canvas.take(PKInkingTool(.marker, color: .yellow, width: 20), ruler: true, highlighterOnly: false)
        XCTAssertNil(canvas.hitTest(middle, with: nil), "the highlighter's touches go to the canvas under it")
        XCTAssertTrue(ground.tool is PKInkingTool)
        XCTAssertTrue(ground.isRulerActive, "and the ruler is where the stroke is drawn")
        XCTAssertFalse(canvas.isRulerActive)
        XCTAssertTrue(canvas.rulerIsOut)

        ground.drawing = PKDrawing(strokes: ground.drawing.strokes + [mark(y: 300, stamp: 3)])
        await pause(0.3)
        XCTAssertEqual(stamps(open.document.loadedInk(open.page)), [1, 2, 3])
        canvas.take(PKInkingTool(.pen, color: .black, width: 3), ruler: false, highlighterOnly: false)
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [line(y: 300, stamp: 4)])
        await pause(0.3)
        XCTAssertEqual(stamps(open.document.loadedInk(open.page)), [1, 2, 3, 4], "a stroke goes last, whichever canvas it was drawn on")
        open.document.undoManager.undo()
        open.document.undoManager.undo()
        XCTAssertEqual(stamps(ground.drawing), [2])
        XCTAssertEqual(stamps(canvas.drawing), [1])
    }

    func testAnEraserKeptToTheHighlighterReachesOnlyItsInk() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 100, stamp: 2), line(y: 200, stamp: 3)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), middle = CGPoint(x: canvas.bounds.midX, y: canvas.bounds.midY)

        // An eraser at all the ink rubs on the page's canvas, where the highlighter's ink is laid for it in ink that
        // draws nothing. The canvas under it goes on showing the highlights.
        canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: false)
        XCTAssertNotNil(canvas.hitTest(middle, with: nil))
        for _ in 0..<2 {
            XCTAssertEqual(stamps(canvas.drawing), [1, 2, 3])
            XCTAssertEqual(canvas.drawing.strokes.map(UnseenInk.isUnseen), [false, true, false])
            XCTAssertEqual(stamps(ground.drawing), [2])
            XCTAssertFalse(ground.drawing.strokes.contains(where: UnseenInk.isUnseen))
            await pause()
        }
        XCTAssertEqual(stamps(canvas.ink), [1, 2, 3])
        XCTAssertFalse(canvas.ink.strokes.contains(where: UnseenInk.isUnseen), "the page's ink comes back as it was written")
        XCTAssertFalse(open.document.undoManager.canUndo, "taking up a tool is no change to the page")
        XCTAssertFalse(open.document.hasUnsavedInk(open.page))

        // Kept to the highlighter, it rubs on the canvas under the page's and finds only the highlighter's ink there.
        canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: true)
        XCTAssertNil(canvas.hitTest(middle, with: nil))
        await pause()
        XCTAssertEqual(stamps(canvas.drawing), [1, 3])
        XCTAssertEqual(stamps(ground.drawing), [2])
        XCTAssertFalse(open.document.undoManager.canUndo)
        ground.drawing = PKDrawing()
        await pause(0.3)
        XCTAssertEqual(stamps(open.document.loadedInk(open.page)), [1, 3], "what was written under the highlight is still there")
        open.document.undoManager.undo()
        XCTAssertEqual(stamps(ground.drawing), [2])
        XCTAssertEqual(stamps(canvas.ink), [1, 2, 3])

        // A stroke drawn before the ink has been handed over is kept, and nothing is doubled.
        canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: false)
        canvas.take(PKInkingTool(.pen, color: .black, width: 3), ruler: false, highlighterOnly: false)
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [line(y: 300, stamp: 4)])
        await pause(0.3)
        XCTAssertEqual(stamps(open.document.loadedInk(open.page)), [1, 2, 3, 4])
        XCTAssertEqual(stamps(ground.drawing), [2])
        XCTAssertEqual(stamps(canvas.drawing), [1, 3, 4])
    }

    /// With an eraser in hand ink reads as it did under a pen. Put on a canvas that multiplied it into the paper, white
    /// ink was lost on Charcoal and Kraft and every colour darkened.
    func testInkReadsUnderAnEraserAsItDidUnderAPen() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.evenHighlights)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.evenHighlights) }
        let pink = UIColor(red: 236 / 255, green: 90 / 255, blue: 140 / 255, alpha: 1)
        let pens = [pen(.white, y: 100, stamp: 1), pen(pink, y: 160, stamp: 2), pen(.white, y: 220, stamp: 3, to: 180)]
        let cases: [(paper: PaperColor, marked: Bool, even: Bool)] = [(.charcoal, true, false), (.charcoal, true, true), (.kraft, false, false),
                                                                      (.kraft, true, false), (.kraft, true, true)]
        for (paper, marked, even) in cases {
            UserDefaults.standard.set(even, forKey: SettingsKey.evenHighlights)
            let open = try await OpenPage.open(self, ink: pens + (marked ? [mark(y: 220, stamp: 4)] : []), paper: paper)
            let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), window = try XCTUnwrap(canvas.window), scale = canvas.zoomScale
            // The white line, the pink one, the highlight if there is one, white ink written where it lies, and bare
            // paper, once the canvases have drawn.
            let places = [CGPoint(x: 200, y: 100), CGPoint(x: 200, y: 160), CGPoint(x: 250, y: 220), CGPoint(x: 140, y: 220), CGPoint(x: 200, y: 60)]
            func seen() async -> [[Int]] {
                var last: [[Int]] = []
                await waitUntil(after: 0.3, every: 0.3) {
                    let screen = Screen(window), before = last
                    last = places.map { screen.color(at: canvas.convert(CGPoint(x: $0.x * scale, y: $0.y * scale), to: window)) }
                    return last == before && last[0] != last[4] && last[1] != last[4] && (!marked || last[2] != last[4])
                }
                return last
            }
            func assertSeen(_ written: [[Int]], _ message: String, line: UInt = #line) async {
                let now = await seen()
                for (now, was) in zip(now, written) {
                    for channel in 0..<3 { XCTAssertEqual(now[channel], was[channel], accuracy: 2, "\(message) on \(paper), even \(even): \(now) and \(was)", line: line) }
                }
            }
            let written = await seen()
            XCTAssertGreaterThan(written[0][0], 250, "white ink shows on \(paper)")
            XCTAssertNotEqual(written[1], written[4])
            XCTAssertGreaterThan(written[3][2], 250, "and over a highlight")
            if marked { XCTAssertNotEqual(written[2], written[4], "the highlight shows too") }

            canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: false)
            if even { await waitUntil { canvas.drawing.strokes.isEmpty } }
            await pause()
            if even {
                XCTAssertEqual(stamps(canvas.drawing), [], "kept even, the ink is on the canvas under the page's")
            } else {
                XCTAssertEqual(stamps(ground.drawing), marked ? [4] : [], "the canvas under the page's shows the highlights and no more")
                XCTAssertEqual(ground.layer.compositingFilter as? String, paper == .charcoal ? nil : "multiplyBlendMode")
            }
            await assertSeen(written, "with an eraser in hand")
            canvas.take(PKInkingTool(.pen, color: .black, width: 3), ruler: false, highlighterOnly: false)
            await waitUntil { canvas.drawing.strokes.count == pens.count }
            await assertSeen(written, "and with a pen again")
            window.isHidden = true
        }
    }

    /// What an eraser at all the ink takes of a highlight goes from the canvas that shows it.
    func testWhatAnEraserTakesOfAHighlightGoesFromTheCanvasThatShowsIt() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 100, stamp: 2), mark(y: 200, stamp: 3)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), written = open.ink
        canvas.take(PKEraserTool(.bitmap), ruler: false, highlighterOnly: false)
        await pause()
        XCTAssertEqual(ground.layer.compositingFilter as? String, "multiplyBlendMode", "highlights are multiplied in as they are under a pen")
        XCTAssertNil(canvas.layer.compositingFilter)

        if #available(iOS 27.0, *) {
            // PencilKit's pixel eraser goes down through the line and the highlight on it.
            canvas.drawing = canvas.drawing.erasingPath(rub(x: 200, from: 60, to: 140))
            await pause(0.3)
            XCTAssertEqual(stamps(PKDrawing(strokes: open.ink)), [1, 1, 2, 2, 3])
            XCTAssertFalse(open.ink.contains(where: UnseenInk.isUnseen), "what reaches the document is in its own ink")
            XCTAssertEqual(stamps(ground.drawing), [2, 2, 3], "the canvas under has the two pieces to show")
            XCTAssertEqual(ground.drawing.strokes.map { $0.ink.color.cgColor.components }, Array(repeating: written[1].ink.color.cgColor.components, count: 3))
            XCTAssertEqual(ground.drawing.strokes.map { $0.mask != nil }, [true, true, false])
            XCTAssertTrue(canvas.drawing.strokes.filter(isHighlight).allSatisfy(UnseenInk.isUnseen), "and on the page's canvas they stay unseen")
            open.document.undoManager.undo()
            XCTAssertEqual(stamps(ground.drawing), [2, 3])
            XCTAssertEqual(stamps(canvas.ink), [1, 2, 3])
        }

        // The object eraser takes a highlight whole.
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes.filter { $0.path.creationDate.timeIntervalSince1970 != 3 })
        await pause(0.3)
        XCTAssertEqual(stamps(PKDrawing(strokes: open.ink)), [1, 2])
        XCTAssertEqual(stamps(ground.drawing), [2])
        open.document.undoManager.undo()
        XCTAssertEqual(stamps(ground.drawing), [2, 3])
        XCTAssertEqual(stamps(canvas.drawing), [1, 2, 3])

        canvas.take(PKInkingTool(.pen, color: .black, width: 3), ruler: false, highlighterOnly: false)
        XCTAssertEqual(stamps(canvas.drawing), [1], "with a pen again the page's canvas holds the pens' ink alone, at once: nothing is laid under a stroke begun straight away")
        await pause()
        XCTAssertEqual(stamps(canvas.drawing), [1])
        XCTAssertEqual(stamps(ground.drawing), [2, 3])
        XCTAssertFalse(open.ink.contains(where: UnseenInk.isUnseen))
    }

    /// PencilKit says what an eraser took only when it lifts. Until then the eraser's way is mirrored on the canvas
    /// that shows the highlights.
    func testAnErasersWayIsMirroredOnTheHighlightsUntilPencilKitSaysWhatItTook() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 100, stamp: 2), mark(y: 200, stamp: 3)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), window = try XCTUnwrap(canvas.window), scale = ground.zoomScale
        func color(_ x: CGFloat, _ y: CGFloat) -> [Int] {
            Screen(window).color(at: ground.convert(CGPoint(x: x * scale, y: y * scale), to: window))
        }
        canvas.take(PKEraserTool(.bitmap), ruler: false, highlighterOnly: false)
        await waitUntil(after: 0.6, every: 0.2) { color(250, 200) != [255, 255, 255] && color(250, 102.5) != [255, 255, 255] }
        // The lower highlight, and the upper one clear of the pen's line along it.
        let marked = color(250, 200), upper = color(250, 102.5)
        XCTAssertNotEqual(marked, [255, 255, 255])
        XCTAssertNotEqual(upper, [255, 255, 255])

        // The pixel eraser's sweep is cut out of the highlight it crosses, and nothing is where no highlight is near.
        canvas.rubGround(from: CGPoint(x: 200, y: 300), to: CGPoint(x: 260, y: 300), width: 20)
        XCTAssertNil(ground.layer.mask)
        canvas.rubGround(from: CGPoint(x: 200, y: 170), to: CGPoint(x: 200, y: 230), width: 20)
        canvas.rubGround(from: CGPoint(x: 280, y: 200), to: CGPoint(x: 280, y: 200), width: 20)
        XCTAssertEqual(color(200, 200), [255, 255, 255], "the paper shows where it rubbed")
        XCTAssertEqual(color(208, 200), [255, 255, 255])
        XCTAssertEqual(color(214, 200), marked, "and the highlight beside it")
        XCTAssertEqual(color(280, 200), [255, 255, 255], "a rub that goes nowhere is a dot")
        XCTAssertEqual(color(250, 200), marked)
        XCTAssertEqual(color(250, 102.5), upper)
        XCTAssertEqual(stamps(ground.drawing), [2, 3], "the canvas keeps the stroke until PencilKit says what was taken")

        if #available(iOS 27.0, *) {
            // PencilKit says: the canvas under draws what is left, and then nothing is cut out of it.
            canvas.drawing = canvas.drawing.erasingPath(rub(x: 200, from: 170, to: 230))
            XCTAssertEqual(stamps(ground.drawing), [2, 3, 3])
            XCTAssertNotNil(ground.layer.mask, "cut until what is left has been drawn")
            await waitUntil(after: 0.6, every: 0.2) { ground.layer.mask == nil && color(200, 200) == [255, 255, 255] }
            XCTAssertNil(ground.layer.mask)
            XCTAssertEqual(color(250, 200), marked)
            XCTAssertEqual(color(200, 200), [255, 255, 255])
            XCTAssertEqual(color(280, 200), marked, "where PencilKit took nothing the highlight is back")
            // A sweep PencilKit took nothing by is forgotten at once: the canvas under shows what is left already.
            canvas.rubGround(from: CGPoint(x: 130, y: 170), to: CGPoint(x: 130, y: 230), width: 20)
            XCTAssertNotNil(ground.layer.mask)
            canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes)
            XCTAssertNil(ground.layer.mask)
            open.document.undoManager.undo()
            open.document.undoManager.undo()
            await waitUntil(after: 0.6, every: 0.2) { color(200, 200) == marked }
            XCTAssertEqual(color(200, 200), marked, "undone, the highlight is whole")
        }

        // The object eraser takes the highlight it passes over off the canvas that shows it, and no other.
        canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: false)
        canvas.rubGround(from: CGPoint(x: 150, y: 60), to: CGPoint(x: 150, y: 84), width: nil)
        XCTAssertEqual(stamps(ground.drawing), [2, 3], "a little way off it takes nothing")
        canvas.rubGround(from: CGPoint(x: 150, y: 84), to: CGPoint(x: 150, y: 100), width: nil)
        XCTAssertEqual(stamps(ground.drawing), [3])
        XCTAssertEqual(stamps(canvas.ink), [1, 2, 3], "the page has it until PencilKit says")
        await waitUntil(after: 0.6, every: 0.2) { color(250, 102.5) == [255, 255, 255] }
        XCTAssertEqual(color(250, 102.5), [255, 255, 255])
        XCTAssertEqual(color(250, 200), marked)
        // PencilKit took nothing after all: the highlight is given back.
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes)
        XCTAssertEqual(stamps(ground.drawing), [2, 3])
        await waitUntil(after: 0.6, every: 0.2) { color(250, 102.5) == upper }
        XCTAssertEqual(color(250, 102.5), upper)
        XCTAssertEqual(stamps(PKDrawing(strokes: open.ink)), [1, 2, 3])
    }

    /// PencilKit's recogniser begins seconds into a finger's rub, so the mirror follows the touch itself.
    func testTheMirrorFollowsAnErasersTouchFromWhereItLands() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 100, stamp: 2), mark(y: 200, stamp: 3)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), window = try XCTUnwrap(canvas.window), scale = canvas.zoomScale
        func color(_ x: CGFloat, _ y: CGFloat) -> [Int] {
            Screen(window).color(at: ground.convert(CGPoint(x: x * scale, y: y * scale), to: window))
        }
        let hands = [NSObject(), NSObject()], finger = ObjectIdentifier(hands[0]), other = ObjectIdentifier(hands[1])
        func touch(_ id: ObjectIdentifier, _ phase: UITouch.Phase, pencil: Bool = false, alone: Bool = true, way: [CGPoint] = []) {
            canvas.follow(id, isPencil: pencil, phase: phase, alone: alone, way: way.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, on: canvas)
        }
        let across = [CGPoint(x: 200, y: 170), CGPoint(x: 200, y: 230)], paper = [255, 255, 255]
        canvas.drawingPolicy = .anyInput
        // The eraser is 20 points wide on the screen, so it reaches `half` each side of its way on the page.
        let half = 10 / scale
        canvas.take(PKEraserTool(.fixedWidthBitmap, width: 20), ruler: false, highlighterOnly: false)
        await waitUntil(after: 0.6, every: 0.2) { color(200, 200) != paper }
        let marked = color(200, 200)
        XCTAssertNotEqual(marked, paper)

        // A finger's rub is cut out of the highlight as it goes, though PencilKit's recogniser has not begun.
        touch(finger, .began)
        touch(finger, .moved, way: across)
        XCTAssertEqual(canvas.drawingGestureRecognizer.state, .possible)
        XCTAssertEqual(color(200, 200), paper)
        XCTAssertEqual(color(200 + half - 2, 200), paper)
        XCTAssertEqual(color(200 + half + 2, 200), marked, "as wide as the eraser")
        touch(finger, .ended)
        XCTAssertEqual(color(200, 200), paper, "PencilKit says what it took in a moment")
        await waitUntil(after: 0.6) { ground.layer.mask == nil }
        XCTAssertEqual(color(200, 200), marked, "it took nothing, so the highlight is whole")
        XCTAssertNil(ground.layer.mask)

        // A second finger makes it a scroll or a pinch: the highlight is whole at once.
        touch(finger, .began)
        touch(finger, .moved, way: across)
        XCTAssertNotNil(ground.layer.mask)
        touch(other, .began, alone: false)
        XCTAssertNil(ground.layer.mask)
        touch(finger, .moved, way: across)
        XCTAssertNil(ground.layer.mask, "and the first finger is followed no more")
        touch(other, .ended)
        touch(finger, .ended)
        XCTAssertEqual(color(200, 200), marked)

        // A cancelled touch rubbed nothing out.
        touch(finger, .began)
        touch(finger, .moved, way: across)
        XCTAssertNotNil(ground.layer.mask)
        touch(finger, .cancelled)
        XCTAssertNil(ground.layer.mask)

        // Where only the Pencil draws, a finger rubs nothing, and the Pencil is followed with a hand on the page.
        canvas.drawingPolicy = .pencilOnly
        touch(finger, .began)
        touch(finger, .moved, way: across)
        XCTAssertNil(ground.layer.mask)
        touch(other, .began, pencil: true, alone: false)
        touch(other, .moved, pencil: true, alone: false, way: across)
        XCTAssertEqual(color(200, 200), paper)
        touch(other, .cancelled, pencil: true, alone: false)
        XCTAssertNil(ground.layer.mask)
        touch(finger, .ended)
        canvas.drawingPolicy = .anyInput

        // The object eraser takes the highlight it passes over off the canvas that shows it, and gives it back.
        canvas.take(PKEraserTool(.vector), ruler: false, highlighterOnly: false)
        touch(finger, .began)
        touch(finger, .moved, way: [CGPoint(x: 150, y: 60), CGPoint(x: 150, y: 100)])
        XCTAssertEqual(stamps(ground.drawing), [3])
        touch(finger, .cancelled)
        XCTAssertEqual(stamps(ground.drawing), [2, 3])

        // An eraser kept to the highlighter rubs on the canvas under, which PencilKit itself shows rubbed.
        canvas.take(PKEraserTool(.fixedWidthBitmap, width: 20), ruler: false, highlighterOnly: true)
        touch(finger, .began)
        touch(finger, .moved, way: across)
        XCTAssertNil(ground.layer.mask)
        touch(finger, .ended)
        await pause()
        XCTAssertEqual(stamps(canvas.ink), [1, 2, 3])
        XCTAssertFalse(open.ink.contains(where: UnseenInk.isUnseen))
    }

    /// The zoom window's canvas takes all the ink for PencilKit's own lasso. A highlight is shown once, by one of the
    /// two canvases, whichever tool follows which: PencilKit goes on drawing a stroke it knows as it first had it.
    func testAHighlightShowsOnceWhicheverToolFollowsTheLasso() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, stamp: 1), mark(y: 200, stamp: 2)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground), window = try XCTUnwrap(canvas.window), scale = ground.zoomScale
        canvas.lassoesItself = true
        func color() -> [Int] { Screen(window).color(at: ground.convert(CGPoint(x: 250 * scale, y: 200 * scale), to: window)) }
        let pen = PKInkingTool(.pen, color: .black, width: 3), lasso = PKLassoTool(), eraser = PKEraserTool(.bitmap)
        canvas.take(pen, ruler: false, highlighterOnly: false)
        await waitUntil(after: 0.6, every: 0.2) { color() != [255, 255, 255] }
        let marked = color()
        XCTAssertNotEqual(marked, [255, 255, 255])
        let turns: [(String, PKTool)] = [
            ("lasso", lasso), ("eraser", eraser), ("lasso", lasso), ("pen", pen), ("eraser", eraser),
            ("pen", pen), ("lasso", lasso), ("pen", pen), ("eraser", eraser), ("lasso", lasso),
        ]
        for (turn, (name, tool)) in turns.enumerated() {
            canvas.take(tool, ruler: false, highlighterOnly: false)
            var seen: [Int] = []
            func isMarked() -> Bool { zip(seen, marked).allSatisfy { abs($0 - $1) <= 3 } }
            await waitUntil(20, after: 0.6, every: 0.2) {
                seen = color()
                return isMarked()
            }
            XCTAssertTrue(isMarked(), "turn \(turn), the \(name): \(seen) against \(marked)")
            XCTAssertEqual(stamps(canvas.ink), [1, 2])
            XCTAssertFalse(open.ink.contains(where: UnseenInk.isUnseen))
            guard tool is PKEraserTool else { continue }
            // Only the canvas under draws it: what the eraser's mirror cuts there shows the paper.
            canvas.rubGround(from: CGPoint(x: 250, y: 170), to: CGPoint(x: 250, y: 230), width: 20)
            XCTAssertEqual(color(), [255, 255, 255], "turn \(turn)")
            canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes)
            XCTAssertNil(ground.layer.mask)
        }
    }
}
