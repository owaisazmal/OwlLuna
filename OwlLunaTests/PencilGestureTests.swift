import XCTest
import PencilKit
@testable import OwlLuna

/// Scribble to erase, circle and hold to select, and what a double-tap of the Pencil does.
@MainActor
final class PencilGestureTests: XCTestCase {
    private func setScribbleErasing(_ enabled: Bool?) {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.scribbleErases)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.scribbleErases) }
        UserDefaults.standard.set(enabled, forKey: SettingsKey.scribbleErases)
    }

    private func along(_ corners: [CGPoint], spacing: CGFloat = 4) -> [CGPoint] {
        var points: [CGPoint] = []
        for (a, b) in zip(corners, corners.dropFirst()) {
            let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / spacing))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps), wobble = sin(CGFloat(points.count) * 12.9898) * 1.2
                points.append(CGPoint(x: a.x + (b.x - a.x) * t + wobble, y: a.y + (b.y - a.y) * t - wobble))
            }
        }
        return points + [corners[corners.count - 1]]
    }

    /// Back and forth between x = `left` and x = `right`, drifting down from `top` by `drift` in all.
    private func scratch(left: CGFloat = 100, right: CGFloat = 220, top: CGFloat = 100, drift: CGFloat = 24, sweeps: Int = 8) -> [CGPoint] {
        along((0...sweeps).map { CGPoint(x: $0 % 2 == 0 ? left : right, y: top + drift * CGFloat($0) / CGFloat(sweeps)) })
    }

    private func curve(_ count: Int = 160, _ point: (CGFloat) -> CGPoint) -> [CGPoint] {
        (0...count).map { point(CGFloat($0) / CGFloat(count)) }
    }

    private func ring(centre: CGPoint, radius: CGFloat, turns: CGFloat = 1.03) -> [CGPoint] {
        curve(90) { CGPoint(x: centre.x + radius * cos($0 * turns * 2 * .pi), y: centre.y + radius * sin($0 * turns * 2 * .pi)) }
    }

    /// Narrow oval doodles like the recording, with a little drift on each lap.
    private func coils(turns: CGFloat = 5.2) -> [CGPoint] {
        curve(500) { t in
            CGPoint(x: 160 + 55 * cos(t * turns * 2 * .pi) + 3 * t, y: 112 + 12 * sin(t * turns * 2 * .pi) + 2 * t)
        }
    }

    private func pen(_ points: [CGPoint], ink: PKInkingTool.InkType = .pen) -> PKStroke {
        let path = PKStrokePath(controlPoints: points.enumerated().map { index, point in
            PKStrokePoint(location: point, timeOffset: Double(index) * 0.005, size: CGSize(width: 3, height: 3), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }, creationDate: Date(timeIntervalSince1970: 1_790_000_100))
        return PKStroke(ink: PKInk(ink, color: .black), path: path)
    }

    private var mmm: [CGPoint] {
        curve { CGPoint(x: 100 + 90 * $0, y: 120 - 18 * abs(sin($0 * 6 * .pi))) }
    }

    private var www: [CGPoint] {
        along((0...12).map { CGPoint(x: 100 + 9 * CGFloat($0), y: $0 % 2 == 0 ? 100 : 124) })
    }

    private var spring: [CGPoint] {
        curve(300) { CGPoint(x: 100 + 150 * $0 + 14 * cos($0 * 16 * .pi), y: 120 + 14 * sin($0 * 16 * .pi)) }
    }

    func testAScratchingOutIsToldFromWriting() {
        XCTAssertTrue(ScribbleRecognizer.isZigzag(scratch()))
        XCTAssertGreaterThanOrEqual(ScribbleRecognizer.reversals(scratch()), 7)
        XCTAssertTrue(ScribbleRecognizer.isZigzag(scratch(sweeps: 6)), "five turns are enough")
        XCTAssertTrue(ScribbleRecognizer.isZigzag(scratch(left: 100, right: 130, top: 100, drift: 6)), "a small one over one letter")
        let slanted = scratch().map { ShapeRecognizer.rotate($0, about: CGPoint(x: 160, y: 110), by: 0.7) }
        XCTAssertTrue(ScribbleRecognizer.isZigzag(slanted), "whichever way it runs")
        let round = curve(400) { CGPoint(x: 160 + 50 * cos($0 * 10 * .pi) + 8 * $0, y: 110 + 12 * sin($0 * 10 * .pi)) }
        XCTAssertTrue(ScribbleRecognizer.isZigzag(round), "scratching in flat loops counts too")

        XCTAssertFalse(ScribbleRecognizer.isZigzag(scratch(sweeps: 4)), "a few passes could be a letter")
        XCTAssertFalse(ScribbleRecognizer.isZigzag(mmm))
        XCTAssertEqual(ScribbleRecognizer.reversals(mmm), 0)
        XCTAssertFalse(ScribbleRecognizer.isZigzag(www), "a row of letters runs one way along its length")
        XCTAssertFalse(ScribbleRecognizer.isZigzag(spring))
        XCTAssertFalse(ScribbleRecognizer.isZigzag(curve { CGPoint(x: 100 + 200 * $0, y: 150 + 5 * sin($0 * 14 * .pi)) }), "a wavy underline")
        XCTAssertFalse(ScribbleRecognizer.isZigzag(along([CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 110)])))
        XCTAssertFalse(ScribbleRecognizer.isZigzag(ring(centre: CGPoint(x: 200, y: 200), radius: 60)))
        XCTAssertFalse(ScribbleRecognizer.isZigzag(along([CGPoint(x: 100, y: 100), CGPoint(x: 104, y: 100), CGPoint(x: 100, y: 101), CGPoint(x: 104, y: 101)])), "a dot")
        XCTAssertFalse(ScribbleRecognizer.isZigzag([]))
    }

    private func setScribbleSensitivity(_ level: String?) {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.scribbleSensitivity)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.scribbleSensitivity) }
        UserDefaults.standard.set(level, forKey: SettingsKey.scribbleSensitivity)
    }

    /// One-stroke capitals turn back three times along their height, however narrow: M with its V reaching down, and W.
    private var capitals: [(name: String, points: [CGPoint])] {
        [("M 30×60", along([CGPoint(x: 100, y: 160), CGPoint(x: 100, y: 100), CGPoint(x: 115, y: 124), CGPoint(x: 130, y: 100), CGPoint(x: 130, y: 160)])),
         ("M 20×60", along([CGPoint(x: 100, y: 160), CGPoint(x: 100, y: 100), CGPoint(x: 110, y: 140), CGPoint(x: 120, y: 100), CGPoint(x: 120, y: 160)])),
         ("M 12×30", along([CGPoint(x: 100, y: 130), CGPoint(x: 100, y: 100), CGPoint(x: 106, y: 120), CGPoint(x: 112, y: 100), CGPoint(x: 112, y: 130)])),
         ("W 30×60", along([CGPoint(x: 100, y: 100), CGPoint(x: 108, y: 160), CGPoint(x: 115, y: 124), CGPoint(x: 122, y: 160), CGPoint(x: 130, y: 100)])),
         ("W 20×60", along([CGPoint(x: 100, y: 100), CGPoint(x: 105, y: 160), CGPoint(x: 110, y: 120), CGPoint(x: 115, y: 160), CGPoint(x: 120, y: 100)]))]
    }

    /// A line gone over again, there and back twice.
    private var retraced: [CGPoint] {
        along([CGPoint(x: 100, y: 100), CGPoint(x: 200, y: 100), CGPoint(x: 100, y: 100), CGPoint(x: 200, y: 100), CGPoint(x: 100, y: 100)])
    }

    func testEachSensitivityHasItsOwnThresholdsAndStandardIsAsBefore() {
        XCTAssertEqual(ScribbleSensitivity.allCases, [.stricter, .standard, .easier])
        XCTAssertEqual(ScribbleSensitivity.standard.thresholds, ScribbleRecognizer.Thresholds(reversals: 5, density: 4, cover: 0.5))
        XCTAssertEqual(ScribbleSensitivity.standard.thresholds, .standard)
        XCTAssertEqual(ScribbleSensitivity.stricter.thresholds, ScribbleRecognizer.Thresholds(reversals: 7, density: 4, cover: 2.0 / 3))
        XCTAssertEqual(ScribbleSensitivity.easier.thresholds, ScribbleRecognizer.Thresholds(reversals: 4, density: 3.5, cover: 1.0 / 3))
        for (strict, easy) in zip(ScribbleSensitivity.allCases, ScribbleSensitivity.allCases.dropFirst()) {
            let a = strict.thresholds, b = easy.thresholds
            XCTAssertTrue(a.reversals > b.reversals && a.density >= b.density && a.cover > b.cover, "\(easy) asks less than \(strict)")
        }
        XCTAssertEqual(ScribbleSensitivity.allCases.map(\.displayName), ["Stricter", "Standard", "Easier"])

        setScribbleSensitivity(nil)
        XCTAssertEqual(ScribbleSensitivity.current, .standard, "nobody's scribble changes on update")
        UserDefaults.standard.set("easier", forKey: SettingsKey.scribbleSensitivity)
        XCTAssertEqual(ScribbleSensitivity.current, .easier)
        UserDefaults.standard.set("stricter", forKey: SettingsKey.scribbleSensitivity)
        XCTAssertEqual(ScribbleSensitivity.current, .stricter)
        UserDefaults.standard.set("loosest", forKey: SettingsKey.scribbleSensitivity)
        XCTAssertEqual(ScribbleSensitivity.current, .standard, "a value it doesn't know is Standard")
    }

    func testEasierTakesAShortLooseScribbleAndStillNotWriting() {
        let easier = ScribbleSensitivity.easier.thresholds, stricter = ScribbleSensitivity.stricter.thresholds
        let short = scratch(drift: 120, sweeps: 5)
        XCTAssertEqual(ScribbleRecognizer.reversals(short), 4)
        XCTAssertTrue(ScribbleRecognizer.isZigzag(short, easier), "five sweeps as tall as they are wide")
        XCTAssertFalse(ScribbleRecognizer.isZigzag(short), "four turns are not enough for Standard")
        XCTAssertTrue(ScribbleRecognizer.isZigzag(scratch(sweeps: 5), easier))
        for level in ScribbleSensitivity.allCases {
            XCTAssertFalse(ScribbleRecognizer.isZigzag(scratch(sweeps: 4), level.thresholds), "three turns are never a scribble")
        }
        XCTAssertFalse(ScribbleRecognizer.isZigzag(scratch(drift: 200, sweeps: 5), easier), "nor five sweeps spread down the page")

        for capital in capitals {
            XCTAssertEqual(ScribbleRecognizer.reversals(capital.points), 3, "\(capital.name) turns back three times")
        }
        XCTAssertEqual(ScribbleRecognizer.reversals(retraced), 3)
        let wavy = curve { CGPoint(x: 100 + 200 * $0, y: 150 + 5 * sin($0 * 14 * .pi)) }
        for writing in [mmm, www, spring, retraced, wavy] + capitals.map(\.points) {
            XCTAssertFalse(ScribbleRecognizer.isZigzag(writing, easier), "writing is still writing")
            let under = [along([CGPoint(x: 110, y: 112), CGPoint(x: 180, y: 114)])]
            XCTAssertEqual(ScribbleRecognizer.erased(by: writing, from: under, easier), [])
        }
        let dot = along([CGPoint(x: 109, y: 128), CGPoint(x: 111, y: 129), CGPoint(x: 110, y: 131)])
        XCTAssertEqual(ScribbleRecognizer.erased(by: capitals[1].points, from: [dot], easier), [], "an M written by an i's dot leaves it")

        let partly = along([CGPoint(x: 180, y: 112), CGPoint(x: 300, y: 114)])
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: [partly], easier), [0], "a stroke a third under the scribble goes")
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: [partly]), [], "Standard wants half of it")

        let margin = along([CGPoint(x: 160, y: 20), CGPoint(x: 160, y: 700)])
        let beside = along([CGPoint(x: 226, y: 100), CGPoint(x: 232, y: 124)])
        let box = along([CGPoint(x: 96, y: 96), CGPoint(x: 224, y: 96), CGPoint(x: 224, y: 128), CGPoint(x: 96, y: 128), CGPoint(x: 96, y: 97)])
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: [margin, beside], easier), [], "a line only crossed and a stroke beside it stay")
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(left: 90, right: 230, top: 99), from: [box], easier), [], "an outline being filled in stays")
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(top: 104), from: [scratch()], easier), [], "going over shading again keeps it")

        XCTAssertFalse(ScribbleRecognizer.isZigzag(short, stricter))
    }

    func testStricterWantsSevenTurnsOverTwoThirdsOfAStroke() {
        let stricter = ScribbleSensitivity.stricter.thresholds
        XCTAssertTrue(ScribbleRecognizer.isZigzag(scratch(), stricter), "seven turns")
        XCTAssertFalse(ScribbleRecognizer.isZigzag(scratch(sweeps: 7), stricter), "six are not enough")
        XCTAssertTrue(ScribbleRecognizer.isZigzag(scratch(sweeps: 7)), "though Standard takes them")

        let word = [along([CGPoint(x: 110, y: 104), CGPoint(x: 118, y: 120)]), along([CGPoint(x: 130, y: 104), CGPoint(x: 150, y: 118)])]
        let halfUnder = along([CGPoint(x: 140, y: 112), CGPoint(x: 300, y: 114)])
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: word + [halfUnder]), [0, 1, 2])
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: word + [halfUnder], stricter), [0, 1], "a stroke half under it stays")
        for writing in [mmm, www, spring, retraced] + capitals.map(\.points) {
            XCTAssertFalse(ScribbleRecognizer.isZigzag(writing, stricter))
        }
    }

    func testTheCanvasErasesAtTheSensitivitySettingsChose() async throws {
        setScribbleErasing(true)
        setScribbleSensitivity(nil)
        let open = try await OpenPage.open(self, ink: written)
        let short = pen(scratch(drift: 60, sweeps: 5))
        await open.draw(short)
        XCTAssertEqual(open.ink.count, 4, "at Standard a short loose scribble is ink")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 3)

        UserDefaults.standard.set(ScribbleSensitivity.easier.rawValue, forKey: SettingsKey.scribbleSensitivity)
        await open.draw(short)
        XCTAssertEqual(open.ink.count, 1, "at Easier it erases the writing under it")
        XCTAssertEqual(open.document.undoManager.undoActionName, "Scribble Erase")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 3)

        UserDefaults.standard.set(ScribbleSensitivity.stricter.rawValue, forKey: SettingsKey.scribbleSensitivity)
        await open.draw(pen(scratch(sweeps: 7)))
        XCTAssertEqual(open.ink.count, 4, "at Stricter six turns are ink")
        open.document.undoManager.undo()
        await pause(0.2)
        await open.draw(pen(scratch()))
        XCTAssertEqual(open.ink.count, 1, "and seven erase")
    }

    func testAScribbleErasesOnlyTheInkUnderIt() {
        let word = [along([CGPoint(x: 110, y: 104), CGPoint(x: 118, y: 120)]), along([CGPoint(x: 130, y: 104), CGPoint(x: 150, y: 118)]),
                    along([CGPoint(x: 170, y: 106), CGPoint(x: 205, y: 116)])]
        let elsewhere = along([CGPoint(x: 100, y: 300), CGPoint(x: 220, y: 300)])
        let margin = along([CGPoint(x: 160, y: 20), CGPoint(x: 160, y: 700)])
        let beside = along([CGPoint(x: 226, y: 100), CGPoint(x: 232, y: 124)])
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: word + [elsewhere, margin, beside]), [0, 1, 2],
                       "ink elsewhere, a long line only crossed, and a stroke just beside the scribble all stay")
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: []), [], "on bare paper it is writing")
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: [elsewhere]), [])

        let thin = scratch(top: 110, drift: 2)
        XCTAssertEqual(ScribbleRecognizer.erased(by: thin, from: [along([CGPoint(x: 105, y: 114), CGPoint(x: 215, y: 115)])]), [0], "scratching along a line takes the line")

        let upright = scratch().map { ShapeRecognizer.rotate($0, about: CGPoint(x: 160, y: 112), by: .pi / 2) }
        XCTAssertEqual(ScribbleRecognizer.erased(by: upright, from: [scratch()]), [], "cross-hatching: shading over shading erases nothing")
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(top: 104), from: [scratch()]), [], "nor does going over it again")

        let box = along([CGPoint(x: 96, y: 96), CGPoint(x: 224, y: 96), CGPoint(x: 224, y: 128), CGPoint(x: 96, y: 128), CGPoint(x: 96, y: 97)])
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(left: 90, right: 230, top: 99), from: [box]), [], "a shape being filled in keeps its outline")
        let letter = ring(centre: CGPoint(x: 140, y: 112), radius: 9)
        XCTAssertEqual(ScribbleRecognizer.erased(by: scratch(), from: [letter]), [0], "an o in a word that is scratched out goes")

        for writing in [mmm, www, spring] {
            let under = [along([CGPoint(x: 110, y: 112), CGPoint(x: 180, y: 114)])]
            XCTAssertEqual(ScribbleRecognizer.erased(by: writing, from: under), [], "writing over ink is still writing")
            XCTAssertFalse(ScribbleRecognizer.covered(by: writing, in: under).isEmpty, "though it does lie over it")
        }
        let underline = curve { CGPoint(x: 100 + 120 * $0, y: 126 + 3 * sin($0 * 14 * .pi)) }
        XCTAssertEqual(ScribbleRecognizer.erased(by: underline, from: word), [])
    }

    func testStrokesAreErasedFromADrawing() throws {
        let drawing = PKDrawing(strokes: [stroke(from: CGPoint(x: 110, y: 110), to: CGPoint(x: 200, y: 114)),
                                          stroke(from: CGPoint(x: 100, y: 400), to: CGPoint(x: 300, y: 400)),
                                          stroke(from: CGPoint(x: 120, y: 104), to: CGPoint(x: 150, y: 120))])
        let erased = try XCTUnwrap(PencilGestures.erasing(pen(scratch()), from: drawing))
        XCTAssertEqual(erased.count, 2)
        XCTAssertEqual(erased.drawing.strokes.count, 1)
        XCTAssertEqual(erased.drawing.strokes[0].renderBounds.midY, 400, accuracy: 3)
        XCTAssertNil(PencilGestures.erasing(pen(scratch(top: 500)), from: drawing), "nothing under it: it stays as ink")
        XCTAssertNil(PencilGestures.erasing(pen(mmm), from: drawing))

        XCTAssertTrue(PencilGestures.writes(PKInkingTool(.pen)))
        XCTAssertTrue(PencilGestures.writes(PKInkingTool(.pencil)))
        XCTAssertTrue(PencilGestures.writes(PKInkingTool(.fountainPen)))
        XCTAssertFalse(PencilGestures.writes(PKInkingTool(.marker)), "highlighting goes back and forth over words")
        XCTAssertFalse(PencilGestures.writes(PKInkingTool(.crayon)))
        XCTAssertFalse(PencilGestures.writes(PKEraserTool(.vector)))
        XCTAssertFalse(PencilGestures.writes(PKLassoTool()))
        XCTAssertTrue(PencilGestures.circleSelects, "circle and hold remains on until it is turned off")
    }

    func testScribbleErasingIsOptInAndHonorsSavedPreferences() {
        setScribbleErasing(nil)
        XCTAssertFalse(PencilGestures.scribbleErases, "an unset preference must not erase a drawing gesture")
        UserDefaults.standard.set(true, forKey: SettingsKey.scribbleErases)
        XCTAssertTrue(PencilGestures.scribbleErases, "an existing opt-in is preserved")
        UserDefaults.standard.set(false, forKey: SettingsKey.scribbleErases)
        XCTAssertFalse(PencilGestures.scribbleErases, "an explicit opt-out is preserved")
    }

    func testOvalDoodlesStayOnTheCanvasAndUndoRedoWithScribbleErasingOff() async throws {
        setScribbleErasing(nil)
        let turn = { (point: CGPoint) in ShapeRecognizer.rotate(point, about: CGPoint(x: 160, y: 112), by: -1.1) }
        let earlier = pen(coils(turns: 1.8).map(turn))
        let doodle = pen(coils().map(turn))
        XCTAssertNotNil(PencilGestures.erasing(doodle, from: PKDrawing(strokes: [earlier])),
                        "this oval pattern would trigger the optional erase recognizer")
        let open = try await OpenPage.open(self, ink: [earlier])
        await open.draw(doodle)
        XCTAssertEqual(open.ink.count, 2, "the earlier oval and the new doodle both remain in the document")
        XCTAssertEqual(open.canvas.drawing.strokes.count, 2)
        XCTAssertNotEqual(open.document.undoManager.undoActionName, "Scribble Erase")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 1)
        XCTAssertEqual(open.canvas.drawing.strokes.count, 1)
        open.document.undoManager.redo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 2)
        XCTAssertEqual(open.canvas.drawing.strokes.count, 2)

        UserDefaults.standard.set(false, forKey: SettingsKey.scribbleErases)
        await open.draw(doodle)
        XCTAssertEqual(open.ink.count, 3, "explicitly turning the gesture off also keeps the ink")
        XCTAssertEqual(open.canvas.drawing.strokes.count, 3)
    }

    func testALoopRoundInkSelectsItAndAnEmptyOneIsLeftToBecomeACircle() throws {
        XCTAssertNotNil(LoopRecognizer.outline(ring(centre: CGPoint(x: 200, y: 200), radius: 70)))
        XCTAssertNotNil(LoopRecognizer.outline(ring(centre: CGPoint(x: 200, y: 200), radius: 70, turns: 0.94)), "a loop that doesn't quite close")
        XCTAssertNotNil(LoopRecognizer.outline(along([CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 104), CGPoint(x: 296, y: 220), CGPoint(x: 98, y: 216), CGPoint(x: 101, y: 106)])))
        XCTAssertNil(LoopRecognizer.outline(ring(centre: CGPoint(x: 200, y: 200), radius: 70, turns: 0.6)), "an arc")
        XCTAssertNil(LoopRecognizer.outline(along([CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 110), CGPoint(x: 102, y: 103)])), "there and back goes round nothing")
        XCTAssertNil(LoopRecognizer.outline(ring(centre: CGPoint(x: 200, y: 200), radius: 6)), "too small")
        XCTAssertNil(LoopRecognizer.outline(scratch()))

        let drawing = PKDrawing(strokes: [stroke(from: CGPoint(x: 170, y: 190), to: CGPoint(x: 230, y: 195)), dot(at: CGPoint(x: 200, y: 215)),
                                          stroke(from: CGPoint(x: 100, y: 500), to: CGPoint(x: 300, y: 500))])
        let loop = pen(ring(centre: CGPoint(x: 200, y: 200), radius: 70))
        let outline = try XCTUnwrap(PencilGestures.outline(of: loop, roundInkIn: drawing))
        XCTAssertEqual(InkLasso.strokes(in: drawing, inside: outline), [0, 1])
        XCTAssertNil(PencilGestures.outline(of: pen(ring(centre: CGPoint(x: 450, y: 200), radius: 70)), roundInkIn: drawing), "nothing inside: shape snapping has it")
        XCTAssertNil(PencilGestures.outline(of: pen(ring(centre: CGPoint(x: 200, y: 500), radius: 40)), roundInkIn: drawing), "a line it only crosses isn't inside")
        XCTAssertNil(PencilGestures.outline(of: pen(along([CGPoint(x: 120, y: 150), CGPoint(x: 280, y: 250)])), roundInkIn: drawing), "a straight stroke is no loop")
    }

    func testTheEraserSwitchGoesBackToTheToolBeforeIt() {
        var memory = PencilToolMemory<String>()
        XCTAssertEqual(memory.eraserSwitch(eraser: "eraser"), "eraser")
        memory.select("pen", isEraser: false)
        memory.select("pencil", isEraser: false)
        XCTAssertEqual(memory.eraserSwitch(eraser: "eraser"), "eraser")
        XCTAssertNil(memory.eraserSwitch(eraser: nil), "a picker with no eraser has nothing to switch to")
        memory.select("eraser", isEraser: true)
        memory.select("bigEraser", isEraser: true)
        XCTAssertEqual(memory.eraserSwitch(eraser: "eraser"), "pencil", "from one eraser to another, the tool before both is remembered")
        memory.select("pencil", isEraser: false)
        XCTAssertEqual(memory.eraserSwitch(eraser: "eraser"), "eraser")

        XCTAssertEqual(GestureAction.setting("pencil.test.unset"), .system)
        XCTAssertEqual(GestureAction.allCases.count, 9)
        XCTAssertEqual(Set(GestureAction.allCases.map(\.displayName)).count, 9)
        XCTAssertEqual(GestureAction(rawValue: "palette")?.displayName, "Tool Palette at the Pencil")
    }

    func testFingerTapsUndoAndRedoUntilChosenOtherwise() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "finger.taps.test"))
        defaults.removePersistentDomain(forName: "finger.taps.test")
        defer { defaults.removePersistentDomain(forName: "finger.taps.test") }
        XCTAssertEqual(FingerTap.allCases.map { $0.action(defaults) }, [.off, .undo, .redo])
        XCTAssertEqual(FingerTap.allCases.map { "\($0.touches)×\($0.taps)" }, ["1×2", "2×1", "3×1"])

        defaults.set(GestureAction.toggleTools.rawValue, forKey: SettingsKey.fingerDoubleTap)
        defaults.set(GestureAction.off.rawValue, forKey: SettingsKey.twoFingerTap)
        XCTAssertEqual(FingerTap.allCases.map { $0.action(defaults) }, [.toggleTools, .off, .redo])

        XCTAssertFalse(GestureAction.fingerChoices.contains(.system), "fingers have no system setting to follow")
        XCTAssertFalse(GestureAction.pencilChoices.contains(.off))
        XCTAssertEqual(Set(GestureAction.fingerChoices.map(\.fingerName)).count, GestureAction.fingerChoices.count)
        XCTAssertEqual(GestureAction.palette.fingerName, "Tool Palette Where Tapped")
        XCTAssertEqual(GestureAction.undo.fingerName, "Undo")
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private let written = [stroke(from: CGPoint(x: 110, y: 110), to: CGPoint(x: 200, y: 114)), stroke(from: CGPoint(x: 120, y: 104), to: CGPoint(x: 150, y: 120)),
                           stroke(from: CGPoint(x: 100, y: 400), to: CGPoint(x: 300, y: 400))]

    /// PencilKit stops the app when a stroke with no points is asked for its date or its line.
    func testAStrokeWithNoPointsIsTakenOffThePage() async throws {
        setScribbleErasing(true)
        let open = try await OpenPage.open(self, ink: written)
        let (document, canvas) = (open.document, open.canvas)
        for ink in [PKInkingTool.InkType.pen, .marker] {
            canvas.tool = PKInkingTool(ink, color: .black, width: 3)
            canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [pen([], ink: ink)])
            await pause(0.2)
            XCTAssertEqual([canvas.drawing.strokes.count, open.ink.count], [3, 3])
            XCTAssertFalse(document.undoManager.canUndo, "and leaves no step")
        }
        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [pen(mmm)])
        await pause(0.2)
        XCTAssertEqual([canvas.drawing.strokes.count, open.ink.count], [4, 4], "the next stroke lands as ever")
    }

    /// The stroke-end path on a real canvas: the scribble never reaches the document, and one undo brings the ink back.
    func testAScribbleOnTheCanvasErasesAsOneUndoStepAndALoopStartsASelection() async throws {
        setScribbleErasing(true)
        let open = try await OpenPage.open(self, ink: written)
        let (document, session, controller, canvas, page) = (open.document, open.session, open.controller, open.canvas, open.page)
        XCTAssertEqual(canvas.drawing.strokes.count, 3)

        canvas.tool = PKInkingTool(.marker, color: .yellow, width: 20)
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [pen(scratch(), ink: .marker)])
        await pause(0.2)
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 4, "the highlighter never erases")
        document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(canvas.drawing.strokes.count, 3)

        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [pen(mmm)])
        await pause(0.2)
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 4, "writing over ink is kept")
        document.undoManager.undo()
        await pause(0.2)

        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [pen(scratch())])
        await pause(0.2)
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 1, "the scratched-out strokes and the scribble are gone")
        XCTAssertEqual(canvas.drawing.strokes.count, 1)
        XCTAssertEqual(document.undoManager.undoActionName, "Scribble Erase")
        document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 3, "one undo brings the ink back without the scribble")
        XCTAssertEqual(canvas.drawing.strokes.count, 3)
        document.undoManager.redo()
        await pause(0.2)
        XCTAssertEqual(canvas.drawing.strokes.count, 1)
        document.undoManager.undo()
        await pause(0.2)

        let frame = PageStackLayout(pages: document.pages).frames[0]
        let loop = ring(centre: CGPoint(x: 155, y: 112), radius: 70).map { CGPoint(x: $0.x + frame.minX, y: $0.y + frame.minY) }
        session.selectInk(inside: loop)
        XCTAssertEqual(session.mode, .selecting)
        XCTAssertEqual(session.inkSelectionCount, 2, "the ink inside the loop is caught as the selection starts")
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 3)
        controller.deleteInkSelection()
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 1, "and the ink bar's actions apply to it")
        session.enter(.writing)
        XCTAssertEqual(session.inkSelectionCount, 0)
    }

    func testAHeldLoopRoundInkSelectsItAndOneUndoGivesTheLoopBack() async throws {
        let open = try await OpenPage.open(self, ink: written)
        let loop = pen(roughLoop(centre: CGPoint(x: 155, y: 112), width: 220, height: 100))
        guard case .ellipse? = ShapeSnap.snapped(loop)?.shape else { return XCTFail("the loop reads as an ellipse") }
        await open.draw(loop, resting: 0.6)
        XCTAssertEqual(open.session.mode, .selecting, "a held loop round ink selects it, though it reads as an ellipse")
        XCTAssertEqual(open.session.inkSelectionCount, 2)
        XCTAssertEqual(open.ink.count, 3, "and leaves no ink")
        XCTAssertEqual(open.canvas.drawing.strokes.count, 3)
        XCTAssertEqual(open.document.undoManager.undoActionName, "Circle to Select")

        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.session.mode, .writing, "one undo goes back to writing")
        XCTAssertEqual(open.ink.count, 4, "with the loop back")
        XCTAssertEqual(open.ink.last?.path.count, loop.path.count, "as it was drawn")
        XCTAssertEqual(open.canvas.drawing.strokes.count, 4)
        open.document.undoManager.redo()
        await pause(0.2)
        XCTAssertEqual(open.session.mode, .selecting, "redo selects again")
        XCTAssertEqual(open.session.inkSelectionCount, 2)
        XCTAssertEqual(open.ink.count, 3)
        open.document.undoManager.undo()
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.session.mode, .writing)
        XCTAssertEqual(open.ink.count, 3, "and a second undo takes the loop away")

        await open.draw(loop)
        XCTAssertEqual(open.session.mode, .writing, "a loop that isn't held is ink")
        XCTAssertEqual(open.ink.count, 4)
    }

    func testOnlyARoundLoopCanBeKeptAsACircleAndUndoThenGivesItBackAsDrawn() async throws {
        let open = try await OpenPage.open(self, ink: written)
        let lumpy = pen(roughLoop(centre: CGPoint(x: 155, y: 112), width: 220, height: 100, lumps: (0.2, 0.15, 0.05)))
        guard case .polygon(let sides)? = ShapeSnap.snapped(lumpy)?.shape, sides.count > 4 else { return XCTFail("a lumpy loop reads as many sides") }
        await open.draw(lumpy, resting: 0.6)
        XCTAssertEqual(open.session.mode, .selecting, "so it selects")
        XCTAssertFalse(open.session.canKeepHeldLoop, "with no circle to keep")
        open.session.enter(.writing)
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 4, "after Done, one undo still gives the loop back")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 3)

        let loop = pen(roughLoop(centre: CGPoint(x: 155, y: 112), width: 220, height: 100))
        let circle = try XCTUnwrap(ShapeSnap.snapped(loop))
        await open.draw(loop, resting: 0.6)
        XCTAssertTrue(open.session.canKeepHeldLoop, "a round one can be kept")
        open.controller.keepHeldLoop()
        await waitUntil(after: 0.2) { open.document.undoManager.undoActionName == "Straighten Shape" }
        XCTAssertEqual(open.session.mode, .writing, "Keep Circle goes back to writing")
        XCTAssertFalse(open.session.canKeepHeldLoop)
        XCTAssertEqual(open.ink.count, 4)
        XCTAssertEqual(open.ink.last?.path.count, circle.stroke.path.count, "with the loop straightened")
        XCTAssertEqual(open.document.undoManager.undoActionName, "Straighten Shape")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 4)
        XCTAssertEqual(open.ink.last?.path.count, loop.path.count, "undo gives the loop back as drawn")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 3, "and a second takes it away")
        XCTAssertFalse(open.document.undoManager.canUndo)

        await open.draw(loop, resting: 0.6)
        XCTAssertTrue(open.session.canKeepHeldLoop)
        open.controller.deleteInkSelection()
        XCTAssertFalse(open.session.canKeepHeldLoop, "anything done to the selection lets the circle go")
    }

    func testAHeldBoxRoundInkIsStraightenedAndOneUndoGivesItBackAsDrawn() async throws {
        let open = try await OpenPage.open(self, ink: written)
        let box = pen(along([CGPoint(x: 150, y: 72), CGPoint(x: 236, y: 74), CGPoint(x: 234, y: 150), CGPoint(x: 76, y: 148), CGPoint(x: 78, y: 73), CGPoint(x: 140, y: 72)]))
        let tidied = try XCTUnwrap(ShapeSnap.snapped(box))
        guard case .polygon(let corners) = tidied.shape, corners.count == 4 else { return XCTFail("the box reads as a rectangle") }
        await open.draw(box, resting: 0.6)
        XCTAssertEqual(open.session.mode, .writing, "a box round ink is kept, not a selection")
        XCTAssertEqual(open.ink.count, 4)
        XCTAssertEqual(open.ink.last?.path.count, tidied.stroke.path.count, "and straightened")
        XCTAssertEqual(open.document.undoManager.undoActionName, "Straighten Shape")
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 4)
        XCTAssertEqual(open.ink.last?.path.count, box.path.count, "one undo gives the box back as drawn")
        XCTAssertEqual(open.canvas.drawing.strokes.count, 4)
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.ink.count, 3, "and a second takes it away")

        let saved = UserDefaults.standard.object(forKey: SettingsKey.snapsShapes)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.snapsShapes) }
        UserDefaults.standard.set(false, forKey: SettingsKey.snapsShapes)
        await open.draw(box, resting: 0.6)
        XCTAssertEqual(open.session.mode, .selecting, "with Straighten Shapes off a box has nothing to become, so it selects")
        XCTAssertFalse(open.session.canKeepHeldLoop)
        open.document.undoManager.undo()
        await pause(0.2)
        XCTAssertEqual(open.session.mode, .writing)
        XCTAssertEqual(open.ink.last?.path.count, box.path.count, "and undo gives it back too")
    }
}

/// A loop as drawn round some words: lumpy, flattened and past its start. Draw and hold reads a smooth one as an
/// ellipse and a lumpy one as many straight sides.
func roughLoop(centre: CGPoint, width: CGFloat, height: CGFloat, lumps: (CGFloat, CGFloat, CGFloat) = (0.07, 0.05, 0.03)) -> [CGPoint] {
    (0...120).map { index in
        let angle = 0.3 + 2.1 * .pi * CGFloat(index) / 120
        let r = 1 + lumps.0 * sin(2 * angle + 1) + lumps.1 * sin(3 * angle + 2) + lumps.2 * sin(5 * angle)
        return CGPoint(x: centre.x + width / 2 * r * cos(angle), y: centre.y + height / 2 * r * sin(angle))
    }
}

/// A notebook of one blank page of `paper` holding `ink`, open in a page stack in a window, with a pen in hand.
@MainActor
struct OpenPage {
    let document: NotebookDocument
    let session: EditorSession
    let controller: PageStackController
    let canvas: PageCanvasView
    let page: UUID

    var ink: [PKStroke] { document.loadedInk(page)?.strokes ?? [] }

    static func open(_ test: XCTestCase, ink: [PKStroke], paper color: PaperColor = .white) async throws -> OpenPage {
        let root = temporaryRoot(test)
        let paper = PageDefaults(template: .blank, paperColor: color, pageSize: .letter)
        let manifest = NotebookManifest(title: "Gestures", defaults: paper, pages: [paper.newPage()])
        let package = NotebookPackage(root: root, id: manifest.id)
        try await package.create(manifest)
        let page = manifest.pages[0].id
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [page: PKDrawing(strokes: ink)]))
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let session = EditorSession(document: document)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        test.addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        await waitUntil { controller.canvas(forPage: 0)?.isLoaded == true }
        let canvas = try XCTUnwrap(controller.canvas(forPage: 0))
        canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        return OpenPage(document: document, session: session, controller: controller, canvas: canvas, page: page)
    }

    /// Ends `stroke` on the page as if the pen had rested `rest` seconds before lifting, and waits for what that does.
    func draw(_ stroke: PKStroke, resting rest: TimeInterval? = nil) async {
        controller.strokeHold.nextRest = rest
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [stroke])
        try? await Task.sleep(for: .seconds(0.3))
    }
}
