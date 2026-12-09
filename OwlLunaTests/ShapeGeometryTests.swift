import XCTest
import PencilKit
@testable import OwlLuna

/// Reading a held shape back out of its stroke, dragging its points and redrawing it.
final class ShapeGeometryTests: XCTestCase {
    private let tools = [PKInkingTool(.pen, color: .black, width: 4), PKInkingTool(.monoline, color: .blue, width: 3),
                         PKInkingTool(.fountainPen, color: .red, width: 6), PKInkingTool(.marker, color: .yellow, width: 14),
                         PKInkingTool(.pencil, color: .darkGray, width: 5), PKInkingTool(.crayon, color: .green, width: 9),
                         PKInkingTool(.watercolor, color: .purple, width: 12)]

    private func drawn(_ shape: SnappedShape, tool: PKInkingTool? = nil, startingNear start: CGPoint = .zero) -> PKStroke {
        ShapeSnap.stroke(shape, tool: tool ?? tools[0], startingNear: start)
    }

    private func turning(_ angle: CGFloat, about point: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: -point.x, y: -point.y).concatenating(CGAffineTransform(rotationAngle: angle))
            .concatenating(CGAffineTransform(translationX: point.x, y: point.y))
    }

    private func scaling(_ x: CGFloat, _ y: CGFloat, about point: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: -point.x, y: -point.y).concatenating(CGAffineTransform(scaleX: x, y: y))
            .concatenating(CGAffineTransform(translationX: point.x, y: point.y))
    }

    // MARK: Comparing shapes

    private func residual(_ point: CGPoint, on shape: SnappedShape) -> CGFloat {
        guard case .ellipse(let centre, let radii, let rotation) = shape else { return .infinity }
        let q = ShapeRecognizer.rotate(point, about: centre, by: -rotation)
        return abs(hypot((q.x - centre.x) / radii.width, (q.y - centre.y) / radii.height) - 1) * max(radii.width, radii.height)
    }

    private func rim(_ shape: SnappedShape) -> [CGPoint] {
        guard case .ellipse(let centre, let radii, let rotation) = shape else { return [] }
        return (0..<24).map { index in
            let angle = CGFloat(index) * .pi / 12
            return ShapeRecognizer.rotate(CGPoint(x: centre.x + radii.width * cos(angle), y: centre.y + radii.height * sin(angle)), about: centre, by: rotation)
        }
    }

    private func near(_ a: CGPoint, _ b: CGPoint, _ accuracy: CGFloat) -> Bool { ShapeRecognizer.distance(a, b) <= accuracy }

    /// The same figure on the page, whichever corner a polygon is read from and whichever way round.
    private func same(_ found: SnappedShape?, _ expected: SnappedShape, accuracy: CGFloat = 0.01) -> Bool {
        guard let found else { return false }
        switch (found, expected) {
        case (.line(let a, let b), .line(let c, let d)):
            return near(a, c, accuracy) && near(b, d, accuracy)
        case (.arrow(let a, let b, let h), .arrow(let c, let d, let k)):
            return near(a, c, accuracy) && near(b, d, accuracy) && abs(h - k) <= accuracy
        case (.polyline(let a), .polyline(let b)):
            return a.count == b.count && zip(a, b).allSatisfy { near($0, $1, accuracy) }
        case (.polygon(let a), .polygon(let b)):
            guard a.count == b.count else { return false }
            for order in [b, b.reversed()] {
                for shift in 0..<order.count where (0..<a.count).allSatisfy({ near(a[$0], order[($0 + shift) % order.count], accuracy) }) { return true }
            }
            return false
        case (.ellipse(let c, _, _), .ellipse(let d, _, _)):
            return near(c, d, accuracy) && rim(found).allSatisfy { residual($0, on: expected) <= accuracy }
                && rim(expected).allSatisfy { residual($0, on: found) <= accuracy }
        default:
            return false
        }
    }

    private func corners(_ shape: SnappedShape?) -> [CGPoint] {
        if case .polygon(let corners) = shape { return corners }
        return []
    }

    // MARK: Reading

    func testEveryShapeFromTheStripIsReadBackInEveryInk() {
        let drags: [(ShapeKind, CGPoint, CGPoint, ShapeGeometry.Kind)] = [
            (.line, CGPoint(x: 100, y: 120), CGPoint(x: 380, y: 300), .line),
            (.line, CGPoint(x: 100, y: 120), CGPoint(x: 120, y: 121), .line),
            (.line, CGPoint(x: 400, y: 500), CGPoint(x: 60, y: 501), .line),
            (.arrow, CGPoint(x: 80, y: 400), CGPoint(x: 300, y: 260), .arrow),
            (.arrow, CGPoint(x: 80, y: 400), CGPoint(x: 100, y: 390), .arrow),
            (.circle, CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 296), .circle),
            (.circle, CGPoint(x: 100, y: 100), CGPoint(x: 400, y: 200), .ellipse),
            (.circle, CGPoint(x: 100, y: 100), CGPoint(x: 160, y: 400), .ellipse),
            (.circle, CGPoint(x: 50, y: 50), CGPoint(x: 62, y: 62), .circle),
            (.rectangle, CGPoint(x: 300, y: 300), CGPoint(x: 90, y: 120), .rectangle),
            (.rectangle, CGPoint(x: 10, y: 10), CGPoint(x: 30, y: 600), .rectangle),
            (.triangle, CGPoint(x: 100, y: 500), CGPoint(x: 400, y: 200), .triangle),
        ]
        for (kind, from, to, expected) in drags {
            for tool in tools {
                let shape = kind.shape(from: from, to: to, width: tool.width)
                let found = ShapeGeometry.shape(of: drawn(shape, tool: tool, startingNear: to))
                XCTAssertTrue(same(found, shape), "\(kind) from \(from) to \(to) in \(tool.inkType.rawValue): \(String(describing: found))")
                XCTAssertEqual(found.map(ShapeGeometry.kind), expected, "\(kind) from \(from) to \(to)")
            }
        }
    }

    func testAStrokeSavedAndLoadedIsStillAShape() throws {
        let shapes = [ShapeKind.rectangle.shape(from: CGPoint(x: 40, y: 50), to: CGPoint(x: 500, y: 700)),
                      ShapeKind.circle.shape(from: CGPoint(x: 40, y: 50), to: CGPoint(x: 500, y: 300)),
                      ShapeKind.arrow.shape(from: CGPoint(x: 600, y: 750), to: CGPoint(x: 40, y: 50), width: 4)]
        let saved = PKDrawing(strokes: shapes.map { drawn($0) })
        let loaded = try PKDrawing(data: saved.dataRepresentation())
        for (stroke, shape) in zip(loaded.strokes, shapes) {
            XCTAssertTrue(same(ShapeGeometry.shape(of: stroke), shape, accuracy: 0.05), "\(shape)")
        }
    }

    func testShapesTidiedFromAHeldStrokeAreReadBack() throws {
        let hand: [[CGPoint]] = [
            along([CGPoint(x: 100, y: 200), CGPoint(x: 420, y: 330)]),
            along([CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 104), CGPoint(x: 296, y: 300), CGPoint(x: 98, y: 296), CGPoint(x: 101, y: 103)]),
            along([CGPoint(x: 200, y: 100), CGPoint(x: 330, y: 200), CGPoint(x: 200, y: 340), CGPoint(x: 60, y: 210), CGPoint(x: 199, y: 102)]),
            along([CGPoint(x: 100, y: 400), CGPoint(x: 250, y: 120), CGPoint(x: 400, y: 400), CGPoint(x: 102, y: 398)]),
            along([CGPoint(x: 100, y: 100), CGPoint(x: 100, y: 300), CGPoint(x: 320, y: 300)]),
            along([CGPoint(x: 80, y: 300), CGPoint(x: 400, y: 120), CGPoint(x: 370, y: 160)]),
            ellipse(centre: CGPoint(x: 300, y: 300), a: 100, b: 100),
            ellipse(centre: CGPoint(x: 300, y: 300), a: 180, b: 80, turned: 0.5),
        ]
        var kinds: [ShapeGeometry.Kind] = []
        for points in hand {
            let snapped = try XCTUnwrap(ShapeSnap.snapped(pencilStroke(points)))
            let found = ShapeGeometry.shape(of: snapped.stroke)
            XCTAssertTrue(same(found, snapped.shape), "\(snapped.shape) read as \(String(describing: found))")
            kinds.append(ShapeGeometry.kind(of: snapped.shape))
        }
        XCTAssertTrue(Set(kinds).isSuperset(of: [.line, .rectangle, .triangle, .polyline, .circle, .ellipse]), "\(kinds)")
    }

    func testAShapeMovedTurnedResizedOrStretchedByTheLassoIsStillReadAsItIsNow() {
        let rectangle = ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 220))
        let circle = ShapeKind.circle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 300))
        let oval = ShapeKind.circle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 400, y: 200))
        let arrow = ShapeKind.arrow.shape(from: CGPoint(x: 100, y: 300), to: CGPoint(x: 350, y: 180), width: 4)
        let triangle = ShapeKind.triangle.shape(from: CGPoint(x: 100, y: 300), to: CGPoint(x: 350, y: 100))
        let centre = CGPoint(x: 200, y: 200)
        let changes: [(String, CGAffineTransform)] = [
            ("moved", CGAffineTransform(translationX: 40, y: -75)),
            ("turned", turning(0.6, about: centre)),
            ("resized", scaling(1.7, 1.7, about: centre)),
            ("stretched", scaling(1.6, 1, about: centre)),
            ("squashed", scaling(1, 0.4, about: CGPoint(x: 120, y: 90))),
            ("mirrored", scaling(-1, 1, about: centre)),
            ("turned and stretched", turning(0.6, about: centre).concatenating(scaling(1.5, 0.8, about: centre))),
        ]
        for (name, change) in changes {
            for shape in [rectangle, circle, oval, arrow, triangle] {
                let stroke = InkLasso.changed(drawn(shape), by: change)
                let found = ShapeGeometry.shape(of: stroke)
                XCTAssertNotNil(found, "\(name) \(shape)")
                switch shape {
                case .polygon(let corners):
                    XCTAssertTrue(same(found, .polygon(corners.map { $0.applying(change) })), "\(name) \(shape): \(String(describing: found))")
                case .ellipse:
                    let moved = rim(shape).map { $0.applying(change) }
                    if let found { XCTAssertTrue(moved.allSatisfy { residual($0, on: found) <= 0.01 }, "\(name) \(shape): \(found)") }
                case .arrow(let tail, let tip, _):
                    guard case .arrow(let a, let b, _) = found else { XCTFail("\(name) arrow read as \(String(describing: found))"); continue }
                    XCTAssertTrue(near(a, tail.applying(change), 0.01) && near(b, tip.applying(change), 0.01), name)
                default:
                    XCTFail()
                }
            }
        }

        let level = ShapeGeometry.shape(of: InkLasso.changed(drawn(rectangle), by: scaling(1.6, 0.5, about: centre)))
        XCTAssertEqual(level.map(ShapeGeometry.kind), .rectangle, "a level rectangle stretched stays a rectangle")
        let turned = InkLasso.changed(drawn(rectangle), by: turning(0.6, about: centre))
        XCTAssertEqual(ShapeGeometry.shape(of: turned).map(ShapeGeometry.kind), .rectangle, "turned, it is still a rectangle")
        let sheared = ShapeGeometry.shape(of: InkLasso.changed(turned, by: scaling(1.6, 1, about: centre)))
        XCTAssertEqual(sheared.map(ShapeGeometry.kind), .quadrilateral, "a turned rectangle stretched level is no longer square")
        let stretchedCircle = ShapeGeometry.shape(of: InkLasso.changed(drawn(circle), by: scaling(1.5, 1, about: centre)))
        XCTAssertEqual(stretchedCircle.map(ShapeGeometry.kind), .ellipse)
        let resizedCircle = ShapeGeometry.shape(of: InkLasso.changed(drawn(circle), by: scaling(2, 2, about: centre)))
        XCTAssertTrue(same(resizedCircle, .ellipse(center: CGPoint(x: 200, y: 200), radii: CGSize(width: 200, height: 200), rotation: 0)))
    }

    func testInkMovedBetweenPagesByTheLassoIsStillAShape() throws {
        let first = UUID(), second = UUID()
        let frames = [first: CGRect(x: 16, y: 16, width: 612, height: 792), second: CGRect(x: 16, y: 824, width: 612, height: 792)]
        let shape = ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 600), to: CGPoint(x: 300, y: 760))
        let drawings = [first: PKDrawing(strokes: [drawn(shape)]), second: PKDrawing()]
        let moved = InkLasso.changed([first: [0]], by: turning(0.3, about: CGPoint(x: 216, y: 696)).concatenating(CGAffineTransform(translationX: 0, y: 300)),
                                     drawings: drawings, frames: frames)
        XCTAssertEqual(moved.selection, [second: [0]])
        let held = try XCTUnwrap(ShapeGeometry.heldShape(moved.selection, drawings: moved.drawings))
        XCTAssertEqual(held.page, second)
        XCTAssertEqual(ShapeGeometry.kind(of: held.shape), .rectangle)
        XCTAssertNil(ShapeGeometry.heldShape([first: [0, 1]], drawings: [first: PKDrawing(strokes: [drawn(shape), drawn(shape)])]), "only one stroke alone")
        XCTAssertNil(ShapeGeometry.heldShape([first: [0], second: [0]], drawings: [first: PKDrawing(strokes: [drawn(shape)]), second: PKDrawing(strokes: [drawn(shape)])]))
    }

    func testStrokesDrawnByHandAreNotShapesHoweverNeat() {
        XCTAssertNil(ShapeGeometry.shape(of: stroke(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 400, y: 100))), "a ruler-straight line isn't one the app drew")
        XCTAssertNil(ShapeGeometry.shape(of: pencilStroke(along([CGPoint(x: 100, y: 200), CGPoint(x: 420, y: 330)], wobble: 0.3))))
        XCTAssertNil(ShapeGeometry.shape(of: pencilStroke(along([CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 100), CGPoint(x: 300, y: 300),
                                                                CGPoint(x: 100, y: 300), CGPoint(x: 100, y: 100)], wobble: 0))), "an exact square drawn evenly")
        XCTAssertNil(ShapeGeometry.shape(of: pencilStroke(ellipse(centre: CGPoint(x: 300, y: 300), a: 100, b: 100, wobble: 0.2))))
        XCTAssertNil(ShapeGeometry.shape(of: pencilStroke(ellipse(centre: CGPoint(x: 300, y: 300), a: 100, b: 100, wobble: 0, overshoot: 0))), "a perfect ring drawn once round")
        XCTAssertNil(ShapeGeometry.shape(of: pencilStroke((0..<80).map { CGPoint(x: 300 + 100 * cos(CGFloat($0) * .pi / 38), y: 300 + 100 * sin(CGFloat($0) * .pi / 38)) })),
                     "even steps that run on past the start, but not three steps")

        let square = ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 300))
        var nudged = Array(drawn(square).path)
        nudged[5] = PKStrokePoint(location: CGPoint(x: nudged[5].location.x, y: nudged[5].location.y + 1.5), timeOffset: 0, size: nudged[5].size,
                                  opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        XCTAssertNil(ShapeGeometry.shape(of: PKStroke(ink: PKInk(.pen), path: PKStrokePath(controlPoints: nudged, creationDate: Date()))), "one point off the side")
        let ring = Array(drawn(ShapeKind.circle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 300))).path)
        var dented = ring
        let inward = CGPoint(x: 200 + (ring[10].location.x - 200) * 0.99, y: 200 + (ring[10].location.y - 200) * 0.99)
        dented[10] = PKStrokePoint(location: inward, timeOffset: 0, size: ring[10].size, opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        XCTAssertNil(ShapeGeometry.shape(of: PKStroke(ink: PKInk(.pen), path: PKStrokePath(controlPoints: dented, creationDate: Date()))), "one point a point inside the rim")
    }

    func testAShapeCutByTheEraserIsNotAShape() {
        let square = drawn(ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 300)))
        var masked = square
        masked.mask = UIBezierPath(rect: CGRect(x: 0, y: 0, width: 200, height: 400))
        XCTAssertNil(ShapeGeometry.shape(of: masked))
        let points = Array(square.path)
        XCTAssertNil(ShapeGeometry.shape(of: PKStroke(ink: square.ink, path: PKStrokePath(controlPoints: Array(points[4..<20]), creationDate: Date()))), "a piece of it")
        let ring = Array(drawn(ShapeKind.circle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 300))).path)
        XCTAssertNil(ShapeGeometry.shape(of: PKStroke(ink: square.ink, path: PKStrokePath(controlPoints: Array(ring[0..<40]), creationDate: Date()))))
    }

    // MARK: Handles

    func testEachShapeHasItsHandles() {
        let line = ShapeGeometry.handles(of: .line(CGPoint(x: 1, y: 2), CGPoint(x: 30, y: 40)))
        XCTAssertEqual(line, [ShapeHandle(kind: .end, index: 0, point: CGPoint(x: 1, y: 2)), ShapeHandle(kind: .end, index: 1, point: CGPoint(x: 30, y: 40))])
        XCTAssertEqual(ShapeGeometry.handles(of: .arrow(.zero, CGPoint(x: 50, y: 0), head: 10)).map(\.kind), [.end, .end])
        let triangle = ShapeKind.triangle.shape(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 100, y: 100))
        XCTAssertEqual(ShapeGeometry.handles(of: triangle).map(\.point), corners(triangle))
        XCTAssertEqual(ShapeGeometry.handles(of: .polyline([.zero, CGPoint(x: 0, y: 50), CGPoint(x: 50, y: 50)])).map(\.index), [0, 1, 2])

        let circle = SnappedShape.ellipse(center: CGPoint(x: 100, y: 100), radii: CGSize(width: 40, height: 40), rotation: 0)
        let radius = ShapeGeometry.handles(of: circle)
        XCTAssertEqual(radius.map(\.kind), [.radius])
        XCTAssertEqual(ShapeRecognizer.distance(radius[0].point, CGPoint(x: 100, y: 100)), 40, accuracy: 1e-6)

        let oval = SnappedShape.ellipse(center: CGPoint(x: 100, y: 100), radii: CGSize(width: 80, height: 30), rotation: 0.4)
        let axes = ShapeGeometry.handles(of: oval)
        XCTAssertEqual(axes.map(\.kind), [.axis, .axis])
        XCTAssertEqual(ShapeRecognizer.distance(axes[0].point, CGPoint(x: 100, y: 100)), 80, accuracy: 1e-6)
        XCTAssertEqual(ShapeRecognizer.distance(axes[1].point, CGPoint(x: 100, y: 100)), 30, accuracy: 1e-6)
        for handle in axes { XCTAssertLessThan(residual(handle.point, on: oval), 1e-6, "on the rim") }
    }

    // MARK: Moving

    func testALinesEndsMoveFreelyAndSnapToLevelUprightAndDiagonal() {
        let line = SnappedShape.line(CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 100))
        let start = ShapeHandle(kind: .end, index: 0, point: CGPoint(x: 100, y: 100)), end = ShapeHandle(kind: .end, index: 1, point: CGPoint(x: 300, y: 100))
        XCTAssertEqual(ShapeGeometry.moving(end, of: line, to: CGPoint(x: 250, y: 260)), .line(CGPoint(x: 100, y: 100), CGPoint(x: 250, y: 260)))
        XCTAssertEqual(ShapeGeometry.moving(start, of: line, to: CGPoint(x: 20, y: 30)), .line(CGPoint(x: 20, y: 30), CGPoint(x: 300, y: 100)))

        guard case .line(_, let level) = ShapeGeometry.moving(end, of: line, to: CGPoint(x: 300, y: 110), snapsAngle: true) else { return XCTFail() }
        XCTAssertEqual(level.y, 100, accuracy: 1e-9, "within a few degrees of level it is made level")
        XCTAssertEqual(level.x - 100, hypot(200, 10), accuracy: 1e-9, "at the same length")
        guard case .line(_, let diagonal) = ShapeGeometry.moving(end, of: line, to: CGPoint(x: 205, y: 200), snapsAngle: true) else { return XCTFail() }
        XCTAssertEqual(diagonal.x - 100, diagonal.y - 100, accuracy: 1e-9)
        XCTAssertEqual(ShapeGeometry.moving(end, of: line, to: CGPoint(x: 200, y: 160), snapsAngle: true), .line(CGPoint(x: 100, y: 100), CGPoint(x: 200, y: 160)),
                       "31 degrees is left alone")

        guard case .line(_, let short) = ShapeGeometry.moving(end, of: line, to: CGPoint(x: 102, y: 100)) else { return XCTFail() }
        XCTAssertEqual(short.x, 100 + ShapeGeometry.minimumSize, accuracy: 1e-9, "a line is never shorter than the least")
        guard case .line(_, let onStart) = ShapeGeometry.moving(end, of: line, to: CGPoint(x: 100, y: 100)) else { return XCTFail() }
        XCTAssertEqual(ShapeRecognizer.distance(onStart, CGPoint(x: 100, y: 100)), ShapeGeometry.minimumSize, accuracy: 1e-9, "even dropped on its other end")
    }

    func testAnArrowKeepsItsHeadUntilItIsTooShortForIt() {
        let arrow = SnappedShape.arrow(CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 100), head: 20)
        let tip = ShapeHandle(kind: .end, index: 1, point: CGPoint(x: 300, y: 100))
        XCTAssertEqual(ShapeGeometry.moving(tip, of: arrow, to: CGPoint(x: 100, y: 400)), .arrow(CGPoint(x: 100, y: 100), CGPoint(x: 100, y: 400), head: 20))
        XCTAssertEqual(ShapeGeometry.moving(ShapeHandle(kind: .end, index: 0, point: .zero), of: arrow, to: CGPoint(x: 0, y: 0)),
                       .arrow(.zero, CGPoint(x: 300, y: 100), head: 20))
        guard case .arrow(_, _, let head) = ShapeGeometry.moving(tip, of: arrow, to: CGPoint(x: 130, y: 100)) else { return XCTFail() }
        XCTAssertEqual(head, 10, accuracy: 1e-9, "a third of the line at most, as the strip draws it")
    }

    func testARectanglesCornerKeepsItARectangleOrMovesAlone() throws {
        let centre = CGPoint(x: 200, y: 200)
        let level = corners(ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 250)))
        let rectangle = SnappedShape.polygon(level.map { ShapeRecognizer.rotate($0, about: centre, by: 0.5) })
        let held = corners(rectangle)
        let handle = ShapeGeometry.handles(of: rectangle)[0]

        let dragged = ShapeGeometry.moving(handle, of: rectangle, to: handle.point + CGPoint(x: -30, y: 12))
        let kept = corners(dragged)
        XCTAssertTrue(ShapeGeometry.isRectangle(kept), "it stays a rectangle")
        XCTAssertEqual(kept[2], held[2], "the opposite corner stays put")
        let turn = atan2(kept[1].y - kept[2].y, kept[1].x - kept[2].x) - atan2(held[1].y - held[2].y, held[1].x - held[2].x)
        XCTAssertEqual(turn.remainder(dividingBy: .pi), 0, accuracy: 1e-9, "turned as it was")
        XCTAssertLessThan(ShapeRecognizer.distance(kept[0], handle.point + CGPoint(x: -30, y: 12)), 1e-9, "the corner is where it was dragged")

        let alone = ShapeGeometry.moving(handle, of: rectangle, to: handle.point + CGPoint(x: -30, y: 12), rectangle: .movesAlone)
        XCTAssertEqual(corners(alone)[0], handle.point + CGPoint(x: -30, y: 12))
        XCTAssertEqual(Array(corners(alone)[1...]), Array(held[1...]), "the others stay where they were")
        XCTAssertEqual(ShapeGeometry.kind(of: alone), .quadrilateral)
        XCTAssertEqual(ShapeGeometry.kind(of: ShapeGeometry.moving(handle, of: alone, to: .zero)), .quadrilateral, "and stays one")

        let flat = corners(ShapeGeometry.moving(handle, of: .polygon(level), to: CGPoint(x: 101, y: 247)))
        XCTAssertTrue(ShapeGeometry.isRectangle(flat))
        XCTAssertEqual(ShapeRecognizer.distance(flat[0], flat[3]), ShapeGeometry.minimumSize, accuracy: 1e-9, "squashed no thinner than the least")
        let inside = corners(ShapeGeometry.moving(handle, of: .polygon(level), to: CGPoint(x: 400, y: 300)))
        XCTAssertTrue(ShapeGeometry.isRectangle(inside))
        XCTAssertEqual(inside[0], CGPoint(x: 400, y: 300), "dragged past its opposite corner, it turns inside out")
        XCTAssertEqual(inside[2], level[2])
    }

    func testTriangleAndPolygonCornersMoveFreelyWithoutCollapsing() {
        let triangle = SnappedShape.polygon([CGPoint(x: 200, y: 100), CGPoint(x: 300, y: 300), CGPoint(x: 100, y: 300)])
        let top = ShapeHandle(kind: .corner, index: 0, point: CGPoint(x: 200, y: 100))
        XCTAssertEqual(ShapeGeometry.moving(top, of: triangle, to: CGPoint(x: 50, y: 60)),
                       .polygon([CGPoint(x: 50, y: 60), CGPoint(x: 300, y: 300), CGPoint(x: 100, y: 300)]))
        let onBase = corners(ShapeGeometry.moving(top, of: triangle, to: CGPoint(x: 200, y: 300)))
        XCTAssertEqual(onBase[0].y, 300 - ShapeGeometry.minimumSize / 2, accuracy: 1e-9, "kept off the line through the others")
        let onCorner = corners(ShapeGeometry.moving(top, of: triangle, to: CGPoint(x: 301, y: 299)))
        XCTAssertGreaterThanOrEqual(ShapeRecognizer.distance(onCorner[0], CGPoint(x: 300, y: 300)), ShapeGeometry.minimumSize - 1e-9)

        let pentagon = SnappedShape.polygon((0..<5).map { CGPoint(x: 200 + 100 * cos(CGFloat($0) * 2 * .pi / 5), y: 200 + 100 * sin(CGFloat($0) * 2 * .pi / 5)) })
        let second = ShapeGeometry.handles(of: pentagon)[2]
        XCTAssertEqual(corners(ShapeGeometry.moving(second, of: pentagon, to: CGPoint(x: 10, y: 20)))[2], CGPoint(x: 10, y: 20))
        let polyline = SnappedShape.polyline([CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 100), CGPoint(x: 100, y: 100)])
        XCTAssertEqual(ShapeGeometry.moving(ShapeHandle(kind: .corner, index: 1, point: .zero), of: polyline, to: CGPoint(x: 60, y: 30)),
                       .polyline([CGPoint(x: 0, y: 0), CGPoint(x: 60, y: 30), CGPoint(x: 100, y: 100)]))
        XCTAssertEqual(ShapeGeometry.moving(ShapeHandle(kind: .end, index: 0, point: .zero), of: polyline, to: CGPoint(x: 60, y: 30)), polyline, "a handle it hasn't")
    }

    func testCirclesChangeTheirRadiusAndEllipsesOneAxisAtATime() {
        let centre = CGPoint(x: 200, y: 200)
        let circle = SnappedShape.ellipse(center: centre, radii: CGSize(width: 50, height: 50), rotation: 0)
        let radius = ShapeGeometry.handles(of: circle)[0]
        XCTAssertEqual(ShapeGeometry.moving(radius, of: circle, to: CGPoint(x: 200, y: 290)), .ellipse(center: centre, radii: CGSize(width: 90, height: 90), rotation: 0))
        XCTAssertEqual(ShapeGeometry.moving(radius, of: circle, to: CGPoint(x: 201, y: 200)),
                       .ellipse(center: centre, radii: CGSize(width: ShapeGeometry.minimumSize / 2, height: ShapeGeometry.minimumSize / 2), rotation: 0))

        let oval = SnappedShape.ellipse(center: centre, radii: CGSize(width: 100, height: 40), rotation: 0.3)
        let axes = ShapeGeometry.handles(of: oval)
        let wider = ShapeGeometry.moving(axes[0], of: oval, to: centre + CGPoint(x: cos(0.3), y: sin(0.3)) * 150 + CGPoint(x: -sin(0.3), y: cos(0.3)) * 20)
        XCTAssertTrue(same(wider, .ellipse(center: centre, radii: CGSize(width: 150, height: 40), rotation: 0.3)), "only along its axis: \(wider)")
        let taller = ShapeGeometry.moving(axes[1], of: oval, to: centre + CGPoint(x: -sin(0.3), y: cos(0.3)) * -70)
        XCTAssertTrue(same(taller, .ellipse(center: centre, radii: CGSize(width: 100, height: 70), rotation: 0.3)), "\(taller)")
        XCTAssertEqual(ShapeGeometry.kind(of: ShapeGeometry.moving(axes[1], of: oval, to: centre + CGPoint(x: -sin(0.3), y: cos(0.3)) * 100)), .circle,
                       "both radii the same make a circle")
    }

    // MARK: Redrawing

    func testARedrawnShapeKeepsItsInkAndLookAndIsReadAsTheNewShape() throws {
        let centre = CGPoint(x: 200, y: 200)
        let shapes = [ShapeKind.line.shape(from: CGPoint(x: 100, y: 120), to: CGPoint(x: 380, y: 300)),
                      ShapeKind.arrow.shape(from: CGPoint(x: 100, y: 120), to: CGPoint(x: 380, y: 300), width: 4),
                      ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 250)),
                      ShapeKind.triangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 250)),
                      ShapeKind.circle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 300)),
                      ShapeKind.circle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 400, y: 220))]
        let changes = [CGAffineTransform.identity, turning(0.4, about: centre).concatenating(scaling(1.5, 1.5, about: centre)), scaling(1.4, 0.7, about: centre)]
        for tool in tools {
            for shape in shapes {
                for change in changes {
                    let stroke = InkLasso.changed(drawn(shape, tool: tool), by: change)
                    let held = try XCTUnwrap(ShapeGeometry.shape(of: stroke))
                    let handle = try XCTUnwrap(ShapeGeometry.handles(of: held).last)
                    let target = handle.point + CGPoint(x: 37, y: -23)
                    for rule in [ShapeGeometry.RectangleDrag.keepsRectangle, .movesAlone] {
                        let changed = ShapeGeometry.moving(handle, of: held, to: target, rectangle: rule)
                        let redrawn = try XCTUnwrap(ShapeGeometry.reshaped(stroke, as: changed))
                        let found = ShapeGeometry.shape(of: redrawn)
                        XCTAssertTrue(same(found, changed, accuracy: 0.02), "\(tool.inkType.rawValue) \(shape) \(change): \(String(describing: found)) for \(changed)")
                        XCTAssertEqual(found.map(ShapeGeometry.kind), ShapeGeometry.kind(of: changed))
                        XCTAssertEqual(redrawn.ink.inkType, stroke.ink.inkType)
                        XCTAssertEqual(redrawn.ink.color, stroke.ink.color)
                        XCTAssertEqual(redrawn.transform, stroke.transform, "its line keeps the width a resize gave it")
                        XCTAssertEqual(redrawn.randomSeed, stroke.randomSeed)
                        XCTAssertEqual(redrawn.path.creationDate, stroke.path.creationDate)
                        let was = try XCTUnwrap(stroke.path.first)
                        for point in redrawn.path {
                            XCTAssertEqual(point.size, was.size)
                            XCTAssertEqual(point.opacity, was.opacity)
                            XCTAssertEqual(point.force, was.force)
                            XCTAssertEqual(point.azimuth, was.azimuth, accuracy: 0.001)
                            XCTAssertEqual(point.altitude, was.altitude, accuracy: 0.001)
                            XCTAssertEqual(point.secondaryScale, was.secondaryScale)
                        }
                    }
                }
            }
        }
    }

    func testAPolygonRedrawnStartsAtItsFirstCornerSoItsHandlesKeepTheirOrder() throws {
        let rectangle = ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 250))
        let stroke = drawn(rectangle, startingNear: CGPoint(x: 300, y: 250))
        let held = try XCTUnwrap(ShapeGeometry.shape(of: stroke))
        let handle = ShapeGeometry.handles(of: held)[1]
        let changed = ShapeGeometry.moving(handle, of: held, to: CGPoint(x: 20, y: 40), rectangle: .movesAlone)
        let found = ShapeGeometry.shape(of: try XCTUnwrap(ShapeGeometry.reshaped(stroke, as: changed)))
        XCTAssertEqual(corners(found), corners(changed))
    }

    func testAShapeTidiedFromAHeldStrokeKeepsItsPencilsLookWhenRedrawn() throws {
        let snapped = try XCTUnwrap(ShapeSnap.snapped(pencilStroke(ellipse(centre: CGPoint(x: 300, y: 300), a: 180, b: 80, turned: 0.5), width: 7)))
        let held = try XCTUnwrap(ShapeGeometry.shape(of: snapped.stroke))
        let changed = ShapeGeometry.moving(ShapeGeometry.handles(of: held)[1], of: held, to: CGPoint(x: 300, y: 300) + CGPoint(x: 0, y: 140))
        let redrawn = try XCTUnwrap(ShapeGeometry.reshaped(snapped.stroke, as: changed))
        XCTAssertTrue(same(ShapeGeometry.shape(of: redrawn), changed, accuracy: 0.02))
        XCTAssertEqual(try XCTUnwrap(redrawn.path.first).size.width, 7, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(redrawn.path.first).opacity, 0.9, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(redrawn.path.last).timeOffset / Double(redrawn.path.count - 1),
                       try XCTUnwrap(snapped.stroke.path.last).timeOffset / Double(snapped.stroke.path.count - 1), accuracy: 1e-6, "drawn at the same pace")
    }

    // MARK: Readout

    func testTheReadoutMeasuresEachShape() {
        XCTAssertEqual(ShapeGeometry.measure(.line(CGPoint(x: 100, y: 100), CGPoint(x: 130, y: 60))), .line(length: 50, degrees: atan2(40, 30) * 180 / .pi))
        guard case .line(_, let down) = ShapeGeometry.measure(.arrow(CGPoint(x: 100, y: 100), CGPoint(x: 100, y: 200), head: 10)) else { return XCTFail() }
        XCTAssertEqual(down, 270, accuracy: 1e-9, "straight down the page")
        guard case .line(_, let level) = ShapeGeometry.measure(.line(CGPoint(x: 100, y: 100), CGPoint(x: 200, y: 100))) else { return XCTFail() }
        XCTAssertEqual(level, 0)

        XCTAssertEqual(ShapeGeometry.measure(ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 160))), .rectangle(width: 200, height: 60))
        let upright = corners(ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 160))).map {
            ShapeRecognizer.rotate($0, about: CGPoint(x: 200, y: 130), by: .pi / 2 - 0.1)
        }
        guard case .rectangle(let width, let height) = ShapeGeometry.measure(.polygon(upright)) else { return XCTFail() }
        XCTAssertEqual(width, 60, accuracy: 1e-9, "width is the side nearer level")
        XCTAssertEqual(height, 200, accuracy: 1e-9)
        XCTAssertNil(ShapeGeometry.measure(.polygon([CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 50, y: 80)])))
        XCTAssertEqual(ShapeGeometry.measure(.ellipse(center: .zero, radii: CGSize(width: 30, height: 30), rotation: 0)), .circle(radius: 30))
        XCTAssertEqual(ShapeGeometry.measure(.ellipse(center: .zero, radii: CGSize(width: 30, height: 20), rotation: 0.2)), .ellipse(radii: CGSize(width: 30, height: 20)))
    }

    func testAnglesSnapOnlyNearLevelUprightOrDiagonal() {
        let start = CGPoint(x: 100, y: 100)
        for (degrees, expected) in [(2.0, 0.0), (-3.5, 0.0), (44.0, 45.0), (93.0, 90.0), (-136.0, -135.0), (179.0, 180.0), (20.0, 20.0), (50.0, 50.0)] {
            let angle = CGFloat(degrees) * .pi / 180
            let end = ShapeGeometry.snappedAngle(end: start + CGPoint(x: cos(angle), y: sin(angle)) * 120, from: start)
            let found = atan2(end.y - start.y, end.x - start.x) * 180 / .pi
            XCTAssertEqual(abs((found - CGFloat(expected)).remainder(dividingBy: 360)), 0, accuracy: 1e-9, "\(degrees)")
            XCTAssertEqual(ShapeRecognizer.distance(end, start), 120, accuracy: 1e-9)
        }
        XCTAssertEqual(ShapeGeometry.snappedAngle(end: start, from: start), start)
    }

    // MARK: Strokes by hand

    private func wobble(_ index: Int, _ amount: CGFloat) -> CGPoint {
        CGPoint(x: sin(CGFloat(index) * 12.9898) * amount, y: cos(CGFloat(index) * 78.233) * amount)
    }

    private func along(_ corners: [CGPoint], spacing: CGFloat = 4, wobble amount: CGFloat = 1.5) -> [CGPoint] {
        var points: [CGPoint] = []
        for (a, b) in zip(corners, corners.dropFirst()) {
            let steps = max(1, Int(hypot(b.x - a.x, b.y - a.y) / spacing))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps), jitter = wobble(points.count, amount)
                points.append(CGPoint(x: a.x + (b.x - a.x) * t + jitter.x, y: a.y + (b.y - a.y) * t + jitter.y))
            }
        }
        if let last = corners.last { points.append(last) }
        return points
    }

    private func ellipse(centre: CGPoint, a: CGFloat, b: CGFloat, turned: CGFloat = 0, wobble amount: CGFloat = 1.5, overshoot: CGFloat = 0.1) -> [CGPoint] {
        (0...70).map { index in
            let angle = 0.4 + (2 * .pi + overshoot) * CGFloat(index) / 70, jitter = wobble(index, amount)
            let x = a * cos(angle), y = b * sin(angle)
            return CGPoint(x: centre.x + x * cos(turned) - y * sin(turned) + jitter.x, y: centre.y + x * sin(turned) + y * cos(turned) + jitter.y)
        }
    }

    private func pencilStroke(_ points: [CGPoint], width: CGFloat = 5) -> PKStroke {
        let path = PKStrokePath(controlPoints: points.enumerated().map { index, point in
            PKStrokePoint(location: point, timeOffset: Double(index) * 0.01, size: CGSize(width: width, height: width), opacity: 0.9, force: 1, azimuth: 0.3, altitude: 1)
        }, creationDate: Date(timeIntervalSinceReferenceDate: 1000))
        return PKStroke(ink: PKInk(.pen, color: .blue), path: path)
    }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
private func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
private func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }
