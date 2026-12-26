import XCTest
import PencilKit
@testable import OwlLuna

/// Line Smoothness's filter on its own: which corners it finds, how it moves them, and what it keeps of a stroke.
final class LineSmoothingTests: XCTestCase {
    /// How fast a hand samples: a finger at 60 Hz and on a ProMotion screen at 120 Hz, PencilKit merging touches nearer than 2 pt, and an Apple Pencil at 240 Hz.
    private static let hands: [(name: String, hz: Double, merge: CGFloat, pencil: Bool)] = [("60 Hz finger", 60, 2, false), ("120 Hz finger", 120, 2, false), ("240 Hz Pencil", 240, 0, true)]

    // MARK: Writing

    /// A line as a hand means it, with the sharp corners it was aiming for.
    private struct Intended {
        var name: String
        var line: [CGPoint]
        var corners: [CGPoint]
        var turnsBack: [CGPoint]
        var ring: (centre: CGPoint, radius: CGFloat)?
    }

    /// Builds a letter from straight legs and arcs, in units of its height; each corner is rounded off by the hand to `radius`.
    private final class Letter {
        private var points: [(CGPoint, Bool)] = []
        private let origin: CGPoint, height: CGFloat
        init(_ x: CGFloat, _ y: CGFloat, at origin: CGPoint, height: CGFloat) {
            self.origin = origin
            self.height = height
            points.append((place(x, y), false))
        }
        func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * height, y: origin.y + y * height) }
        @discardableResult func line(_ x: CGFloat, _ y: CGFloat, corner: Bool = true) -> Letter {
            if corner { points[points.count - 1].1 = true }
            points.append((place(x, y), false))
            return self
        }
        @discardableResult func arc(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, from start: CGFloat, sweep: CGFloat) -> Letter {
            let steps = max(Int(abs(sweep) * r * height / 3), 8)
            for i in 0...steps {
                let a = (start + sweep * CGFloat(i) / CGFloat(steps)) * .pi / 180
                points.append((CGPoint(x: origin.x + (cx + r * cos(a)) * height, y: origin.y + (cy + r * sin(a)) * height), false))
            }
            return self
        }
        func made(_ name: String, radius: CGFloat, ring: (CGFloat, CGFloat, CGFloat)? = nil) -> Intended {
            let p = points.map(\.0)
            var s = [CGFloat](repeating: 0, count: p.count)
            for i in 1..<p.count { s[i] = s[i - 1] + hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y) }
            let bends = points.indices.filter { points[$0].1 && $0 > 0 && $0 < p.count - 1 }
            var out: [CGPoint] = [], corners: [CGPoint] = [], turnsBack: [CGPoint] = [], i = 0
            for (k, b) in bends.enumerated() {
                let u = unit(p[b], p[b - 1]), v = unit(p[b + 1], p[b])
                let turn = abs(atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y))
                if turn > .pi / 6, turn < .pi * 8 / 9 { corners.append(p[b]) } else if turn >= .pi * 8 / 9 { turnsBack.append(p[b]) }
                let before = s[b] - (k > 0 ? s[bends[k - 1]] : 0), after = (k + 1 < bends.count ? s[bends[k + 1]] : s[s.count - 1]) - s[b]
                let reach = min(radius * tan(min(turn, .pi * 0.985) / 2), 3 * radius, 0.3 * before, 0.3 * after)
                let a = along(p, s, s[b] - reach), c = along(p, s, s[b] + reach)
                while i < p.count, s[i] < s[b] - reach { out.append(p[i]); i += 1 }
                for j in 0...16 {
                    let t = CGFloat(j) / 16, w = cos(turn / 2), b0 = (1 - t) * (1 - t), b1 = 2 * t * (1 - t) * w, b2 = t * t, sum = b0 + b1 + b2
                    out.append(CGPoint(x: (b0 * a.x + b1 * p[b].x + b2 * c.x) / sum, y: (b0 * a.y + b1 * p[b].y + b2 * c.y) / sum))
                }
                while i < p.count, s[i] <= s[b] + reach { i += 1 }
            }
            out += p[i...]
            return Intended(name: name, line: out, corners: corners, turnsBack: turnsBack, ring: ring.map { (place($0.0, $0.1), $0.2 * height) })
        }
        private func along(_ p: [CGPoint], _ s: [CGFloat], _ x: CGFloat) -> CGPoint {
            var i = 1
            while i < p.count - 1, s[i] < x { i += 1 }
            let f = min(max((x - s[i - 1]) / max(s[i] - s[i - 1], 1e-9), 0), 1)
            return CGPoint(x: p[i - 1].x + (p[i].x - p[i - 1].x) * f, y: p[i - 1].y + (p[i].y - p[i - 1].y) * f)
        }
    }

    private static func unit(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        let dx = a.x - b.x, dy = a.y - b.y, l = max(hypot(dx, dy), 1e-9)
        return CGPoint(x: dx / l, y: dy / l)
    }

    /// Capital letters of sharp corners and small letters of loops, curves and cusps, `height` points tall, a different hand radius at each letter.
    private func letters(_ height: CGFloat, at origin: CGPoint = CGPoint(x: 20, y: 20), only names: Set<String>? = nil) -> [Intended] {
        var x = origin.x, out: [Intended] = [], seed: CGFloat = 0
        func add(_ name: String, _ width: CGFloat, _ make: (Letter) -> Intended) {
            guard names?.contains(name) ?? true else { return }
            out.append(make(Letter(0, 0, at: CGPoint(x: x, y: origin.y), height: height)))
            x += (width + 0.25) * height
        }
        func start(_ px: CGFloat, _ py: CGFloat) -> Letter { Letter(px, py, at: CGPoint(x: x, y: origin.y), height: height) }
        func radius() -> CGFloat { seed += 1; return 0.5 + 1.5 * (sin(seed * 12.9898) * 0.5 + 0.5) }
        add("M", 0.9) { _ in start(0, 1).line(0, 0).line(0.45, 0.65).line(0.9, 0).line(0.9, 1).made("M", radius: radius()) }
        add("V", 0.8) { _ in start(0, 0).line(0.4, 1).line(0.8, 0).made("V", radius: radius()) }
        add("Z", 0.8) { _ in start(0, 0).line(0.75, 0).line(0, 1).line(0.8, 1).made("Z", radius: radius()) }
        add("W", 1) { _ in start(0, 0).line(0.25, 1).line(0.5, 0.35).line(0.75, 1).line(1, 0).made("W", radius: radius()) }
        add("L", 0.6) { _ in start(0, 0).line(0, 1).line(0.6, 1).made("L", radius: radius()) }
        add("e", 0.5) { _ in
            start(0.19, 0.98).line(0.35, 0.86, corner: false).arc(0.25, 0.72, 0.17, from: 53, sweep: -320).line(0.5, 0.9, corner: false).made("e", radius: 1, ring: (0.25, 0.72, 0.17))
        }
        add("l", 0.4) { _ in
            start(0, 1).line(0.29, 0.31, corner: false).arc(0.21, 0.27, 0.09, from: 23, sweep: -205).line(0.12, 1, corner: false).made("l", radius: 1, ring: (0.21, 0.27, 0.09))
        }
        add("o", 0.5) { _ in start(0.37, 0.54).arc(0.25, 0.75, 0.25, from: -60, sweep: -380).made("o", radius: 1, ring: (0.25, 0.75, 0.25)) }
        add("a", 0.6) { _ in
            start(0.47, 0.62).arc(0.25, 0.75, 0.24, from: -30, sweep: -320).line(0.49, 0.5, corner: false).line(0.53, 1).made("a", radius: 0.25, ring: (0.25, 0.75, 0.24))
        }
        add("n", 0.45) { _ in start(0, 0.5).line(0, 1).line(0.02, 0.68).arc(0.2, 0.68, 0.18, from: 180, sweep: 180).line(0.38, 1, corner: false).made("n", radius: 0.25) }
        add("u", 0.45) { _ in
            start(0, 0.5).line(0, 0.8, corner: false).arc(0.18, 0.8, 0.18, from: 180, sweep: -180).line(0.36, 0.5, corner: false).line(0.38, 1).made("u", radius: 0.25)
        }
        return out
    }

    /// The touches a hand gives along `line`: slower where it turns, with a little tremor, sampled at the hand's rate.
    private func written(_ line: [CGPoint], hz: Double, merge: CGFloat = 0, pencil: Bool = false, speed: CGFloat = 250, seed: Int = 1,
                         ink: PKInk.InkType = .pen, date: TimeInterval = 1_790_000_000) -> PKStroke {
        var dense = [line[0]]
        for q in line.dropFirst() {
            let last = dense[dense.count - 1], d = hypot(q.x - last.x, q.y - last.y)
            guard d > 1e-6 else { continue }
            let n = max(Int(d / 0.1), 1)
            for k in 1...n { dense.append(CGPoint(x: last.x + (q.x - last.x) * CGFloat(k) / CGFloat(n), y: last.y + (q.y - last.y) * CGFloat(k) / CGFloat(n))) }
        }
        let n = dense.count
        var s = [CGFloat](repeating: 0, count: n), bend = [CGFloat](repeating: 0, count: n)
        for i in 1..<n { s[i] = s[i - 1] + hypot(dense[i].x - dense[i - 1].x, dense[i].y - dense[i - 1].y) }
        for i in 1..<(n - 1) {
            let u = Self.unit(dense[i], dense[i - 1]), v = Self.unit(dense[i + 1], dense[i])
            bend[i] = abs(atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y)) / max(s[i] - s[i - 1], 1e-6)
        }
        func boxed(_ v: [CGFloat], _ half: Int) -> [CGFloat] {
            var prefix = [CGFloat](repeating: 0, count: v.count + 1)
            for i in v.indices { prefix[i + 1] = prefix[i] + v[i] }
            return v.indices.map { i in let a = max(0, i - half), b = min(v.count, i + half + 1); return (prefix[b] - prefix[a]) / CGFloat(b - a) }
        }
        bend = boxed(bend, 5)
        var v = boxed(bend.map { min(speed, 0.35 * speed * pow(max($0, 1e-6), -1.0 / 3)) }, 20)
        for i in 0..<n { v[i] *= 0.4 + 0.6 * min(1, s[i] / 3, (s[n - 1] - s[i]) / 3) }
        var t = [Double](repeating: 0, count: n)
        for i in 1..<n { t[i] = t[i - 1] + Double((s[i] - s[i - 1]) / max((v[i] + v[i - 1]) / 2, 1)) }
        var points: [PKStrokePoint] = [], j = 0, k = 0, last = CGPoint(x: -1e9, y: -1e9)
        let phase = CGFloat(seed) * 1.7
        while true {
            let time = min(Double(k) / hz, t[n - 1])
            while j < n - 2, t[j + 1] < time { j += 1 }
            let f = CGFloat((time - t[j]) / max(t[j + 1] - t[j], 1e-9)), dir = Self.unit(dense[j + 1], dense[j])
            let fade = min(1, CGFloat(time) * 30, CGFloat(t[n - 1] - time) * 30)
            let wobble = 0.12 * fade * (sin(2 * .pi * 9 * CGFloat(time) + phase) + 0.5 * sin(2 * .pi * 5.3 * CGFloat(time) + 2 * phase)) / 1.5
            let noise = 0.03 * fade * sin(CGFloat(k) * 12.9898 + phase)
            let place = CGPoint(x: dense[j].x + (dense[j + 1].x - dense[j].x) * f - dir.y * wobble + noise,
                                y: dense[j].y + (dense[j + 1].y - dense[j].y) * f + dir.x * wobble - noise)
            let isLast = time >= t[n - 1]
            if points.isEmpty || isLast || hypot(place.x - last.x, place.y - last.y) >= merge {
                if isLast, merge > 0, points.count > 1, hypot(place.x - last.x, place.y - last.y) < merge { points.removeLast() }
                let force: CGFloat = pencil ? 1 + 0.3 * sin(CGFloat(time) * 7 + phase) : 0, width: CGFloat = pencil ? 1.9 + 0.9 * force : 3.2
                points.append(PKStrokePoint(location: place, timeOffset: time, size: CGSize(width: width, height: width), opacity: pencil ? 0.9 + 0.1 * force : 1, force: force,
                                            azimuth: pencil ? 2.3 + 0.2 * sin(CGFloat(time) * 3) : 0, altitude: pencil ? 0.95 + 0.05 * force : .pi / 2))
                last = place
            }
            if isLast { break }
            k += 1
        }
        return PKStroke(ink: PKInk(ink, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: date)), randomSeed: 77)
    }

    private func written(_ letter: Intended, _ hand: (name: String, hz: Double, merge: CGFloat, pencil: Bool), seed: Int, ink: PKInk.InkType = .pen) -> PKStroke {
        written(letter.line, hz: hand.hz, merge: hand.merge, pencil: hand.pencil, seed: seed, ink: ink)
    }

    // MARK: Measuring

    /// Where the curve PencilKit draws runs, on the page.
    private func curve(_ stroke: PKStroke, step: CGFloat = 0.05) -> [CGPoint] {
        let path = stroke.path
        guard path.count > 1 else { return path.map { $0.location.applying(stroke.transform) } }
        return stride(from: 0, through: CGFloat(path.count - 1), by: step).map { path.interpolatedLocation(at: $0).applying(stroke.transform) }
    }

    private func distance(_ p: CGPoint, to line: [CGPoint]) -> CGFloat {
        guard line.count > 1 else { return line.first.map { hypot(p.x - $0.x, p.y - $0.y) } ?? .infinity }
        var best = CGFloat.infinity
        for (a, b) in zip(line, line.dropFirst()) {
            let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
            let t = l < 1e-12 ? 0 : min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / l, 0), 1)
            best = min(best, hypot(p.x - a.x - t * dx, p.y - a.y - t * dy))
        }
        return best
    }

    /// How far the curve misses each corner the hand meant, on average.
    private func cut(_ letters: [Intended], _ hand: (name: String, hz: Double, merge: CGFloat, pencil: Bool), _ level: LineSmoothness) -> CGFloat {
        var cuts: [CGFloat] = []
        for (index, letter) in letters.enumerated() where !letter.corners.isEmpty {
            let drawn = written(letter, hand, seed: index + 1), line = curve(LineSmoothing.reshaped(drawn, level) ?? drawn)
            cuts += letter.corners.map { distance($0, to: line) }
        }
        return cuts.reduce(0, +) / CGFloat(max(cuts.count, 1))
    }

    private func mean(_ values: [CGFloat]) -> CGFloat { values.reduce(0, +) / CGFloat(max(values.count, 1)) }

    // MARK: Tests

    func testOnlyThePenAndFinelinerAreRoundedAndTheFountainPenOnlySharpened() {
        for level in LineSmoothness.allCases {
            XCTAssertEqual(LineSmoothing.applies(to: .pen, level), level != .standard)
            XCTAssertEqual(LineSmoothing.applies(to: .monoline, level), level != .standard)
            XCTAssertEqual(LineSmoothing.applies(to: .fountainPen, level), level == .sharper)
            for ink in [PKInk.InkType.pencil, .marker, .crayon, .watercolor] { XCTAssertFalse(LineSmoothing.applies(to: ink, level), "\(ink.rawValue) keeps its grain") }
        }
        let letter = letters(16, only: ["Z"])[0]
        for (ink, levels) in [(PKInk.InkType.pen, [LineSmoothness.sharper, .rounder, .roundest]), (.monoline, [.sharper, .rounder, .roundest]), (.fountainPen, [.sharper])] {
            let drawn = written(letter.line, hz: 120, merge: 2, ink: ink)
            XCTAssertNil(LineSmoothing.reshaped(drawn, .standard), "Standard is PencilKit's own line")
            for level in LineSmoothness.allCases { XCTAssertEqual(LineSmoothing.reshaped(drawn, level) != nil, levels.contains(level), "\(ink.rawValue) at \(level)") }
        }
        XCTAssertNil(LineSmoothing.reshaped(written(letter.line, hz: 240, pencil: true, ink: .pencil), .sharper))
    }

    func testSharperPutsCornersBackAtEveryDensity() {
        for height in [12, 16, 24] as [CGFloat] {
            let block = letters(height, only: ["M", "V", "Z", "W", "L"])
            var sharp: [CGFloat] = []
            for hand in Self.hands {
                let drawn = cut(block, hand, .standard), made = cut(block, hand, .sharper)
                XCTAssertLessThan(made, drawn * 0.5, "\(Int(height)) pt, \(hand.name): corners come back much nearer where the hand meant them")
                XCTAssertLessThan(made, 1, "\(Int(height)) pt, \(hand.name)")
                sharp.append(made)
            }
            XCTAssertLessThan(sharp.max()! - sharp.min()!, 1, "\(Int(height)) pt: about the same at 60, 120 and 240 Hz, \(sharp)")
        }
    }

    /// A corner the hand already rounded more than a level would is left as drawn, so Rounder shows most on crisp writing.
    func testRounderAndRoundestRoundCornersAlikeAtEveryDensityAndStandApart() {
        let block = letters(24, only: ["M", "V", "Z", "W", "L"])
        var rounder: [CGFloat] = [], roundest: [CGFloat] = []
        for hand in Self.hands {
            let drawn = cut(block, hand, .standard), round = cut(block, hand, .rounder), rounded = cut(block, hand, .roundest)
            XCTAssertGreaterThan(round, drawn - 0.05, "\(hand.name): Rounder never makes a corner sharper")
            if hand.pencil { XCTAssertGreaterThan(round, drawn + 0.5, "\(hand.name): Rounder rounds crisp corners") }
            XCTAssertGreaterThan(rounded, round + 0.4, "\(hand.name): Roundest is rounder than Rounder")
            rounder.append(round)
            roundest.append(rounded)
        }
        XCTAssertLessThan(rounder.max()! - rounder.min()!, 0.8, "Rounder is about the same at every density, \(rounder)")
        XCTAssertLessThan(roundest.max()! - roundest.min()!, 0.8, "Roundest is about the same at every density, \(roundest)")
    }

    /// Below 12 pt a finger leaves too few touches on an arch to tell it from a corner, so there only the Pencil is held to it.
    func testLoopsCurvesAndCuspsAreNotTakenForCornersAndLoopsKeepTheirSize() {
        for height in [10, 12, 16, 24] as [CGFloat] {
            for (index, letter) in letters(height, only: ["e", "l", "o", "a", "n", "u"]).enumerated() {
                for hand in Self.hands where hand.pencil || height >= 12 {
                    let drawn = written(letter, hand, seed: index + 1), line = LineSmoothing.Touches(drawn.path.map(\.location))
                    let found = LineSmoothing.corners(line, least: LineSmoothing.shape(.sharper)!.least, unit: 1).filter { !$0.cusp }
                    let stray = found.filter { corner in
                        let place = line.absolute(line.place(corner.centre))
                        return !letter.turnsBack.contains { hypot($0.x - place.x, $0.y - place.y) < 2 }
                    }
                    XCTAssertTrue(stray.isEmpty, "\(letter.name), \(Int(height)) pt, \(hand.name): no corner in a loop, bowl or arch, only where the hand turns back")
                    if ["e", "l", "o"].contains(letter.name) { XCTAssertNil(LineSmoothing.reshaped(drawn, .sharper), "\(letter.name): Sharper leaves a loop alone") }
                    guard let ring = letter.ring else { continue }
                    func radius(_ stroke: PKStroke) -> CGFloat {
                        mean(curve(stroke).filter { letter.name != "a" || $0.x < ring.centre.x + 0.7 * ring.radius }
                            .map { hypot($0.x - ring.centre.x, $0.y - ring.centre.y) }.filter { $0 > 0.5 * ring.radius && $0 < 1.5 * ring.radius })
                    }
                    for level in [LineSmoothness.sharper, .rounder, .roundest] {
                        let made = LineSmoothing.reshaped(drawn, level) ?? drawn
                        XCTAssertEqual(radius(made) / radius(drawn), 1, accuracy: 0.05, "\(letter.name), \(Int(height)) pt, \(hand.name), \(level): the loop keeps its size")
                    }
                }
            }
        }
    }

    /// A finger's touches can't hold a loop under about 1.3 pt round: PencilKit merges them into a spike, which is sharpened like any.
    func testATightLoopOnALineIsNoCorner() {
        for radius in [1, 1.5, 2, 2.9, 4] as [CGFloat] {
            let loop = (0...90).map { i -> CGPoint in
                let a = .pi / 2 - 2 * .pi * CGFloat(i) / 90
                return CGPoint(x: 100 + radius * cos(a), y: 100 + radius * sin(a))
            }
            for hand in Self.hands where hand.merge == 0 || 2 * .pi * radius > 4 * hand.merge {
                let drawn = written([CGPoint(x: 60, y: 100 + radius)] + loop + [CGPoint(x: 140, y: 100 + radius)], hz: hand.hz, merge: hand.merge, pencil: hand.pencil)
                let line = LineSmoothing.Touches(drawn.path.map(\.location))
                XCTAssertTrue(LineSmoothing.corners(line, least: .pi / 6, unit: 1).filter { !$0.cusp }.isEmpty, "a loop \(radius) pt round, \(hand.name)")
                XCTAssertNil(LineSmoothing.reshaped(drawn, .sharper), "a loop \(radius) pt round, \(hand.name)")
            }
        }
    }

    func testTheResultOnScreenIsTheSameAtEveryZoomAndUnderATransform() throws {
        let letter = letters(16, only: ["M"])[0], tremor = letters(16, only: ["e"])[0]
        for level in [LineSmoothness.sharper, .rounder, .roundest] {
            for source in [letter, tremor] {
                let screen = written(source.line, hz: 240, pencil: true)
                let plain = try XCTUnwrap(LineSmoothing.reshaped(screen, level, zoom: 1).map { curve($0) } ?? (level == .sharper && source.name == "e" ? curve(screen) : nil))
                for zoom in [0.5, 1.3, 2, 3] as [CGFloat] {
                    let points = screen.path.map { $0.moved(to: CGPoint(x: $0.location.x / zoom, y: $0.location.y / zoom)) }
                    let page = PKStroke(ink: screen.ink, path: PKStrokePath(controlPoints: points, creationDate: screen.path.creationDate))
                    let made = (LineSmoothing.reshaped(page, level, zoom: zoom) ?? page).path
                    let back = stride(from: 0, through: CGFloat(made.count - 1), by: 0.25).map { made.interpolatedLocation(at: $0) }.map { CGPoint(x: $0.x * zoom, y: $0.y * zoom) }
                    XCTAssertLessThan(back.map { distance($0, to: plain) }.max()!, 0.05, "\(source.name) at \(level), zoom \(zoom)")
                }
                for t in [CGAffineTransform(scaleX: 2, y: 2), CGAffineTransform(scaleX: 0.5, y: 0.5), CGAffineTransform(rotationAngle: .pi / 6).translatedBy(x: 40, y: -10)] {
                    let inverse = t.inverted()
                    let points = screen.path.map { $0.moved(to: $0.location.applying(inverse)) }
                    let held = PKStroke(ink: screen.ink, path: PKStrokePath(controlPoints: points, creationDate: screen.path.creationDate), transform: t)
                    let made = LineSmoothing.reshaped(held, level) ?? held
                    XCTAssertEqual(made.transform, t)
                    XCTAssertLessThan(curve(made, step: 0.25).map { distance($0, to: plain) }.max()!, 0.05, "\(source.name) at \(level) under \(t)")
                }
            }
        }
    }

    func testTheStrokeIsTheSameStrokeWithOnlyItsPathReplaced() throws {
        let letter = letters(16, only: ["W"])[0]
        for hand in Self.hands {
            var drawn = written(letter, hand, seed: 3)
            drawn.transform = CGAffineTransform(translationX: 4, y: -2)
            for level in [LineSmoothness.sharper, .rounder, .roundest] {
                let made = try XCTUnwrap(LineSmoothing.reshaped(drawn, level), "\(hand.name), \(level)")
                XCTAssertEqual(made.path.creationDate, drawn.path.creationDate)
                XCTAssertEqual(made.randomSeed, drawn.randomSeed)
                XCTAssertEqual(made.ink.inkType, drawn.ink.inkType)
                XCTAssertEqual(made.ink.color, drawn.ink.color)
                XCTAssertEqual(made.transform, drawn.transform)
                XCTAssertNil(made.mask)
                if #available(iOS 27.0, *) {
                    XCTAssertEqual(made.id, drawn.id, "the path is replaced in place")
                    XCTAssertEqual(made.renderGroupID, drawn.renderGroupID)
                }
            }
        }
    }

    func testEveryPointKeepsTheNibsValuesAndNewPointsTakePencilKitsOwn() throws {
        let letter = letters(16, only: ["Z"])[0], loop = letters(16, only: ["e"])[0]
        for source in [letter, loop] {
            let drawn = written(source.line, hz: 240, pencil: true), before = Array(drawn.path)
            for level in [LineSmoothness.sharper, .rounder, .roundest] {
                guard let made = LineSmoothing.reshaped(drawn, level) else { continue }
                for point in made.path {
                    if let was = before.first(where: { $0.timeOffset == point.timeOffset }) {
                        XCTAssertEqual(point.size.width, was.size.width, accuracy: 0.0001)
                        XCTAssertEqual(point.size.height, was.size.height, accuracy: was.size.width * 0.001)
                        XCTAssertEqual(point.opacity, was.opacity, accuracy: 0.0001)
                        XCTAssertEqual(point.force, was.force, accuracy: 0.0001)
                        XCTAssertEqual(point.azimuth, was.azimuth, accuracy: 0.0001)
                        XCTAssertEqual(point.altitude, was.altitude, accuracy: 0.0001)
                    } else {
                        let next = try XCTUnwrap(before.firstIndex { $0.timeOffset > point.timeOffset }), around = before[max(next - 3, 0)..<min(next + 2, before.count)]
                        for (value, key) in [(point.size.width, \PKStrokePoint.size.width), (point.opacity, \.opacity), (point.force, \.force), (point.azimuth, \.azimuth), (point.altitude, \.altitude)] {
                            let values = around.map { $0[keyPath: key] }
                            XCTAssertTrue(value >= values.min()! - 0.001 && value <= values.max()! + 0.001, "\(source.name) at \(level): a new point's values are its neighbours' blended")
                        }
                    }
                }
            }
        }
    }

    func testTimeRunsOnAndBothEndsStayWhereTheyWere() {
        for (index, letter) in letters(16).enumerated() {
            for hand in Self.hands {
                let drawn = written(letter, hand, seed: index + 1)
                for level in [LineSmoothness.sharper, .rounder, .roundest] {
                    guard let made = LineSmoothing.reshaped(drawn, level) else { continue }
                    let times = made.path.map(\.timeOffset), name = "\(letter.name), \(hand.name), \(level)"
                    XCTAssertTrue(zip(times, times.dropFirst()).allSatisfy { $1 >= $0 }, "\(name): time never runs back")
                    XCTAssertEqual(times.last, drawn.path.last?.timeOffset, "\(name): the stroke takes as long")
                    XCTAssertEqual(made.path.first?.location, drawn.path.first?.location, name)
                    XCTAssertEqual(made.path.last?.location, drawn.path.last?.location, name)
                    let a = curve(drawn), b = curve(made)
                    XCTAssertLessThan(hypot(a[0].x - b[0].x, a[0].y - b[0].y), 0.001, name)
                    XCTAssertLessThan(hypot(a[a.count - 1].x - b[b.count - 1].x, a[a.count - 1].y - b[b.count - 1].y), 0.001, name)
                }
            }
        }
    }

    func testStrokesItCannotOrNeedNotChangeComeBackAsNil() {
        let letter = letters(16, only: ["Z"])[0], drawn = written(letter.line, hz: 120, merge: 2)
        for level in LineSmoothness.allCases {
            XCTAssertNil(LineSmoothing.reshaped(PKStroke(ink: drawn.ink, path: drawn.path, transform: .identity, mask: UIBezierPath(rect: CGRect(x: 0, y: 0, width: 500, height: 500))), level),
                         "\(level): a partly erased stroke is left alone")
            for count in 1...3 {
                let short = PKStroke(ink: drawn.ink, path: PKStrokePath(controlPoints: Array(drawn.path.prefix(count)), creationDate: drawn.path.creationDate))
                XCTAssertNil(LineSmoothing.reshaped(short, level), "\(level): \(count) points")
            }
        }
        let straight = written([CGPoint(x: 10, y: 10), CGPoint(x: 120, y: 40)], hz: 240, pencil: true)
        XCTAssertNil(LineSmoothing.reshaped(straight, .sharper), "a line with no corner is not sharpened")
        let even = PKStroke(ink: drawn.ink, path: PKStrokePath(controlPoints: (0...40).map { i in
            PKStrokePoint(location: CGPoint(x: 10 + 2 * CGFloat(i), y: 30), timeOffset: Double(i) / 60, size: CGSize(width: 3.2, height: 3.2), opacity: 1, force: 0, azimuth: 0, altitude: .pi / 2)
        }, creationDate: drawn.path.creationDate))
        for level in [LineSmoothness.sharper, .rounder, .roundest] { XCTAssertNil(LineSmoothing.reshaped(even, level), "\(level): an even straight line stays as it is") }
        let sharpened = LineSmoothing.reshaped(drawn, .sharper)
        XCTAssertNotNil(sharpened)
        if let sharpened { XCTAssertNil(LineSmoothing.reshaped(sharpened, .sharper), "a sharpened stroke has nothing left to sharpen") }
    }

    func testOddStrokesNeitherTrapNorGiveNaN() {
        func point(_ x: CGFloat, _ y: CGFloat, _ t: Double) -> PKStrokePoint {
            PKStrokePoint(location: CGPoint(x: x, y: y), timeOffset: t, size: CGSize(width: 3.2, height: 3.2), opacity: 1, force: 0, azimuth: 0, altitude: .pi / 2)
        }
        let date = Date(timeIntervalSince1970: 1_790_000_000)
        var odd: [(String, [PKStrokePoint])] = [
            ("coincident", (0..<12).map { point(50, 50, Double($0) / 60) }),
            ("a tap", [point(50, 50, 0)]),
            ("a tap held", (0..<6).map { point(50 + CGFloat($0 % 2) * 0.01, 50, Double($0) / 60) }),
            ("straight", (0...30).map { point(10 + 3 * CGFloat($0), 20, Double($0) / 60) }),
            ("back and forth", (0...40).map { point(10 + 20 * CGFloat($0 % 2), 20 + 0.2 * CGFloat($0), Double($0) / 60) }),
            ("repeated points", (0...30).flatMap { i in Array(repeating: point(10 + 2 * CGFloat(i / 3), 10 + 2 * CGFloat(i % 7), Double(i) / 60), count: 3) }),
        ]
        let block = letters(16, at: CGPoint(x: 20_000, y: 20_000), only: ["M", "e", "a"])
        odd += block.map { ("\($0.name) on a whiteboard", Array(written($0.line, hz: 240, pencil: true).path)) }
        for (name, points) in odd {
            let stroke = PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: date))
            for level in LineSmoothness.allCases {
                for zoom in [0.25, 1, 3] as [CGFloat] {
                    let once = LineSmoothing.reshaped(stroke, level, zoom: zoom) ?? stroke, twice = LineSmoothing.reshaped(once, level, zoom: zoom) ?? once
                    for made in [once, twice] {
                        XCTAssertTrue(made.path.allSatisfy { $0.location.x.isFinite && $0.location.y.isFinite && $0.timeOffset.isFinite }, "\(name), \(level), zoom \(zoom)")
                    }
                }
            }
        }
    }

    func testAWhiteboardsFarCoordinatesGiveTheSameShape() throws {
        let near = letters(16, only: ["M", "e"]), far = letters(16, at: CGPoint(x: 20_020, y: 19_980), only: ["M", "e"])
        for (a, b) in zip(near, far) {
            let drawnNear = written(a.line, hz: 240, pencil: true), drawnFar = written(b.line, hz: 240, pencil: true)
            for level in [LineSmoothness.sharper, .roundest] {
                let madeNear = LineSmoothing.reshaped(drawnNear, level) ?? drawnNear, madeFar = LineSmoothing.reshaped(drawnFar, level) ?? drawnFar
                let shifted = curve(madeFar).map { CGPoint(x: $0.x - 20_000, y: $0.y - 19_960) }
                XCTAssertLessThan(curve(madeNear).map { distance($0, to: shifted) }.max()!, 0.02, "\(a.name) at \(level)")
            }
        }
    }

    func testTheWorkGrowsInStepWithTheStroke() {
        let block = letters(16, only: ["M", "V", "Z", "W", "e", "a", "n"])
        let line = block.flatMap(\.line)
        func stroke(_ copies: Int) -> PKStroke {
            written((0..<copies).flatMap { c in line.map { CGPoint(x: $0.x + CGFloat(c) * 130, y: $0.y) } }, hz: 240, pencil: true, speed: 400)
        }
        /// The thread's own time, which leaves out whatever else the machine is doing.
        func time(_ stroke: PKStroke, _ level: LineSmoothness) -> Double {
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            _ = LineSmoothing.reshaped(stroke, level)
            return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start)
        }
        let small = stroke(1), large = stroke(4)
        for level in [LineSmoothness.sharper, .roundest] {
            // One right after the other, so a spell in which the machine is slow counts for both.
            let ratio = (0..<9).map { _ in time(large, level) / time(small, level) }.sorted()[4]
            XCTAssertLessThan(ratio, 9, "\(level): \(large.path.count) points against \(small.path.count) take \(ratio) times as long")
        }
    }
}

private extension PKStrokePoint {
    func moved(to place: CGPoint) -> PKStrokePoint {
        PKStrokePoint(location: place, timeOffset: timeOffset, size: size, opacity: opacity, force: force, azimuth: azimuth, altitude: altitude)
    }
}
