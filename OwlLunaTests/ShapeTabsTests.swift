import XCTest
import PencilKit
@testable import OwlLuna

/// The tabs on a held shape's points: what they say, how a drag on one follows the touch, and which touches take them.
@MainActor
final class ShapeTabsTests: XCTestCase {
    private let line = SnappedShape.line(CGPoint(x: 100, y: 100), CGPoint(x: 244, y: 100))
    private let page = UUID()
    private let us = Locale(identifier: "en_US"), uk = Locale(identifier: "en_GB"), metric = Locale(identifier: "en_IE")

    private func reshaping(_ shape: SnappedShape, handle index: Int, from start: CGPoint) -> ShapeReshaping {
        let handle = ShapeGeometry.handles(of: shape)[index]
        let stroke = ShapeSnap.stroke(shape, tool: PKInkingTool(.pen, color: .black, width: 4), startingNear: .zero)
        return ShapeReshaping(handle: handle, shape: shape, page: page, index: 0, stroke: stroke, start: start, color: .black,
                              bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
    }

    func testADraggedEndFollowsTheTouchFromWhereItCameDownAndClicksOnceAsItSnaps() {
        // The page stands 16 points into the stack, and the touch came down 5 points off the tab's middle.
        var drag = reshaping(line, handle: 1, from: CGPoint(x: 265, y: 121))
        XCTAssertFalse(drag.follow(CGPoint(x: 305, y: 201)))
        XCTAssertEqual(drag.latest, .line(CGPoint(x: 100, y: 100), CGPoint(x: 284, y: 180)), "the end moves as far as the touch")
        XCTAssertTrue(drag.follow(CGPoint(x: 305, y: 126)), "a few degrees off level, it clicks in")
        guard case .line(_, let level) = drag.latest else { return XCTFail() }
        XCTAssertEqual(level.y, 100, accuracy: 1e-9)
        XCTAssertFalse(drag.follow(CGPoint(x: 310, y: 125)), "and doesn't click again while it stays there")
        XCTAssertTrue(drag.snapped)
        XCTAssertFalse(drag.follow(CGPoint(x: 305, y: 180)))
        XCTAssertFalse(drag.snapped)
        XCTAssertEqual(drag.shape, line, "the drag works from the shape as it was")
    }

    func testARectanglesCornerDragKeepsItARectangle() {
        let turned = SnappedShape.polygon(ShapeGeometry.handles(of: ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 300, y: 200)))
            .map { ShapeRecognizer.rotate($0.point, about: CGPoint(x: 200, y: 150), by: 0.3) })
        var drag = reshaping(turned, handle: 2, from: .zero)
        XCTAssertFalse(drag.follow(CGPoint(x: 40, y: 25)))
        XCTAssertEqual(ShapeGeometry.kind(of: drag.latest), .rectangle)
        guard case .polygon(let before) = turned, case .polygon(let after) = drag.latest else { return XCTFail() }
        XCTAssertEqual(after[0], before[0], "the opposite corner stays put")
        XCTAssertEqual(after[2].x, before[2].x + 40, accuracy: 1e-9)
        XCTAssertEqual(after[2].y, before[2].y + 25, accuracy: 1e-9)
    }

    func testTheOutlineIsDrawnInTheInksColourAndAboutItsWidth() {
        let pen = ShapeSnap.stroke(line, tool: PKInkingTool(.pen, color: .red, width: 6), startingNear: .zero)
        XCTAssertEqual(ShapeReshaping.width(of: pen), 6, accuracy: 0.01, "a pen's shape is as wide as the pen is set")
        var resized = pen
        resized.transform = CGAffineTransform(scaleX: 2, y: 2)
        XCTAssertEqual(ShapeReshaping.width(of: resized), 12, accuracy: 0.01, "and grows with it")
        let marker = ShapeSnap.stroke(line, tool: PKInkingTool(.marker, color: .yellow, width: 20), startingNear: .zero)
        XCTAssertEqual(ShapeReshaping.width(of: marker), 20, accuracy: 0.01)
        var alpha: CGFloat = 0
        ShapeReshaping.color(of: marker, dark: false).getRed(nil, green: nil, blue: nil, alpha: &alpha)
        XCTAssertEqual(alpha, 0.5, accuracy: 0.01, "a highlighter's is see-through")
        XCTAssertEqual(ShapeReshaping.color(of: pen, dark: false), pen.ink.color)
        XCTAssertEqual(ShapeReshaping.color(of: pen, dark: true), PKInkingTool.convertColor(pen.ink.color, from: .light, to: .dark))
    }

    func testTheReadoutIsInCentimetresOrInches() {
        XCTAssertEqual(ShapeReadout.length(72, locale: us), "1.00 in")
        XCTAssertEqual(ShapeReadout.length(72, locale: metric), "2.5 cm")
        XCTAssertEqual(ShapeReadout.length(36, locale: uk), "1.3 cm", "the UK measures paper in centimetres")
        XCTAssertEqual(ShapeReadout.angle(44.6, locale: us), "45°")
        XCTAssertEqual(ShapeReadout.angle(359.7, locale: us), "0°")
        XCTAssertEqual(ShapeReadout.length(36, locale: Locale(identifier: "de_DE")), "1,3 cm", "in the region's own numbers")

        XCTAssertEqual(ShapeReadout.tag(.line(.zero, CGPoint(x: 72, y: -72)), locale: us), "1.41 in · 45°")
        XCTAssertEqual(ShapeReadout.tag(ShapeKind.rectangle.shape(from: .zero, to: CGPoint(x: 144, y: 72)), locale: metric), "5.1 cm × 2.5 cm")
        XCTAssertEqual(ShapeReadout.tag(.ellipse(center: .zero, radii: CGSize(width: 72, height: 72), rotation: 0), locale: us), "Radius 1.00 in")
        XCTAssertEqual(ShapeReadout.tag(.ellipse(center: .zero, radii: CGSize(width: 72, height: 36), rotation: 0), locale: us), "Radii 1.00 in × 0.50 in")
        XCTAssertNil(ShapeReadout.tag(.polygon([.zero, CGPoint(x: 100, y: 0), CGPoint(x: 50, y: 80)]), locale: us), "a triangle has no tag")
    }

    func testEachTabIsNamedAndSaysWhatItChanges() {
        let tabs = ShapeTab.tabs(of: line, origin: CGPoint(x: 16, y: 40), locale: metric)
        XCTAssertEqual(tabs.map(\.label), ["Start", "End"])
        XCTAssertEqual(tabs[1].at, CGPoint(x: 260, y: 140), "where it stands in the stack")
        XCTAssertEqual(tabs[1].value, "5.1 cm, 0°")
        XCTAssertTrue(tabs.allSatisfy(\.adjustable), "a line's length steps longer or shorter")

        let rectangle = ShapeTab.tabs(of: ShapeKind.rectangle.shape(from: .zero, to: CGPoint(x: 144, y: 72)), origin: .zero, locale: us)
        XCTAssertEqual(rectangle.map(\.label), ["Corner 1", "Corner 2", "Corner 3", "Corner 4"])
        XCTAssertEqual(rectangle[0].value, "2.00 in by 1.00 in")
        XCTAssertTrue(rectangle.allSatisfy(\.adjustable))

        let triangle = ShapeTab.tabs(of: ShapeKind.triangle.shape(from: .zero, to: CGPoint(x: 144, y: 72)), origin: .zero, locale: us)
        XCTAssertEqual(triangle.count, 3)
        XCTAssertTrue(triangle.allSatisfy { $0.adjustable && $0.value == nil }, "a triangle's corners step too, with nothing to measure")

        let circle = ShapeTab.tabs(of: .ellipse(center: .zero, radii: CGSize(width: 36, height: 36), rotation: 0), origin: .zero, locale: metric)
        XCTAssertEqual(circle.map(\.label), ["Radius"])
        XCTAssertEqual(circle[0].value, "1.3 cm")
        let oval = ShapeTab.tabs(of: .ellipse(center: .zero, radii: CGSize(width: 72, height: 36), rotation: 0), origin: .zero, locale: metric)
        XCTAssertEqual(oval.map(\.label), ["Width", "Height"])
        XCTAssertEqual(oval.map(\.value), ["2.5 cm", "1.3 cm"])
    }

    func testAStepMakesALineCircleOrRectangleATenthLargerOrSmaller() throws {
        let end = ShapeGeometry.handles(of: line)[1]
        XCTAssertEqual(ShapeGeometry.stepped(end, of: line, up: true), .line(CGPoint(x: 100, y: 100), CGPoint(x: 100 + 144 * ItemStep.growth, y: 100)))
        guard case .line(let start, _) = try XCTUnwrap(ShapeGeometry.stepped(ShapeGeometry.handles(of: line)[0], of: line, up: false)) else { return XCTFail() }
        XCTAssertEqual(start.x, 244 - 144 / ItemStep.growth, accuracy: 1e-9, "from its other end")

        let circle = SnappedShape.ellipse(center: CGPoint(x: 50, y: 50), radii: CGSize(width: 40, height: 40), rotation: 0)
        guard case .ellipse(_, let radii, _) = try XCTUnwrap(ShapeGeometry.stepped(ShapeGeometry.handles(of: circle)[0], of: circle, up: true)) else { return XCTFail() }
        XCTAssertEqual(radii.width, 44, accuracy: 1e-9)
        XCTAssertEqual(radii.height, 44, accuracy: 1e-9)

        let rectangle = ShapeKind.rectangle.shape(from: .zero, to: CGPoint(x: 100, y: 50))
        let corner = ShapeGeometry.handles(of: rectangle)[2]
        guard case .rectangle(let width, let height) = ShapeGeometry.measure(try XCTUnwrap(ShapeGeometry.stepped(corner, of: rectangle, up: true))) else { return XCTFail() }
        XCTAssertEqual(width, 110, accuracy: 1e-9)
        XCTAssertEqual(height, 55, accuracy: 1e-9)
    }

    func testAStepMovesAnyOtherCornerATenthFurtherFromOrNearerToTheMiddle() throws {
        let triangle = SnappedShape.polygon([CGPoint(x: 100, y: 0), CGPoint(x: 200, y: 150), CGPoint(x: 0, y: 150)])
        let middle = CGPoint(x: 100, y: 100)
        guard case .polygon(let out) = try XCTUnwrap(ShapeGeometry.stepped(ShapeGeometry.handles(of: triangle)[0], of: triangle, up: true)) else { return XCTFail() }
        XCTAssertEqual(out[0].x, 100, accuracy: 1e-9)
        XCTAssertEqual(out[0].y, middle.y - 100 * ItemStep.growth, accuracy: 1e-9, "a tenth further from the middle")
        XCTAssertEqual(Array(out[1...]), [CGPoint(x: 200, y: 150), CGPoint(x: 0, y: 150)], "the others stay")
        guard case .polygon(let back) = try XCTUnwrap(ShapeGeometry.stepped(ShapeGeometry.handles(of: triangle)[1], of: triangle, up: false)) else { return XCTFail() }
        XCTAssertEqual(back[1].x, 100 + 100 / ItemStep.growth, accuracy: 1e-9, "or nearer to it")
        XCTAssertEqual(back[1].y, 100 + 50 / ItemStep.growth, accuracy: 1e-9)

        let slanted = SnappedShape.polygon([CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 20), CGPoint(x: 110, y: 90), CGPoint(x: -10, y: 80)])
        guard case .polygon(let four) = try XCTUnwrap(ShapeGeometry.stepped(ShapeGeometry.handles(of: slanted)[2], of: slanted, up: true)) else { return XCTFail() }
        XCTAssertEqual(Array(four[..<2]) + [four[3]], [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 20), CGPoint(x: -10, y: 80)], "a four-sided figure's corner moves alone")

        let polyline = SnappedShape.polyline([CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 90), CGPoint(x: 90, y: 90)])
        XCTAssertNotNil(ShapeGeometry.stepped(ShapeGeometry.handles(of: polyline)[1], of: polyline, up: true))

        let tiny = SnappedShape.polygon([CGPoint(x: 0, y: 0), CGPoint(x: 9, y: 0), CGPoint(x: 4, y: 7)])
        guard case .polygon(let small) = try XCTUnwrap(ShapeGeometry.stepped(ShapeGeometry.handles(of: tiny)[0], of: tiny, up: false)) else { return XCTFail() }
        XCTAssertGreaterThanOrEqual(ShapeRecognizer.distance(small[0], small[1]), ShapeGeometry.minimumSize - 1e-9, "no smaller than the least")
    }

    func testADraggedPointStaysOnItsPage() {
        var drag = reshaping(.line(CGPoint(x: 100, y: 700), CGPoint(x: 300, y: 760)), handle: 1, from: CGPoint(x: 300, y: 760))
        XCTAssertFalse(drag.follow(CGPoint(x: 360, y: 1000)))
        XCTAssertEqual(drag.latest, .line(CGPoint(x: 100, y: 700), CGPoint(x: 360, y: 792)), "past the foot it runs along it")
        _ = drag.follow(CGPoint(x: -50, y: 400))
        XCTAssertEqual(drag.latest, .line(CGPoint(x: 100, y: 700), CGPoint(x: 0, y: 400)), "and along its side")

        var level = reshaping(.line(CGPoint(x: 0, y: 400), CGPoint(x: 600, y: 400)), handle: 1, from: CGPoint(x: 600, y: 400))
        XCTAssertFalse(level.follow(CGPoint(x: 700, y: 441)), "snapping level would take the end off the page, so it doesn't snap")
        XCTAssertFalse(level.snapped)
        guard case .line(_, let end) = level.latest else { return XCTFail() }
        XCTAssertEqual(end, CGPoint(x: 612, y: 441))

        let circle = SnappedShape.ellipse(center: CGPoint(x: 300, y: 300), radii: CGSize(width: 50, height: 50), rotation: 0)
        var grown = reshaping(circle, handle: 0, from: CGPoint(x: 350, y: 300))
        _ = grown.follow(CGPoint(x: 900, y: 300))
        XCTAssertEqual(grown.latest, .ellipse(center: CGPoint(x: 300, y: 300), radii: CGSize(width: 312, height: 312), rotation: 0), "a rim no further than the edge")
        XCTAssertTrue(ShapeReshaping.keeps(ShapeGeometry.handles(of: circle)[0], of: circle, on: CGRect(x: 0, y: 0, width: 612, height: 792)))
        XCTAssertFalse(ShapeReshaping.keeps(ShapeGeometry.handles(of: circle)[0], of: circle, on: CGRect(x: 0, y: 0, width: 340, height: 792)))
    }

    func testTheKnobOfATurnableShapeAndItsTabsTakeTheTouchesNearerToThem() {
        let overlay = InkLassoOverlay(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        let triangle = SnappedShape.polygon([CGPoint(x: 100, y: 100), CGPoint(x: 160, y: 180), CGPoint(x: 40, y: 180)])
        overlay.showSelection(InkBox(center: CGPoint(x: 100, y: 140), size: CGSize(width: 120, height: 80)))
        overlay.showShapeTabs(ShapeTab.tabs(of: triangle, origin: .zero), turns: true)
        XCTAssertEqual(overlay.handle(at: CGPoint(x: 100, y: 62)), .knob, "the knob stands on its stalk over the box")
        XCTAssertEqual(overlay.handle(at: CGPoint(x: 100, y: 80)), .knob)
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 100, y: 80)), "a touch nearer the knob turns the shape")
        XCTAssertEqual(overlay.shapeTab(at: CGPoint(x: 100, y: 84))?.index, 0, "one nearer the corner moves the corner")
        XCTAssertNil(overlay.handle(at: CGPoint(x: 100, y: 84)))
        XCTAssertNil(overlay.handle(at: CGPoint(x: 40 - 8, y: 180 + 8)), "the box's other handles stay hidden")
        overlay.showShapeTabs(ShapeTab.tabs(of: triangle, origin: .zero), turns: false)
        XCTAssertNil(overlay.handle(at: CGPoint(x: 100, y: 62)), "a line, an arrow or a circle has no knob")
    }

    func testTabsTakeTheBoxsPlaceAndLeaveRoomBetweenThemToMoveTheShape() throws {
        let overlay = InkLassoOverlay(frame: CGRect(x: 0, y: 0, width: 800, height: 1000))
        overlay.showSelection(InkBox(center: CGPoint(x: 172, y: 100), size: CGSize(width: 150, height: 6)))
        XCTAssertEqual(overlay.handle(at: CGPoint(x: 89, y: 70)), .topLeft, "anything else held has the box's handles")
        overlay.showShapeTabs(ShapeTab.tabs(of: line, origin: .zero))
        XCTAssertNil(overlay.handle(at: CGPoint(x: 89, y: 70)), "a shape's tabs take their place")
        XCTAssertEqual(overlay.shapeTab(at: CGPoint(x: 110, y: 112))?.index, 0)
        XCTAssertEqual(overlay.shapeTab(at: CGPoint(x: 240, y: 90))?.index, 1)
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 172, y: 100)), "the middle moves it")
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 100, y: 130)), "and a fingertip off a tab is off it")

        let short = SnappedShape.line(CGPoint(x: 100, y: 100), CGPoint(x: 140, y: 100))
        overlay.showShapeTabs(ShapeTab.tabs(of: short, origin: .zero))
        XCTAssertEqual(overlay.shapeTab(at: CGPoint(x: 108, y: 100))?.index, 0)
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 120, y: 100)), "tabs close together reach less far, so there is room to move it between them")

        overlay.scale = 2
        XCTAssertEqual(overlay.shapeTab(at: CGPoint(x: 110, y: 100))?.index, 0, "measured on the screen, zoomed in a tab reaches less far on the page")
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 100, y: 112)))

        overlay.scale = 1
        overlay.hasHandles = false
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 100, y: 100)), "read-only ink has none")
        overlay.hasHandles = true
        overlay.showShapeTabs([])
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: 100, y: 100)))
        XCTAssertNotNil(overlay.handle(at: CGPoint(x: 89, y: 70)), "and the box's handles come back")
    }

    func testOnlyAShapeHeldAloneHasTabs() {
        let shape = ShapeSnap.stroke(line, tool: PKInkingTool(.pen, color: .black, width: 4), startingNear: .zero)
        XCTAssertNotNil(ShapeGeometry.heldShape([page: [1]], drawings: [page: PKDrawing(strokes: [stroke(from: .zero, to: CGPoint(x: 9, y: 9)), shape])]))
        XCTAssertNil(ShapeGeometry.heldShape([page: [0]], drawings: [page: PKDrawing(strokes: [stroke(from: .zero, to: CGPoint(x: 90, y: 0)), shape])]),
                     "a line by hand keeps the box")
        XCTAssertNil(ShapeGeometry.heldShape([page: [0, 1]], drawings: [page: PKDrawing(strokes: [shape, shape])]))
    }
}
