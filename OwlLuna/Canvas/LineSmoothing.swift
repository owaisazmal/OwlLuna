import PencilKit

/// Reshapes a stroke PencilKit has handed over by moving its control points: sharper puts each corner where its legs meet, rounder rounds it off along them, and loops and curves keep their shape.
enum LineSmoothing {
    /// Strokes of fewer points than this are left as drawn: dots, ticks and the shortest dashes.
    static let fewestPoints = 4

    /// Whether strokes in `ink` are reshaped at `level`.
    static func applies(to ink: PKInk.InkType, _ level: LineSmoothness) -> Bool {
        switch ink {
        case .pen, .monoline: level != .standard
        case .fountainPen: level == .sharper
        default: false
        }
    }

    /// What a level does. Lengths are in points on the screen.
    struct Shape: Equatable {
        /// The least turn, in radians, that is taken for a corner.
        var least: CGFloat
        /// How far along each leg from the corner its rounding starts; 0 sharpens the corner instead.
        var reach: CGFloat = 0
        /// The widest a rounded corner's arc may be, so a slight bend is rounded no more than a sharp one.
        var radius: CGFloat = 0
        /// The most of each leg a rounding may take, so short legs keep a straight part and letters stay readable.
        var share: CGFloat = 0
        /// The width of the low-pass that steadies the line between corners; 0 leaves it.
        var steady: CGFloat = 0
    }

    /// What `level` does; nil for the line as drawn.
    static func shape(_ level: LineSmoothness) -> Shape? {
        switch level {
        case .standard: nil
        case .sharper: Shape(least: .pi * 50 / 180)
        case .rounder: Shape(least: .pi / 6, reach: 5, radius: 6, share: 0.38, steady: 1.2)
        case .roundest: Shape(least: .pi / 6, reach: 8, radius: 10, share: 0.45, steady: 1.8)
        }
    }

    /// `stroke` as `level` leaves it, or nil where it stays as drawn. Strengths are in points on the screen, and `zoom` is how many of those a page point takes.
    static func reshaped(_ stroke: PKStroke, _ level: LineSmoothness, zoom: CGFloat = 1) -> PKStroke? {
        guard applies(to: stroke.ink.inkType, level), stroke.mask == nil, let shape = shape(level) else { return nil }
        let t = stroke.transform
        let scale = sqrt(abs(t.a * t.d - t.b * t.c)) * zoom
        guard scale.isFinite, scale > 0.0001 else { return nil }
        return reshaped(stroke, shape, unit: 1 / scale)
    }

    /// `stroke` reshaped, where `unit` is the length of a screen point in the stroke's own coordinates.
    static func reshaped(_ stroke: PKStroke, _ shape: Shape, unit: CGFloat) -> PKStroke? {
        let path = stroke.path
        let points = Array(path)
        guard points.count >= fewestPoints, points.allSatisfy({ $0.location.x.isFinite && $0.location.y.isFinite }) else { return nil }
        let line = Touches(points.map(\.location))
        guard line.length > 4 * unit else { return nil }
        let found = corners(line, least: shape.least, unit: unit)
        var moved: [PKStrokePoint]
        if shape.reach > 0 {
            moved = rounded(points, path, line, found, shape, unit: unit)
            if shape.steady > 0 { moved = steadied(moved, sigma: shape.steady * unit, keeping: found.filter(\.cusp).map(\.centre), line) }
        } else {
            guard !found.isEmpty else { return nil }
            moved = sharpened(points, path, line, found, unit: unit)
        }
        guard moved.count >= fewestPoints else { return nil }
        let still = 0.01 * unit
        if moved.count == points.count, !zip(moved, points).contains(where: { abs($0.location.x - $1.location.x) > still || abs($0.location.y - $1.location.y) > still }) {
            return nil
        }
        var changed = stroke
        changed.path = PKStrokePath(controlPoints: moved, creationDate: path.creationDate)
        return changed
    }

    // MARK: Corners

    /// A place where the line turns within a short length and runs on straight either side.
    struct Corner {
        /// The part that turns, as lengths along the touches.
        var start: CGFloat, end: CGFloat
        /// Where along the touches the corner is nearest its tip.
        var centre: CGFloat
        /// Where the two legs meet, in the touches' own coordinates less their first point.
        var meet: CGPoint
        /// Where a sharpened corner's tip goes: where the legs meet, or as far towards it as a point may move.
        var tip: CGPoint
        /// The legs' directions, into the corner and out of it.
        var into: CGPoint, out: CGPoint
        /// How far the line turns, in radians, signed.
        var turn: CGFloat
        /// The line turns right back on itself, as at the foot of an n.
        var cusp: Bool
    }

    /// Lengths in screen points the corner finder works with.
    enum Reach {
        static let step: CGFloat = 0.25, smooth: CGFloat = 0.5, arm: CGFloat = 3, leg: CGFloat = 3, shortestLeg: CGFloat = 1
        static let cuspArm: CGFloat = 0.75, cuspGap: CGFloat = 0.4, furthestMove: CGFloat = 3
        /// Turning beyond this, the same way, just past a corner's ends belongs to the corner, as where a hand rounds it over several touches.
        static let legBend: CGFloat = .pi / 9
        /// A turn at least this sharp within a short length is the line going back on itself.
        static let cuspTurn: CGFloat = .pi * 150 / 180
        /// A corner turns no further than this; beyond it the legs run side by side, as round a narrow loop.
        static let widestTurn: CGFloat = .pi * 160 / 180
        /// How fast the line may still turn just beyond a corner's arms, against the corner itself.
        static let growth: CGFloat = 0.5
        /// The steadying low-pass is kept this far under the radius of a bend.
        static let bendShare: CGFloat = 0.6
    }

    /// The corners of `line`, in order: a turn of `least` or more over an arm either side, with the line running on straight beyond it to the next touch and legs that meet ahead. Cusps come first.
    static func corners(_ line: Touches, least: CGFloat, unit: CGFloat) -> [Corner] {
        let total = line.length
        var h = Reach.step * unit
        if total / h > 40_000 { h = total / 40_000 }
        let count = Int(total / h)
        guard count >= 8 else { return [] }
        var q = [CGPoint](), hint = 0
        q.reserveCapacity(count + 2)
        for k in 0...count { q.append(line.place(CGFloat(k) * h, hint: &hint)) }
        if total - CGFloat(count) * h > h * 0.01 { q.append(line.p[line.p.count - 1]) }
        let segments = q.count - 1
        var theta = [CGFloat](repeating: 0, count: segments)
        var previous: CGFloat = 0, have = false
        for k in 0..<segments {
            let dx = q[k + 1].x - q[k].x, dy = q[k + 1].y - q[k].y
            guard dx * dx + dy * dy > h * h * 0.01 else { theta[k] = k > 0 ? theta[k - 1] : 0; continue }
            let a = atan2(dy, dx)
            if have {
                var d = a - previous
                while d > .pi { d -= 2 * .pi }
                while d <= -.pi { d += 2 * .pi }
                theta[k] = (k > 0 ? theta[k - 1] : 0) + d
            } else {
                for j in 0...k { theta[j] = a }
                have = true
            }
            previous = a
        }
        let m = max(Int((Reach.smooth * unit / h).rounded()), 1)
        var prefix = [CGFloat](repeating: 0, count: segments + 1)
        for k in 0..<segments { prefix[k + 1] = prefix[k] + theta[k] }
        var smooth = [CGFloat](repeating: 0, count: segments)
        for k in 0..<segments {
            let a = max(0, k - m), b = min(segments, k + m + 1)
            smooth[k] = (prefix[b] - prefix[a]) / CGFloat(b - a)
        }
        let arm = max(Int((Reach.arm * unit / h).rounded()), 2)
        guard segments > 2 * arm else { return [] }

        let near = max(Int((Reach.cuspArm * unit / h).rounded()), 1), wide = 2 * near
        func turnsBack(_ k: Int, _ c: Int, _ cosine: CGFloat) -> Bool {
            let u = offset(q[k], q[k - c]), v = offset(q[k + c], q[k]), dot = u.x * v.x + u.y * v.y
            return dot < 0 && dot * dot >= cosine * cosine * (u.x * u.x + u.y * u.y) * (v.x * v.x + v.y * v.y)
        }
        func span(_ k: Int) -> CGFloat { hypot(q[k].x - q[k - wide].x, q[k].y - q[k - wide].y) + hypot(q[k + wide].x - q[k].x, q[k + wide].y - q[k].y) }
        let together = Reach.cuspGap * unit
        func legsTogether(_ k: Int) -> Bool { hypot(q[k + wide].x - q[k - wide].x, q[k + wide].y - q[k - wide].y) <= together }
        let back = cos(Reach.cuspTurn), roughlyBack = cos(Reach.cuspTurn - .pi / 18)
        var tips: [Int] = []
        var k = wide
        while k <= segments - wide {
            guard turnsBack(k, near, back), turnsBack(k, wide, roughlyBack) else { k += 1; continue }
            var tip = k, far = span(k), j = k + 1
            while j <= segments - wide, turnsBack(j, near, back), turnsBack(j, wide, roughlyBack) {
                if span(j) > far { far = span(j); tip = j }
                j += 1
            }
            if let last = tips.last, tip - last < 2 * wide { k = j; continue }
            guard legsTogether(tip) else { k = j; continue }
            tips.append(tip)
            k = j
        }
        var pieces: [(Int, Int)] = [], lo = 0
        for tip in tips {
            pieces.append((lo, tip - wide - 1))
            lo = tip + wide
        }
        pieces.append((lo, segments - 1))

        var regions: [(Int, Int, Int, Int)] = []
        for (pieceIndex, piece) in pieces.enumerated() where piece.1 - piece.0 >= 2 * arm + arm / 2 {
            var runStart = -1, runSign: CGFloat = 0
            func closeRun(_ end: Int) {
                guard runStart >= 0 else { return }
                var best: CGFloat = 0
                for k in runStart...end { best = max(best, abs(smooth[k + arm] - smooth[k - arm])) }
                var first = -1, last = -1
                for k in runStart...end where abs(smooth[k + arm] - smooth[k - arm]) >= best * 0.97 {
                    if first < 0 { first = k }
                    last = k
                }
                let peak = (first + last) / 2
                let before = smooth[peak - arm], after = smooth[peak + arm], turn = after - before
                var a = peak - arm, b = peak + arm
                while a < peak, abs(smooth[a] - before) <= abs(turn) * 0.03 { a += 1 }
                while b > peak, abs(after - smooth[b]) <= abs(turn) * 0.03 { b -= 1 }
                regions.append((a, b, peak, pieceIndex))
                runStart = -1
            }
            let quarter = max(arm / 4, 1)
            var touchBefore = 0, touchAfter = 0
            for k in (piece.0 + arm)...(piece.1 - arm) {
                let inner = smooth[k + arm] - smooth[k - arm], sign: CGFloat = inner < 0 ? -1 : 1
                let s1 = CGFloat(k - arm) * h, s2 = CGFloat(k + arm) * h
                while touchBefore + 1 < line.s.count, line.s[touchBefore + 1] < s1 - h * 0.1 { touchBefore += 1 }
                while touchAfter < line.s.count - 1, line.s[touchAfter] <= s2 + h * 0.1 { touchAfter += 1 }
                let reach1 = max(arm, Int(((s1 - line.s[touchBefore]) / h).rounded(.up)) + m + 1), reach2 = max(arm, Int(((line.s[touchAfter] - s2) / h).rounded(.up)) + m + 1)
                let e1 = min(reach1, k - arm - piece.0), e2 = min(reach2, piece.1 - (k + arm))
                var isCorner = abs(inner) >= least && e1 >= quarter && e2 >= quarter
                if isCorner {
                    let rate = abs(inner) / CGFloat(2 * arm)
                    let grow1 = (smooth[k - arm] - smooth[k - arm - e1]) * sign / CGFloat(e1), grow2 = (smooth[k + arm + e2] - smooth[k + arm]) * sign / CGFloat(e2)
                    isCorner = grow1 <= Reach.growth * rate && grow2 <= Reach.growth * rate
                }
                if isCorner, runStart >= 0, sign == runSign { continue }
                closeRun(k - 1)
                if isCorner { runStart = k; runSign = sign }
            }
            closeRun(piece.1 - arm)
        }

        var merged: [(Int, Int, Int, Int)] = []
        for region in regions {
            if let last = merged.last, last.3 == region.3, region.0 <= last.1 + m,
               (smooth[region.1] - smooth[region.0]) * (smooth[last.1] - smooth[last.0]) > 0 {
                merged[merged.count - 1].1 = max(last.1, region.1)
            } else {
                merged.append(region)
            }
        }
        regions = merged

        var found: [Corner] = []
        let leg = Reach.leg * unit, shortest = Reach.shortestLeg * unit
        var grown = (piece: -1, end: -1)
        for (index, region) in regions.enumerated() {
            let piece = pieces[region.3]
            let previous = grown.piece == region.3 ? grown.end + 1 : piece.0
            let following = index + 1 < regions.count && regions[index + 1].3 == region.3 ? regions[index + 1].0 - 1 : piece.1
            var first = region.0, last = region.1
            let sign: CGFloat = smooth[last] - smooth[first] < 0 ? -1 : 1
            for _ in 0..<4 {
                let span = min(arm, first - previous), bend = span > 0 ? (smooth[first] - smooth[first - span]) * sign : 0
                guard bend > Reach.legBend else { break }
                var j = first - span
                while j < first, (smooth[j] - smooth[first - span]) * sign < bend * 0.05 { j += 1 }
                first = j
            }
            for _ in 0..<4 {
                let span = min(arm, following - last), bend = span > 0 ? (smooth[last + span] - smooth[last]) * sign : 0
                guard bend > Reach.legBend else { break }
                var j = last + span
                while j > last, (smooth[last + span] - smooth[j]) * sign < bend * 0.05 { j -= 1 }
                last = j
            }
            grown = (region.3, last)
            let start = CGFloat(first) * h, end = CGFloat(last + 1) * h
            let reachBefore = min(leg, start - CGFloat(previous) * h), reachAfter = min(leg, CGFloat(following + 1) * h - end)
            guard reachBefore >= shortest, reachAfter >= shortest else { continue }
            let a = line.place(start), b = line.place(end)
            let into = unit2(offset(a, line.place(start - reachBefore))), out = unit2(offset(line.place(end + reachAfter), b))
            let cross = into.x * out.y - into.y * out.x, dot = into.x * out.x + into.y * out.y
            let turn = atan2(cross, dot)
            guard abs(turn) >= least, abs(turn) <= Reach.widestTurn else { continue }
            let d = offset(b, a)
            let t1 = (d.x * out.y - d.y * out.x) / cross, t2 = (into.x * d.y - into.y * d.x) / cross
            guard t1 >= -0.25 * unit, t2 >= -0.25 * unit, t1 <= 3 * leg, t2 <= 3 * leg else { continue }
            let meet = CGPoint(x: a.x + t1 * into.x, y: a.y + t1 * into.y)
            var tip = meet
            let near = line.nearest(tip, from: start, to: end)
            let gap = hypot(tip.x - near.place.x, tip.y - near.place.y), cap = Reach.furthestMove * unit
            if gap > cap { tip = CGPoint(x: near.place.x + (tip.x - near.place.x) * cap / gap, y: near.place.y + (tip.y - near.place.y) * cap / gap) }
            found.append(Corner(start: start, end: end, centre: near.along, meet: meet, tip: tip, into: into, out: out, turn: turn, cusp: false))
        }
        for tip in tips {
            let into = unit2(offset(q[tip], q[tip - wide])), out = unit2(offset(q[tip + wide], q[tip]))
            found.append(Corner(start: CGFloat(tip - wide) * h, end: CGFloat(tip + wide) * h, centre: CGFloat(tip) * h, meet: q[tip], tip: q[tip], into: into, out: out,
                                turn: atan2(into.x * out.y - into.y * out.x, into.x * out.x + into.y * out.y), cusp: true))
        }
        return found.sorted { $0.centre < $1.centre }
    }

    // MARK: Sharper

    /// The points with each corner's turning part laid along its legs and the tip given three times, which takes the curve through it; a corner it already passes through is left.
    private static func sharpened(_ points: [PKStrokePoint], _ path: PKStrokePath, _ line: Touches, _ corners: [Corner], unit: CGFloat) -> [PKStrokePoint] {
        let corners = corners.filter { corner in
            let centre = line.place(corner.centre)
            var at = line.segment(corner.start).0, held = 0
            while at < line.p.count, line.s[at] <= corner.end {
                if hypot(line.p[at].x - centre.x, line.p[at].y - centre.y) <= 0.01 * unit { held += 1 }
                at += 1
            }
            return held < 3
        }
        guard !corners.isEmpty else { return points }
        var out: [PKStrokePoint] = []
        out.reserveCapacity(points.count + 3 * corners.count)
        var c = 0, tipLaid = false
        let close = (corners.map { $0.end - $0.start }.min() ?? 0) * 0.02
        for (i, point) in points.enumerated() {
            let s = line.s[i]
            while c < corners.count, s >= corners[c].end {
                if !tipLaid { out += tip(corners[c], line.point(at: corners[c].centre, path), line) }
                c += 1; tipLaid = false
            }
            guard c < corners.count, s > corners[c].start else { out.append(point); continue }
            let corner = corners[c], atTip = abs(s - corner.centre) <= close
            if !tipLaid, s >= corner.centre - close {
                out += tip(corner, atTip ? point : line.point(at: corner.centre, path), line)
                tipLaid = true
            }
            if atTip { continue }
            let a = line.place(corner.start), b = line.place(corner.end)
            let place: CGPoint
            if s < corner.centre {
                let f = (s - corner.start) / max(corner.centre - corner.start, 1e-12)
                place = CGPoint(x: a.x + (corner.tip.x - a.x) * f, y: a.y + (corner.tip.y - a.y) * f)
            } else {
                let f = (s - corner.centre) / max(corner.end - corner.centre, 1e-12)
                place = CGPoint(x: corner.tip.x + (b.x - corner.tip.x) * f, y: corner.tip.y + (b.y - corner.tip.y) * f)
            }
            out.append(point.placed(at: line.absolute(place)))
        }
        return out
    }

    /// The tip three times over, with the values of the touch nearest it.
    private static func tip(_ corner: Corner, _ nib: PKStrokePoint, _ line: Touches) -> [PKStrokePoint] {
        let point = nib.placed(at: line.absolute(corner.tip))
        return [point, point, point]
    }

    // MARK: Rounder

    /// The points with each corner's tip replaced by an arc that leaves the legs where they are `reach` from meeting. Cusps are left as drawn.
    private static func rounded(_ points: [PKStrokePoint], _ path: PKStrokePath, _ line: Touches, _ corners: [Corner], _ shape: Shape, unit: CGFloat) -> [PKStrokePoint] {
        struct Arc { var from: CGFloat, to: CGFloat, points: [PKStrokePoint] }
        var arcs: [Arc] = []
        for (index, corner) in corners.enumerated() where !corner.cusp {
            let half = abs(corner.turn) / 2
            let before = corner.centre - (index > 0 ? corners[index - 1].centre : 0)
            let after = (index + 1 < corners.count ? corners[index + 1].centre : line.length) - corner.centre
            let a = line.place(corner.start), b = line.place(corner.end)
            let meet = corner.meet, t1 = hypot(meet.x - a.x, meet.y - a.y), t2 = hypot(meet.x - b.x, meet.y - b.y)
            let reach = min(shape.reach * unit, shape.radius * unit * tan(half), shape.share * before, shape.share * after)
            guard reach > max(t1, t2) + 0.1 * unit else { continue }
            let from = corner.start - (reach - t1), to = corner.end + (reach - t2)
            guard from > 0, to < line.length, from > arcs.last?.to ?? 0 else { continue }
            let p0 = CGPoint(x: meet.x - corner.into.x * reach, y: meet.y - corner.into.y * reach)
            let p2 = CGPoint(x: meet.x + corner.out.x * reach, y: meet.y + corner.out.y * reach)
            let w = cos(half), length = reach / max(tan(half), 0.01) * abs(corner.turn)
            let middle = CGPoint(x: (p0.x + 2 * w * meet.x + p2.x) / (2 + 2 * w), y: (p0.y + 2 * w * meet.y + p2.y) / (2 + 2 * w))
            guard hypot(middle.x - meet.x, middle.y - meet.y) > drawnCut(path, line, meet, from: corner.start, to: corner.end) + 0.1 * unit else { continue }
            let n = min(max(Int((length / (0.5 * unit)).rounded(.up)), 4), 64)
            var made: [PKStrokePoint] = []
            for j in 0...n {
                let u = CGFloat(j) / CGFloat(n), b0 = (1 - u) * (1 - u), b1 = 2 * u * (1 - u) * w, b2 = u * u, sum = b0 + b1 + b2
                let place = CGPoint(x: (b0 * p0.x + b1 * meet.x + b2 * p2.x) / sum, y: (b0 * p0.y + b1 * meet.y + b2 * p2.y) / sum)
                made.append(line.point(at: from + (to - from) * u, path).placed(at: line.absolute(place)))
            }
            arcs.append(Arc(from: from, to: to, points: made))
        }
        guard !arcs.isEmpty else { return points }
        var out: [PKStrokePoint] = []
        out.reserveCapacity(points.count + arcs.reduce(0) { $0 + $1.points.count })
        var c = 0
        for (i, point) in points.enumerated() {
            let s = line.s[i]
            while c < arcs.count, s >= arcs[c].to { out.append(contentsOf: arcs[c].points); c += 1 }
            if c < arcs.count, s > arcs[c].from { continue }
            out.append(point)
        }
        return out
    }

    /// How near PencilKit's curve comes to `meet` between two lengths along the touches.
    private static func drawnCut(_ path: PKStrokePath, _ line: Touches, _ meet: CGPoint, from: CGFloat, to: CGFloat) -> CGFloat {
        let first = CGFloat(max(line.segment(from).0 - 1, 0)), last = CGFloat(min(line.segment(to).0 + 2, path.count - 1))
        var nearest = CGFloat.infinity, u = first
        while u <= last {
            let place = path.interpolatedLocation(at: u)
            nearest = min(nearest, hypot(place.x - line.origin.x - meet.x, place.y - line.origin.y - meet.y))
            u += 0.25
        }
        return nearest
    }

    /// The points moved by a size-keeping low-pass (twice a low-pass less the low-pass of that), narrowed under each bend's radius and held at the ends and at `keeping`, where the line turns back.
    private static func steadied(_ points: [PKStrokePoint], sigma: CGFloat, keeping: [CGFloat], _ line: Touches) -> [PKStrokePoint] {
        let places = points.map(\.location)
        let n = places.count
        var s = [CGFloat](repeating: 0, count: n)
        for i in 1..<n { s[i] = s[i - 1] + hypot(places[i].x - places[i - 1].x, places[i].y - places[i - 1].y) }
        var widths = [CGFloat](repeating: 0, count: n)
        var back = 0, ahead = 0
        for i in 1..<(n - 1) {
            while back < i, s[back + 1] <= s[i] - sigma { back += 1 }
            ahead = max(ahead, i)
            while ahead < n - 1, s[ahead] < s[i] + sigma { ahead += 1 }
            let u = CGPoint(x: places[i].x - places[back].x, y: places[i].y - places[back].y), v = CGPoint(x: places[ahead].x - places[i].x, y: places[ahead].y - places[i].y)
            let turn = abs(atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y))
            let arm = (s[ahead] - s[back]) / 2
            widths[i] = min(sigma, turn > 0.001 ? Reach.bendShare * arm / turn : sigma)
        }
        var narrowest = widths
        for i in 1..<(n - 1) { narrowest[i] = min(widths[i - 1], widths[i], widths[i + 1]) }
        var pins = [0]
        if !keeping.isEmpty {
            var k = 0
            for target in keeping {
                let place = line.absolute(line.place(target))
                var best = CGFloat.infinity, at = -1
                while k < n {
                    let d = hypot(places[k].x - place.x, places[k].y - place.y)
                    if d < best { best = d; at = k } else if best < sigma { break }
                    k += 1
                }
                if at > pins.last!, at < n - 1 { pins.append(at) }
                k = max(at, 0)
            }
        }
        pins.append(n - 1)
        var moved = places
        for (from, to) in zip(pins, pins.dropFirst()) where to - from >= 2 {
            let part = Array(places[from...to]), partS = Array(s[from...to]).map { $0 - s[from] }, partW = Array(narrowest[from...to])
            let once = lowPass(part, partS, sigma: partW), twice = lowPass(once, partS, sigma: partW)
            for j in 1..<(part.count - 1) { moved[from + j] = CGPoint(x: 2 * once[j].x - twice[j].x, y: 2 * once[j].y - twice[j].y) }
        }
        return zip(points, moved).map { $0.location == $1 ? $0 : $0.placed(at: $1) }
    }

    /// A low-pass along the line's length `s`, `sigma` wide at each point, by a triweight kernel; the window narrows towards the ends, so they stay where they are.
    static func lowPass(_ p: [CGPoint], _ s: [CGFloat], sigma: [CGFloat]) -> [CGPoint] {
        let n = p.count
        guard n >= 3, let total = s.last, total > 0 else { return p }
        var out = p, first = 0
        for i in 1..<(n - 1) {
            let reach = min(3 * sigma[i], s[i], total - s[i])
            guard reach > total * 1e-9 else { continue }
            let k = 1 / (reach * reach)
            while first > 0, s[first - 1] >= s[i] - reach { first -= 1 }
            while s[first] < s[i] - reach { first += 1 }
            var x: CGFloat = 0, y: CGFloat = 0, sum: CGFloat = 0, j = first
            while j < n, s[j] <= s[i] + reach {
                let d = s[j] - s[i], span = ((j + 1 < n ? s[j + 1] : s[j]) - (j > 0 ? s[j - 1] : s[j])) / 2
                let r = 1 - k * d * d, w = r > 0 ? span * r * r * r : 0
                x += w * (p[j].x - p[i].x); y += w * (p[j].y - p[i].y); sum += w
                j += 1
            }
            if sum > 0 { out[i] = CGPoint(x: p[i].x + x / sum, y: p[i].y + y / sum) }
        }
        return out
    }
}

extension LineSmoothing {
/// The touches of a stroke as a line, measured from its first point so that whiteboard coordinates keep their precision.
struct Touches {
    let origin: CGPoint
    let p: [CGPoint]
    let s: [CGFloat]
    var length: CGFloat { s[s.count - 1] }

    init(_ points: [CGPoint]) {
        origin = points.first ?? .zero
        p = points.map { CGPoint(x: $0.x - (points.first?.x ?? 0), y: $0.y - (points.first?.y ?? 0)) }
        var s = [CGFloat](repeating: 0, count: max(points.count, 1))
        for i in p.indices.dropFirst() { s[i] = s[i - 1] + hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) }
        self.s = s
    }

    func absolute(_ place: CGPoint) -> CGPoint { CGPoint(x: place.x + origin.x, y: place.y + origin.y) }

    /// The segment that holds `x` and how far along it `x` is.
    func segment(_ x: CGFloat) -> (Int, CGFloat) {
        guard p.count > 1 else { return (0, 0) }
        var lo = 0, hi = p.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if s[mid] <= x { lo = mid } else { hi = mid }
        }
        let span = s[lo + 1] - s[lo]
        return (lo, span > 0 ? min(max((x - s[lo]) / span, 0), 1) : 0)
    }

    func place(_ x: CGFloat) -> CGPoint {
        let (i, f) = segment(x)
        guard i + 1 < p.count else { return p[i] }
        return CGPoint(x: p[i].x + (p[i + 1].x - p[i].x) * f, y: p[i].y + (p[i + 1].y - p[i].y) * f)
    }

    /// `place(_:)` for lengths given in order, walking on from `hint`.
    func place(_ x: CGFloat, hint: inout Int) -> CGPoint {
        while hint < p.count - 2, s[hint + 1] <= x { hint += 1 }
        guard hint + 1 < p.count else { return p[hint] }
        let span = s[hint + 1] - s[hint], f = span > 0 ? min(max((x - s[hint]) / span, 0), 1) : 0
        return CGPoint(x: p[hint].x + (p[hint + 1].x - p[hint].x) * f, y: p[hint].y + (p[hint + 1].y - p[hint].y) * f)
    }

    /// The nearest place to `target` on the touches between two lengths along them.
    func nearest(_ target: CGPoint, from: CGFloat, to: CGFloat) -> (place: CGPoint, along: CGFloat) {
        var (i, _) = segment(from)
        var best = (place: place(from), along: from)
        var bestD = hypot(best.place.x - target.x, best.place.y - target.y)
        while i + 1 < p.count, s[i] < to {
            let a = p[i], b = p[i + 1], dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
            var f = l > 0 ? ((target.x - a.x) * dx + (target.y - a.y) * dy) / l : 0
            let lo = s[i + 1] > s[i] ? max((from - s[i]) / (s[i + 1] - s[i]), 0) : 0, hi = s[i + 1] > s[i] ? min((to - s[i]) / (s[i + 1] - s[i]), 1) : 0
            f = min(max(f, lo), hi)
            let place = CGPoint(x: a.x + dx * f, y: a.y + dy * f), d = hypot(place.x - target.x, place.y - target.y)
            if d < bestD { bestD = d; best = (place, s[i] + (s[i + 1] - s[i]) * f) }
            i += 1
        }
        return best
    }

    /// PencilKit's own values for the nib at length `x` along the touches, with time running straight between the two touches either side.
    func point(at x: CGFloat, _ path: PKStrokePath) -> PKStrokePoint {
        let (i, f) = segment(x)
        let made = path.interpolatedPoint(at: CGFloat(i) + f)
        let next = min(i + 1, path.count - 1)
        return made.timed(path[i].timeOffset + (path[next].timeOffset - path[i].timeOffset) * Double(f))
    }
}
}

private func unit2(_ v: CGPoint) -> CGPoint {
    let l = hypot(v.x, v.y)
    return l > 0 ? CGPoint(x: v.x / l, y: v.y / l) : .zero
}

private func offset(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }

private extension PKStrokePoint {
    /// The same touch of the nib at another place. PencilKit cuts a point's height down to a thousandth of its width, so a quarter of a thousandth more is asked for.
    func placed(at place: CGPoint) -> PKStrokePoint { made(place, timeOffset) }

    func timed(_ time: TimeInterval) -> PKStrokePoint { made(location, time) }

    private func made(_ place: CGPoint, _ time: TimeInterval) -> PKStrokePoint {
        var size = size
        if size.width > 0, size.height > 0 { size.height = size.width * ((size.height / size.width * 1000).rounded() + 0.25) / 1000 }
        if #available(iOS 27.0, *) {
            return PKStrokePoint(location: place, timeOffset: time, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude,
                                 secondaryScale: secondaryScale, threshold: threshold, lateralJitter: lateralJitter)
        }
        if #available(iOS 26.0, *) {
            return PKStrokePoint(location: place, timeOffset: time, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude,
                                 secondaryScale: secondaryScale, threshold: threshold)
        }
        return PKStrokePoint(location: place, timeOffset: time, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude,
                             secondaryScale: secondaryScale)
    }
}
