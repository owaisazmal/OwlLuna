import UIKit
import PencilKit

/// A point of a held shape that a drag can take hold of.
struct ShapeHandle: Equatable {
    enum Kind: Equatable {
        /// A line's or an arrow's end: 0 is the start or tail, 1 the end or tip.
        case end
        /// A polygon's or a polyline's corner, in the order they are drawn.
        case corner
        /// The point on a circle's rim that sets its radius.
        case radius
        /// An ellipse's rim at the end of one axis: 0 along its rotation, 1 across it.
        case axis
    }

    let kind: Kind
    let index: Int
    /// Where it is, in page points.
    let point: CGPoint
}

/// Changing a shape the app drew, once the lasso holds it alone. Everything is in page points: a stroke's path with its
/// transform applied.
enum ShapeGeometry {
    enum Kind: Equatable {
        case line, arrow, polyline, triangle, rectangle, quadrilateral, polygon, circle, ellipse
    }

    /// What dragging a rectangle's corner does.
    enum RectangleDrag {
        /// The opposite corner stays put and it stays a rectangle, turned as it was.
        case keepsRectangle
        /// The corner moves alone and it becomes a four-sided figure.
        case movesAlone
    }

    /// What a readout beside the shape shows, in page points and degrees.
    enum Measure: Equatable {
        /// Degrees anticlockwise from level as seen on the page, from the start to the end, 0 up to 360.
        case line(length: CGFloat, degrees: CGFloat)
        /// Width along the side nearer level.
        case rectangle(width: CGFloat, height: CGFloat)
        case circle(radius: CGFloat)
        case ellipse(radii: CGSize)
    }

    /// How far a point may lie from the shape it is read as.
    static let tolerance: CGFloat = 0.5
    /// Points closer than this are the same point given again, as a corner is given three times.
    static let sameSpot: CGFloat = 0.05
    /// No side, line or diameter is dragged shorter than this.
    static let minimumSize: CGFloat = 8
    /// How near 0, 45 or 90 degrees a line has to be to be put there.
    static let snapLimit: CGFloat = 4 * .pi / 180

    // MARK: Reading a held stroke

    /// The shape the stroke was drawn as by the shapes strip or by draw and hold, however the lasso has moved,
    /// turned, resized or stretched it since; nil for a stroke drawn by hand or cut by the eraser.
    static func shape(of stroke: PKStroke) -> SnappedShape? {
        guard stroke.mask == nil else { return nil }
        let points = stroke.path.map { $0.location.applying(stroke.transform) }
        guard points.count >= 6 else { return nil }
        return straight(points) ?? ellipse(points)
    }

    /// The shape the lasso holds when it holds one stroke and that stroke is a shape.
    static func heldShape(_ selection: InkSelection, drawings: [UUID: PKDrawing]) -> (page: UUID, index: Int, shape: SnappedShape)? {
        let held = selection.filter { !$0.value.isEmpty }
        guard held.count == 1, let entry = held.first, entry.value.count == 1, let index = entry.value.first,
              let strokes = drawings[entry.key]?.strokes, strokes.indices.contains(index), let shape = shape(of: strokes[index]) else { return nil }
        return (entry.key, index, shape)
    }

    static func kind(of shape: SnappedShape) -> Kind {
        switch shape {
        case .line: .line
        case .arrow: .arrow
        case .polyline: .polyline
        case .polygon(let corners): corners.count == 3 ? .triangle : corners.count == 4 ? (isRectangle(corners) ? .rectangle : .quadrilateral) : .polygon
        case .ellipse(_, let radii, _): isRound(radii) ? .circle : .ellipse
        }
    }

    static func isRectangle(_ corners: [CGPoint]) -> Bool {
        guard corners.count == 4 else { return false }
        return (0..<4).allSatisfy { index in
            let here = corners[index], a = corners[(index + 3) % 4] - here, b = corners[(index + 1) % 4] - here
            return abs(dot(a, b)) <= 0.002 * length(a) * length(b) && length(a) > sameSpot && length(b) > sameSpot
        }
    }

    private static func isRound(_ radii: CGSize) -> Bool { abs(radii.width - radii.height) <= tolerance }

    /// Corners are given three times and sides are split evenly between them, as `SnappedShape.controlPoints` draws them.
    private static func straight(_ points: [CGPoint]) -> SnappedShape? {
        var runs: [(point: CGPoint, count: Int)] = []
        for point in points {
            if let last = runs.last, ShapeRecognizer.distance(last.point, point) <= sameSpot { runs[runs.count - 1].count += 1 } else { runs.append((point, 1)) }
        }
        guard runs.count >= 2, runs.first?.count == 3, runs.last?.count == 3 else { return nil }
        var corners: [CGPoint] = [], between: [CGPoint] = []
        for run in runs {
            switch run.count {
            case 1:
                between.append(run.point)
            case 3:
                if let from = corners.last {
                    let steps = CGFloat(between.count + 1)
                    for (index, point) in between.enumerated() {
                        let t = CGFloat(index + 1) / steps
                        guard ShapeRecognizer.distance(point, from + (run.point - from) * t) <= tolerance else { return nil }
                    }
                }
                corners.append(run.point)
                between = []
            default:
                return nil
            }
        }
        if corners.count == 2 { return .line(corners[0], corners[1]) }
        if corners.count >= 4, ShapeRecognizer.distance(corners[0], corners[corners.count - 1]) <= sameSpot { return .polygon(Array(corners.dropLast())) }
        if corners.count == 5, ShapeRecognizer.distance(corners[1], corners[3]) <= sameSpot {
            let tail = corners[0], tip = corners[1], shaft = ShapeRecognizer.distance(tail, tip)
            let heads = [ShapeRecognizer.distance(tip, corners[2]), ShapeRecognizer.distance(tip, corners[4])]
            if heads.allSatisfy({ $0 > sameSpot && $0 <= shaft }) { return .arrow(tail, tip, head: (heads[0] + heads[1]) / 2) }
        }
        return corners.count >= 3 ? .polyline(corners) : nil
    }

    /// An ellipse is drawn at even steps of its angle and runs three steps past its start, so the steps before that
    /// go once round: their middle is its centre and their spread gives its axes, even stretched since.
    private static func ellipse(_ points: [CGPoint]) -> SnappedShape? {
        let count = points.count - 3
        guard count >= 28, (0..<3).allSatisfy({ ShapeRecognizer.distance(points[count + $0], points[$0]) <= sameSpot }) else { return nil }
        let once = points[..<count]
        let n = CGFloat(count)
        let centre = CGPoint(x: once.map(\.x).reduce(0, +) / n, y: once.map(\.y).reduce(0, +) / n)
        var sxx: CGFloat = 0, syy: CGFloat = 0, sxy: CGFloat = 0
        for point in once {
            let d = point - centre
            sxx += d.x * d.x; syy += d.y * d.y; sxy += d.x * d.y
        }
        sxx *= 2 / n; syy *= 2 / n; sxy *= 2 / n
        let middle = (sxx + syy) / 2, spread = hypot((sxx - syy) / 2, sxy)
        var radii = CGSize(width: max(middle + spread, 0).squareRoot(), height: max(middle - spread, 0).squareRoot())
        var rotation = 0.5 * atan2(2 * sxy, sxx - syy)
        guard radii.height >= 1 else { return nil }
        if isRound(radii) {
            let r = (radii.width + radii.height) / 2
            radii = CGSize(width: r, height: r)
            rotation = 0
        } else if rotation > .pi / 4 {
            rotation -= .pi / 2
            radii = CGSize(width: radii.height, height: radii.width)
        } else if rotation <= -.pi / 4 {
            rotation += .pi / 2
            radii = CGSize(width: radii.height, height: radii.width)
        }
        var step: CGFloat?, previous: CGFloat?
        for point in points {
            let q = ShapeRecognizer.rotate(point, about: centre, by: -rotation) - centre
            let along = hypot(q.x / radii.width, q.y / radii.height)
            guard abs(along - 1) * max(radii.width, radii.height) <= tolerance else { return nil }
            let angle = atan2(q.y / radii.height, q.x / radii.width)
            if let previous {
                let turn = (angle - previous).remainder(dividingBy: 2 * .pi)
                if let step {
                    guard abs(turn - step) * max(radii.width, radii.height) <= tolerance else { return nil }
                } else {
                    guard abs(abs(turn) - 2 * .pi / n) * max(radii.width, radii.height) <= tolerance else { return nil }
                    step = turn
                }
            }
            previous = angle
        }
        return .ellipse(center: centre, radii: radii, rotation: rotation)
    }

    // MARK: Handles

    static func handles(of shape: SnappedShape) -> [ShapeHandle] {
        switch shape {
        case .line(let a, let b), .arrow(let a, let b, _):
            return [ShapeHandle(kind: .end, index: 0, point: a), ShapeHandle(kind: .end, index: 1, point: b)]
        case .polyline(let corners), .polygon(let corners):
            return corners.enumerated().map { ShapeHandle(kind: .corner, index: $0, point: $1) }
        case .ellipse(let centre, let radii, let rotation):
            let along = CGPoint(x: cos(rotation), y: sin(rotation)), across = CGPoint(x: -sin(rotation), y: cos(rotation))
            if isRound(radii) { return [ShapeHandle(kind: .radius, index: 0, point: centre + along * radii.width)] }
            return [ShapeHandle(kind: .axis, index: 0, point: centre + along * radii.width), ShapeHandle(kind: .axis, index: 1, point: centre + across * radii.height)]
        }
    }

    // MARK: Moving a handle

    /// The shape with `handle` dragged to `point`. Work from the shape as it was when the drag began, so nothing
    /// clamped along the way is kept.
    static func moving(_ handle: ShapeHandle, of shape: SnappedShape, to point: CGPoint, rectangle: RectangleDrag = .keepsRectangle,
                       snapsAngle: Bool = false) -> SnappedShape {
        switch shape {
        case .line(let a, let b):
            guard handle.kind == .end else { return shape }
            return handle.index == 0 ? .line(end(point, from: b, was: a, snapping: snapsAngle), b) : .line(a, end(point, from: a, was: b, snapping: snapsAngle))
        case .arrow(let tail, let tip, let head):
            guard handle.kind == .end else { return shape }
            let (a, b) = handle.index == 0 ? (end(point, from: tip, was: tail, snapping: snapsAngle), tip) : (tail, end(point, from: tail, was: tip, snapping: snapsAngle))
            return .arrow(a, b, head: min(head, ShapeRecognizer.distance(a, b) / 3))
        case .polyline(var corners):
            guard handle.kind == .corner, corners.indices.contains(handle.index) else { return shape }
            corners[handle.index] = apart(point, from: corners, index: handle.index)
            return .polyline(corners)
        case .polygon(var corners):
            guard handle.kind == .corner, corners.indices.contains(handle.index) else { return shape }
            if rectangle == .keepsRectangle, isRectangle(corners) { return .polygon(keptRectangle(corners, moving: handle.index, to: point)) }
            var moved = apart(point, from: corners, index: handle.index)
            if corners.count == 3 { moved = offLine(moved, corners[(handle.index + 1) % 3], corners[(handle.index + 2) % 3], was: corners[handle.index]) }
            corners[handle.index] = moved
            return .polygon(corners)
        case .ellipse(let centre, let radii, let rotation):
            switch handle.kind {
            case .radius:
                let r = max(ShapeRecognizer.distance(centre, point), minimumSize / 2)
                return .ellipse(center: centre, radii: CGSize(width: r, height: r), rotation: rotation)
            case .axis:
                let direction = handle.index == 0 ? CGPoint(x: cos(rotation), y: sin(rotation)) : CGPoint(x: -sin(rotation), y: cos(rotation))
                let r = max(abs(dot(point - centre, direction)), minimumSize / 2)
                return .ellipse(center: centre, radii: handle.index == 0 ? CGSize(width: r, height: radii.height) : CGSize(width: radii.width, height: r), rotation: rotation)
            default:
                return shape
            }
        }
    }

    /// A step on a handle from an assistive technology: a line a tenth longer or shorter from its other end, a circle's
    /// radius or an ellipse's axis a tenth larger or smaller, a rectangle a tenth larger or smaller from its opposite
    /// corner, any other corner a tenth further from or nearer to the middle of the corners.
    static func stepped(_ handle: ShapeHandle, of shape: SnappedShape, up: Bool) -> SnappedShape? {
        let growth = up ? ItemStep.growth : 1 / ItemStep.growth
        switch shape {
        case .line(let a, let b), .arrow(let a, let b, _):
            guard handle.kind == .end, (0...1).contains(handle.index) else { return nil }
            let (fixed, end) = handle.index == 0 ? (b, a) : (a, b)
            return moving(handle, of: shape, to: fixed + (end - fixed) * growth)
        case .polygon(let corners) where isRectangle(corners):
            guard handle.kind == .corner, corners.indices.contains(handle.index) else { return nil }
            let held = corners[(handle.index + 2) % 4]
            return moving(handle, of: shape, to: held + (corners[handle.index] - held) * growth)
        case .polygon(let corners), .polyline(let corners):
            guard handle.kind == .corner, corners.indices.contains(handle.index) else { return nil }
            let n = CGFloat(corners.count)
            let middle = CGPoint(x: corners.map(\.x).reduce(0, +) / n, y: corners.map(\.y).reduce(0, +) / n)
            return moving(handle, of: shape, to: middle + (corners[handle.index] - middle) * growth, rectangle: .movesAlone)
        case .ellipse(let centre, _, _):
            guard let point = point(of: handle, in: shape) else { return nil }
            return moving(handle, of: shape, to: centre + (point - centre) * growth)
        }
    }

    /// Where a handle of the shape is now, or nil when the shape has no such handle, as a circle has no axes.
    static func point(of handle: ShapeHandle, in shape: SnappedShape) -> CGPoint? {
        handles(of: shape).first { $0.kind == handle.kind && $0.index == handle.index }?.point
    }

    /// Whether a drag of the handle lands where it was snapped to level, upright or a diagonal.
    static func snaps(_ handle: ShapeHandle, of shape: SnappedShape, to point: CGPoint) -> Bool {
        guard handle.kind == .end else { return false }
        switch shape {
        case .line(let a, let b), .arrow(let a, let b, _):
            return snappedAngle(end: point, from: handle.index == 0 ? b : a) != point
        default:
            return false
        }
    }

    /// A line's end dragged to `point`, at least the shortest line from the end that stays.
    private static func end(_ point: CGPoint, from fixed: CGPoint, was old: CGPoint, snapping: Bool) -> CGPoint {
        let target = snapping ? snappedAngle(end: point, from: fixed) : point
        return atLeast(minimumSize, from: fixed, toward: target, else: old)
    }

    private static func atLeast(_ distance: CGFloat, from fixed: CGPoint, toward point: CGPoint, else fallback: CGPoint) -> CGPoint {
        let span = ShapeRecognizer.distance(fixed, point)
        guard span < distance else { return point }
        var direction = span > 1e-6 ? point - fixed : fallback - fixed
        if length(direction) < 1e-6 { direction = CGPoint(x: 1, y: 0) }
        return fixed + direction * (distance / length(direction))
    }

    /// A corner kept the shortest side away from every other corner.
    private static func apart(_ point: CGPoint, from corners: [CGPoint], index: Int) -> CGPoint {
        var result = point
        for (other, corner) in corners.enumerated() where other != index {
            result = atLeast(minimumSize, from: corner, toward: result, else: corners[index])
        }
        return result
    }

    /// A triangle's corner kept off the line through the other two, on the side it is dragged to.
    private static func offLine(_ point: CGPoint, _ a: CGPoint, _ b: CGPoint, was old: CGPoint) -> CGPoint {
        let side = b - a, span = length(side)
        guard span > 1e-6 else { return point }
        let normal = CGPoint(x: -side.y / span, y: side.x / span)
        let off = dot(point - a, normal), least = minimumSize / 2
        guard abs(off) < least else { return point }
        let sign: CGFloat = off != 0 ? (off > 0 ? 1 : -1) : (dot(old - a, normal) >= 0 ? 1 : -1)
        return point + normal * (sign * least - off)
    }

    /// A rectangle with one corner dragged and the opposite one held, its sides keeping their directions.
    private static func keptRectangle(_ corners: [CGPoint], moving index: Int, to point: CGPoint) -> [CGPoint] {
        let held = corners[(index + 2) % 4], one = corners[(index + 1) % 4] - held, other = corners[(index + 3) % 4] - held
        let u = one * (1 / length(one)), v = other * (1 / length(other))
        func atLeast(_ value: CGFloat, sign: CGFloat) -> CGFloat {
            guard abs(value) < minimumSize else { return value }
            return (value != 0 ? (value > 0 ? 1 : -1) : (sign >= 0 ? 1 : -1)) * minimumSize
        }
        let d = point - held, was = corners[index] - held
        let a = atLeast(dot(d, u), sign: dot(was, u)), b = atLeast(dot(d, v), sign: dot(was, v))
        var result = corners
        result[index] = held + u * a + v * b
        result[(index + 1) % 4] = held + u * a
        result[(index + 3) % 4] = held + v * b
        return result
    }

    /// Within `limit` of level, upright or a diagonal, the end is put on that direction at the same distance.
    static func snappedAngle(end: CGPoint, from start: CGPoint, within limit: CGFloat = snapLimit) -> CGPoint {
        let d = end - start, span = length(d)
        guard span > 1e-6 else { return end }
        let angle = atan2(d.y, d.x), eighth = CGFloat.pi / 4
        let nearest = (angle / eighth).rounded()
        guard abs(angle - nearest * eighth) <= limit else { return end }
        let half = CGFloat(0.5).squareRoot()
        let directions = [CGPoint(x: 1, y: 0), CGPoint(x: half, y: half), CGPoint(x: 0, y: 1), CGPoint(x: -half, y: half),
                          CGPoint(x: -1, y: 0), CGPoint(x: -half, y: -half), CGPoint(x: 0, y: -1), CGPoint(x: half, y: -half)]
        return start + directions[(Int(nearest) % 8 + 8) % 8] * span
    }

    // MARK: Redrawing

    /// The stroke redrawn as `shape`, keeping its ink, transform, nib, timing and its place in the drawing. Nil for a
    /// transform that can't be undone.
    static func reshaped(_ stroke: PKStroke, as shape: SnappedShape) -> PKStroke? {
        let own = stroke.transform
        guard abs(own.a * own.d - own.b * own.c) > 1e-9, let template = stroke.path.first, let last = stroke.path.last else { return nil }
        let start: CGPoint
        if case .polygon(let corners) = shape, let first = corners.first { start = first } else { start = template.location.applying(own) }
        let back = own.inverted()
        let locations = shape.controlPoints(startingNear: start).map { $0.applying(back) }
        guard locations.count >= 2 else { return nil }
        let step = stroke.path.count > 1 ? (last.timeOffset - template.timeOffset) / Double(stroke.path.count - 1) : 0.005
        let points = locations.enumerated().map { template.placed(at: $1, timeOffset: template.timeOffset + step * Double($0)) }
        var result = stroke
        result.path = PKStrokePath(controlPoints: points, creationDate: stroke.path.creationDate)
        return result
    }

    // MARK: Readout

    static func measure(_ shape: SnappedShape) -> Measure? {
        switch shape {
        case .line(let a, let b), .arrow(let a, let b, _):
            var degrees = atan2(a.y - b.y, b.x - a.x) * 180 / .pi
            if degrees < 0 { degrees += 360 }
            if degrees >= 359.9995 { degrees = 0 }
            return .line(length: ShapeRecognizer.distance(a, b), degrees: degrees)
        case .polygon(let corners) where isRectangle(corners):
            let one = corners[1] - corners[0], other = corners[2] - corners[1]
            return abs(one.x) >= abs(one.y) ? .rectangle(width: length(one), height: length(other)) : .rectangle(width: length(other), height: length(one))
        case .ellipse(_, let radii, _):
            return isRound(radii) ? .circle(radius: radii.width) : .ellipse(radii: radii)
        default:
            return nil
        }
    }

    private static func dot(_ a: CGPoint, _ b: CGPoint) -> CGFloat { a.x * b.x + a.y * b.y }
    private static func length(_ a: CGPoint) -> CGFloat { hypot(a.x, a.y) }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
private func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
private func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }

private extension PKStrokePoint {
    /// The same touch of the nib at another place and time.
    func placed(at place: CGPoint, timeOffset: TimeInterval) -> PKStrokePoint {
        if #available(iOS 27.0, *) {
            return PKStrokePoint(location: place, timeOffset: timeOffset, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude,
                                 secondaryScale: secondaryScale, threshold: threshold, lateralJitter: lateralJitter)
        }
        if #available(iOS 26.0, *) {
            return PKStrokePoint(location: place, timeOffset: timeOffset, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude,
                                 secondaryScale: secondaryScale, threshold: threshold)
        }
        return PKStrokePoint(location: place, timeOffset: timeOffset, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude,
                             secondaryScale: secondaryScale)
    }
}
