import XCTest
import PencilKit
@testable import OwlLuna

/// The tick in an Apple Pencil Pro: it comes while the Pencil still rests, and only for a stroke that will be taken as it lifts.
@MainActor
final class HeldStrokeTests: XCTestCase {
    private final class PencilTouch: UITouch {
        var point: CGPoint
        var kind = UITouch.TouchType.pencil

        init(at point: CGPoint) {
            self.point = point
            super.init()
        }

        override var type: UITouch.TouchType { kind }
        override var timestamp: TimeInterval { ProcessInfo.processInfo.systemUptime }
        override func location(in view: UIView?) -> CGPoint { point }
    }

    private func along(_ corners: [CGPoint], spacing: CGFloat = 4) -> [CGPoint] {
        var points: [CGPoint] = []
        for (a, b) in zip(corners, corners.dropFirst()) {
            let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / spacing))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps)
                points.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t + sin(CGFloat(points.count) * 12.9898)))
            }
        }
        return points + corners.suffix(1)
    }

    private func pen(_ points: [CGPoint]) -> PKStroke {
        let path = PKStrokePath(controlPoints: points.enumerated().map { index, point in
            PKStrokePoint(location: point, timeOffset: Double(index) * 0.005, size: CGSize(width: 3, height: 3), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }, creationDate: Date(timeIntervalSince1970: 1_790_000_100))
        return PKStroke(ink: PKInk(.pen, color: .black), path: path)
    }

    private func set(_ value: Bool, for key: String) {
        let saved = UserDefaults.standard.object(forKey: key)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: key) }
        UserDefaults.standard.set(value, forKey: key)
    }

    // MARK: The rest

    func testEachRestOfThePencilIsToldOfOnce() throws {
        var rests = TouchRests()
        XCTAssertNil(rests.pencilRestDue(for: 0.45, at: 0))
        rests.began("pencil", isPencil: true, fingersDraw: false, at: .zero, time: 0)
        rests.moved("pencil", to: CGPoint(x: 100, y: 0), time: 0.3)
        XCTAssertFalse(rests.pencilRested(for: 0.45, at: 0.5), "it has lain still for a fifth of a second")
        XCTAssertEqual(try XCTUnwrap(rests.pencilRestDue(for: 0.45, at: 0.5)), 0.25, accuracy: 0.001)
        rests.moved("pencil", to: CGPoint(x: 103, y: 2), time: 0.6)
        XCTAssertTrue(rests.pencilRested(for: 0.45, at: 0.76), "a small tremor is still a rest")
        XCTAssertFalse(rests.pencilRested(for: 0.45, at: 3), "one rest is told of once, however long")

        rests.moved("pencil", to: CGPoint(x: 200, y: 0), time: 3.1)
        XCTAssertFalse(rests.pencilRested(for: 0.45, at: 3.2))
        XCTAssertTrue(rests.pencilRested(for: 0.45, at: 3.56), "the next rest of the same stroke is told of too")
        rests.ended("pencil", time: 3.6)
        XCTAssertNil(rests.pencilRestDue(for: 0.45, at: 3.7))
        XCTAssertEqual(try XCTUnwrap(rests.take(at: 3.7, within: 2)), 0.5, accuracy: 0.001, "and lifting still takes it")
    }

    func testAFingerIsNeverToldOf() {
        var rests = TouchRests()
        rests.began("finger", isPencil: false, fingersDraw: true, at: .zero, time: 0)
        XCTAssertNil(rests.pencilRestDue(for: 0.45, at: 0))
        XCTAssertFalse(rests.pencilRested(for: 0.45, at: 5))
    }

    func testThePencilTellsWhileItIsStillDownWithTheWayItCame() async throws {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 600, height: 600)), hold = StrokeHoldRecognizer()
        view.addGestureRecognizer(hold)
        var told: [[CGPoint]] = [], toldAt = Date.distantPast
        hold.onPencilRest = {
            told.append($0)
            toldAt = .now
        }

        let pencil = PencilTouch(at: CGPoint(x: 100, y: 100)), began = Date.now
        hold.touchesBegan([pencil], with: UIEvent())
        for x in stride(from: 110, through: 300, by: 10) {
            pencil.point.x = CGFloat(x)
            hold.touchesMoved([pencil], with: UIEvent())
        }
        await waitUntil { !told.isEmpty }
        XCTAssertGreaterThan(toldAt.timeIntervalSince(began), 0.3)
        XCTAssertEqual(told.count, 1)
        XCTAssertEqual(told.first?.first, CGPoint(x: 100, y: 100))
        XCTAssertEqual(told.first?.last, CGPoint(x: 300, y: 100))
        XCTAssertEqual(told.first?.count, 21)
        try await Task.sleep(for: .seconds(0.7))
        XCTAssertEqual(told.count, 1, "lying there longer tells nothing more")
        hold.touchesEnded([pencil], with: UIEvent())

        let quick = PencilTouch(at: CGPoint(x: 100, y: 200))
        hold.touchesBegan([quick], with: UIEvent())
        hold.touchesEnded([quick], with: UIEvent())
        let finger = PencilTouch(at: CGPoint(x: 100, y: 300))
        finger.kind = .direct
        hold.fingersDraw = { true }
        hold.touchesBegan([finger], with: UIEvent())
        try await Task.sleep(for: .seconds(0.7))
        hold.touchesEnded([finger], with: UIEvent())
        XCTAssertEqual(told.count, 1, "nor does a Pencil that has lifted, or a finger")
    }

    // MARK: The way

    func testAWayIsReadAtEvenStepsHoweverSlowTheHand() {
        let slow = (0...200).map { CGPoint(x: CGFloat($0) * 0.15, y: 0) }, fast = [CGPoint(x: 60, y: 0), CGPoint(x: 90, y: 40)]
        let even = ShapeRecognizer.evenly(slow + fast)
        for (a, b) in zip(even, even.dropFirst()).dropLast() { XCTAssertEqual(ShapeRecognizer.distance(a, b), 3, accuracy: 0.2) }
        XCTAssertEqual(even.first, .zero)
        XCTAssertEqual(even.last, CGPoint(x: 90, y: 40))
        XCTAssertEqual(ShapeRecognizer.evenly([.zero, .zero]), [.zero])
        XCTAssertEqual(ShapeRecognizer.evenly([]), [])
    }

    func testOnlyALineOrAnArrowLyingLevelOrUprightIsSquared() {
        func read(_ a: CGPoint, _ b: CGPoint) -> SnappedShape? { ShapeRecognizer.recognize(along([a, b])) }
        XCTAssertEqual(read(CGPoint(x: 80, y: 300), CGPoint(x: 400, y: 308))?.isSquared, true)
        XCTAssertEqual(read(CGPoint(x: 200, y: 100), CGPoint(x: 206, y: 500))?.isSquared, true)
        XCTAssertEqual(read(CGPoint(x: 100, y: 200), CGPoint(x: 420, y: 330))?.isSquared, false)
        XCTAssertTrue(SnappedShape.arrow(.zero, CGPoint(x: 90, y: 0), head: 12).isSquared)
        XCTAssertFalse(SnappedShape.polygon([.zero, CGPoint(x: 90, y: 0), CGPoint(x: 90, y: 90), CGPoint(x: 0, y: 90)]).isSquared)
    }

    // MARK: On the page

    private let written = [stroke(from: CGPoint(x: 110, y: 110), to: CGPoint(x: 200, y: 114)), stroke(from: CGPoint(x: 120, y: 104), to: CGPoint(x: 150, y: 120))]

    /// What the rest foretells of each stroke is what landing then does with it.
    func testTheTickForetellsWhatLiftingDoes() async throws {
        set(true, for: SettingsKey.snapsShapes)
        set(true, for: SettingsKey.circleSelects)
        let circle = (0...70).map { index in
            let angle = 0.4 + 2.05 * CGFloat.pi * CGFloat(index) / 70
            return CGPoint(x: 400 + 70 * cos(angle), y: 500 + 70 * sin(angle))
        }
        let arch = (0...40).map { CGPoint(x: 300 + 120 * cos(CGFloat($0) / 40 * .pi), y: 500 - 120 * sin(CGFloat($0) / 40 * .pi)) }
        let strokes: [(name: String, points: [CGPoint])] = [
            ("line", along([CGPoint(x: 100, y: 300), CGPoint(x: 380, y: 420)])),
            ("level line", along([CGPoint(x: 100, y: 300), CGPoint(x: 380, y: 304)])),
            ("angle", along([CGPoint(x: 100, y: 300), CGPoint(x: 100, y: 450), CGPoint(x: 260, y: 450)])),
            ("circle", circle),
            ("arch", arch),
            ("dot", along([CGPoint(x: 300, y: 300), CGPoint(x: 310, y: 304)])),
            ("loop round words", roughLoop(centre: CGPoint(x: 155, y: 112), width: 220, height: 100)),
            ("box round words", along([CGPoint(x: 78, y: 73), CGPoint(x: 236, y: 74), CGPoint(x: 234, y: 150), CGPoint(x: 76, y: 148), CGPoint(x: 78, y: 75)])),
        ]
        var foretold: [String] = []
        for (name, points) in strokes {
            let open = try await OpenPage.open(self, ink: written)
            let resting = points + (0..<60).map { CGPoint(x: (points.last?.x ?? 0) + 0.4 * sin(CGFloat($0)), y: points.last?.y ?? 0) }
            let held = open.controller.heldStroke(through: resting, on: open.canvas)
            await open.draw(pen(points), resting: 0.6)
            switch held {
            case .straightens(let shape):
                foretold.append("\(name): \(shape.displayName)")
                XCTAssertEqual(open.document.undoManager.undoActionName, "Straighten Shape", name)
            case .selects:
                foretold.append("\(name): selects")
                XCTAssertEqual(open.session.mode, .selecting, name)
            case nil:
                XCTAssertNotEqual(open.document.undoManager.undoActionName, "Straighten Shape", name)
                XCTAssertEqual(open.session.mode, .writing, name)
                XCTAssertEqual(open.ink.count, 3, name)
            }
        }
        XCTAssertEqual(foretold, ["line: line", "level line: line", "angle: straight lines", "circle: circle", "loop round words: selects", "box round words: rectangle"])
    }

    func testNothingIsForetoldWhereLiftingDoesNothing() async throws {
        set(true, for: SettingsKey.snapsShapes)
        let open = try await OpenPage.open(self, ink: written), line = along([CGPoint(x: 100, y: 300), CGPoint(x: 380, y: 420)])
        XCTAssertNotNil(open.controller.heldStroke(through: line, on: open.canvas))

        open.canvas.tool = PKEraserTool(.vector)
        XCTAssertNil(open.controller.heldStroke(through: line, on: open.canvas), "the eraser")
        open.canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
        open.canvas.isRulerActive = true
        XCTAssertNil(open.controller.heldStroke(through: line, on: open.canvas), "along the ruler")
        open.canvas.isRulerActive = false
        XCTAssertNotNil(open.controller.heldStroke(through: line, on: open.canvas))
        set(false, for: SettingsKey.snapsShapes)
        XCTAssertNil(open.controller.heldStroke(through: line, on: open.canvas), "with Straighten Shapes off")
    }
}
