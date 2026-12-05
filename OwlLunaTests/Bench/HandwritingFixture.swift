import UIKit
import CoreText
import PencilKit
@testable import OwlLuna

/// Synthetic handwriting: iOS handwriting faces thinned to centre lines and written as pen strokes with a seeded wobble.
enum HandwritingFixture {
    enum Style: String, CaseIterable { case print, cursive }

    struct Face {
        let name: String
        let postScript: String
        let style: Style
        let size: CGFloat
        let lineHeight: CGFloat
    }

    static let faces = [
        Face(name: "Bradley Hand", postScript: "BradleyHandITCTT-Bold", style: .print, size: 22, lineHeight: 40),
        Face(name: "Noteworthy", postScript: "Noteworthy-Light", style: .print, size: 22, lineHeight: 40),
        Face(name: "Snell Roundhand", postScript: "SnellRoundhand", style: .cursive, size: 26, lineHeight: 46),
        Face(name: "Zapfino", postScript: "Zapfino", style: .cursive, size: 15, lineHeight: 46),
    ]

    struct Page {
        let language: String
        let number: Int
        let lines: [String]
        let terms: [String]
        var transcript: String { lines.joined(separator: "\n") }
        var label: String { "\(language) page \(number)" }
    }

    static let languages = ["en", "de", "fr", "es"]

    static let pages = [
        Page(language: "en", number: 1, lines: ["Photosynthesis turns light into sugar.", "Chlorophyll absorbs red and blue light.",
                                                "Oxygen leaves through small pores.", "Review chapter four before Friday."],
             terms: ["chlorophyll", "pores", "\"red and blue\""]),
        Page(language: "en", number: 2, lines: ["The steam engine changed how factories worked.", "Coal mines grew quickly in the north.",
                                                "Children often worked long shifts.", "Essay draft due next Tuesday."],
             terms: ["factories", "coal", "\"long shifts\""]),
        Page(language: "en", number: 3, lines: ["Newton's second law links force and mass.", "Acceleration doubles when force doubles.",
                                                "Friction slows the wooden block.", "Bring a calculator to the lab."],
             terms: ["friction", "calculator", "\"second law\""]),
        Page(language: "de", number: 1, lines: ["Die Zelle ist die kleinste Einheit des Lebens.", "Mitochondrien liefern Energie.",
                                                "Der Zellkern enthält die Erbinformation.", "Hausaufgabe bis Donnerstag abgeben."],
             terms: ["Mitochondrien", "Zellkern", "\"kleinste Einheit\""]),
        Page(language: "de", number: 2, lines: ["Goethe schrieb den Faust in zwei Teilen.", "Gretchen zweifelt an seinem Glauben.",
                                                "Die Sprache ist reich an Bildern.", "Zitate für den Aufsatz sammeln."],
             terms: ["Gretchen", "Aufsatz", "\"zwei Teilen\""]),
        Page(language: "de", number: 3, lines: ["Die Brücke über den Fluss ist zwölf Meter lang.", "Wir berechnen die größte Belastung.",
                                                "Stahl dehnt sich bei Wärme aus.", "Skizze bis Montag fertig machen."],
             terms: ["Brücke", "Belastung", "\"zwölf Meter\""]),
        Page(language: "fr", number: 1, lines: ["Le marché de la ville ouvre à sept heures.", "Les fraises coûtent trois euros le kilo.",
                                                "Le boulanger vend aussi des crêpes.", "Acheter du fromage pour samedi."],
             terms: ["fraises", "boulanger", "\"sept heures\""]),
        Page(language: "fr", number: 2, lines: ["Victor Hugo a écrit Les Misérables.", "Jean Valjean vole un morceau de pain.",
                                                "La police le poursuit pendant des années.", "Lire la deuxième partie avant mercredi."],
             terms: ["Valjean", "poursuit", "\"morceau de pain\""]),
        Page(language: "fr", number: 3, lines: ["Une réaction chimique libère de la chaleur.", "Le magnésium brûle avec une flamme blanche.",
                                                "Il faut porter des lunettes de protection.", "Noter la température chaque minute."],
             terms: ["magnésium", "lunettes", "\"flamme blanche\""]),
        Page(language: "es", number: 1, lines: ["El río Amazonas cruza varios países.", "La selva guarda muchas especies raras.",
                                                "Los árboles producen lluvia y sombra.", "Estudiar el mapa para el examen."],
             terms: ["Amazonas", "selva", "\"árboles producen\""]),
        Page(language: "es", number: 2, lines: ["Cervantes escribió Don Quijote en dos partes.", "Sancho Panza acompaña al caballero.",
                                                "Los molinos parecen gigantes enormes.", "Traer el libro el lunes por la mañana."],
             terms: ["Sancho", "molinos", "\"dos partes\""]),
        Page(language: "es", number: 3, lines: ["La señal viaja por el cable de cobre.", "Medimos la corriente con un amperímetro.",
                                                "La resistencia aumenta con el calor.", "Entregar el informe antes del viernes."],
             terms: ["señal", "amperímetro", "\"informe antes\""]),
    ]

    /// The page's words as strokes on a Letter page, the same for the same seed.
    static func strokes(_ page: Page, face: Face, seed: UInt64, pageSize: CGSize) throws -> [PKStroke] {
        guard let font = UIFont(name: face.postScript, size: face.size * renderScale) else { throw FixtureError.missingFont(face.name) }
        var rng = SplitMix64(state: seed)
        let left: CGFloat = 56, right = pageSize.width - 40, lineHeight = face.lineHeight
        var baseline: CGFloat = 96, strokes: [PKStroke] = []
        var written = Date(timeIntervalSince1970: 1_790_000_000)
        let lean = face.style == .print ? CGFloat.random(in: 0...0.08, using: &rng) : CGFloat.random(in: -0.04...0.04, using: &rng)
        for line in page.lines {
            let start = left + CGFloat.random(in: 0...10, using: &rng)
            let drift = CGFloat.random(in: -0.012...0.012, using: &rng)
            var x = start
            for word in line.split(separator: " ").map(String.init) {
                let glyphs = skeleton(of: word, font: font)
                let scale = CGFloat.random(in: 0.92...1.08, using: &rng)
                let width = glyphs.advance / renderScale * scale
                if x + width > right, x > start {
                    x = left + CGFloat.random(in: 0...10, using: &rng)
                    baseline += lineHeight
                }
                let slant = lean + CGFloat.random(in: -0.05...0.05, using: &rng)
                let lift = CGFloat.random(in: -1.6...1.6, using: &rng)
                let wobble = (CGFloat.random(in: 0.2...0.5, using: &rng), CGFloat.random(in: 0...(2 * .pi), using: &rng),
                              CGFloat.random(in: 0.2...0.5, using: &rng), CGFloat.random(in: 0...(2 * .pi), using: &rng))
                for path in glyphs.paths {
                    let points = path.enumerated().map { index, pixel -> PKStrokePoint in
                        let along = pixel.x / renderScale * scale, up = pixel.y / renderScale * scale
                        var spot = CGPoint(x: x + along + slant * up, y: baseline + lift - up + (x + along - start) * drift)
                        spot.x += wobble.0 * sin(spot.x / 23 + wobble.1)
                        spot.y += wobble.2 * sin(spot.x / 31 + wobble.3)
                        return PKStrokePoint(location: spot, timeOffset: Double(index) * 0.008, size: CGSize(width: penSize, height: penSize),
                                             opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
                    }
                    strokes.append(PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: written)))
                    written.addTimeInterval(0.25)
                }
                x += width + face.lineHeight * CGFloat.random(in: 0.15...0.25, using: &rng)
            }
            baseline += lineHeight
        }
        return strokes
    }

    enum FixtureError: Error { case missingFont(String) }

    private static let renderScale: CGFloat = 3
    private static let penSize: CGFloat = 2.6

    struct Glyphs {
        var paths: [[CGPoint]]
        var advance: CGFloat
    }

    /// A word's centre lines in pixels at `renderScale`, x from the pen's start and y up from the baseline.
    static func skeleton(of word: String, font: UIFont) -> Glyphs {
        let key = "\(font.fontName)|\(font.pointSize)|\(word)"
        if let known = cache[key] { return known }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [.font: font]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let advance = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        let pad = 4, width = Int(ink.width.rounded(.up)) + pad * 2, height = Int(ink.height.rounded(.up)) + pad * 2
        let origin = CGPoint(x: CGFloat(pad) - ink.minX, y: CGFloat(pad) - ink.minY)
        var grid = [UInt8](repeating: 0, count: width * height)
        grid.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.textPosition = origin
            CTLineDraw(line, context)
        }
        var on = grid.map { $0 < 128 ? UInt8(1) : 0 }
        thin(&on, width: width, height: height)
        let paths = trace(on, width: width, height: height).map { path -> [CGPoint] in
            let points = path.map { pixel -> CGPoint in
                let column = CGFloat(pixel % width), row = CGFloat(height - 1 - pixel / width)
                return CGPoint(x: column - origin.x, y: row - origin.y)
            }
            return smoothed(points)
        }
        let glyphs = Glyphs(paths: paths, advance: advance)
        cache[key] = glyphs
        return glyphs
    }

    nonisolated(unsafe) private static var cache: [String: Glyphs] = [:]

    /// Zhang and Suen's thinning, visiting only pixels still on.
    private static func thin(_ grid: inout [UInt8], width: Int, height: Int) {
        var live = grid.indices.filter { grid[$0] == 1 && $0 % width > 0 && $0 % width < width - 1 && $0 / width > 0 && $0 / width < height - 1 }
        grid.withUnsafeMutableBufferPointer { g in
            var changed = true
            while changed {
                changed = false
                for pass in 0..<2 {
                    var clear: [Int] = []
                    for i in live where g[i] == 1 {
                        let p2 = g[i - width], p3 = g[i - width + 1], p4 = g[i + 1], p5 = g[i + width + 1]
                        let p6 = g[i + width], p7 = g[i + width - 1], p8 = g[i - 1], p9 = g[i - width - 1]
                        let ring = [p2, p3, p4, p5, p6, p7, p8, p9, p2]
                        let count = Int(p2) + Int(p3) + Int(p4) + Int(p5) + Int(p6) + Int(p7) + Int(p8) + Int(p9)
                        guard count >= 2, count <= 6 else { continue }
                        var turns = 0
                        for k in 0..<8 where ring[k] == 0 && ring[k + 1] == 1 { turns += 1 }
                        guard turns == 1 else { continue }
                        if pass == 0 {
                            guard p2 * p4 * p6 == 0, p4 * p6 * p8 == 0 else { continue }
                        } else {
                            guard p2 * p4 * p8 == 0, p2 * p6 * p8 == 0 else { continue }
                        }
                        clear.append(i)
                    }
                    for i in clear { g[i] = 0 }
                    if !clear.isEmpty { changed = true }
                }
                live = live.filter { g[$0] == 1 }
            }
        }
    }

    /// The thinned pixels as runs between ends and forks. A diagonal step counts only where no square step joins the same two pixels.
    private static func trace(_ grid: [UInt8], width: Int, height: Int) -> [[Int]] {
        func neighbours(_ i: Int) -> [Int] {
            let x = i % width, y = i / width
            var out: [Int] = []
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] {
                let nx = x + dx, ny = y + dy
                if nx >= 0, nx < width, ny >= 0, ny < height, grid[ny * width + nx] == 1 { out.append(ny * width + nx) }
            }
            for (dx, dy) in [(1, -1), (1, 1), (-1, 1), (-1, -1)] {
                let nx = x + dx, ny = y + dy
                guard nx >= 0, nx < width, ny >= 0, ny < height, grid[ny * width + nx] == 1 else { continue }
                if grid[y * width + nx] == 0, grid[ny * width + x] == 0 { out.append(ny * width + nx) }
            }
            return out
        }
        let pixels = grid.indices.filter { grid[$0] == 1 }
        var links: [Int: [Int]] = [:]
        for i in pixels { links[i] = neighbours(i) }
        var used = Set<Int64>()
        func edge(_ a: Int, _ b: Int) -> Int64 { Int64(min(a, b)) << 32 | Int64(max(a, b)) }
        var paths: [[Int]] = []
        func walk(from start: Int, to next: Int) {
            var path = [start, next], previous = start, current = next
            used.insert(edge(start, next))
            while links[current]?.count == 2, let step = links[current]?.first(where: { $0 != previous && !used.contains(edge(current, $0)) }) {
                used.insert(edge(current, step))
                path.append(step)
                (previous, current) = (current, step)
            }
            paths.append(path)
        }
        for i in pixels where links[i]?.count != 2 {
            if links[i]?.isEmpty == true { paths.append([i]); continue }
            for next in links[i] ?? [] where !used.contains(edge(i, next)) { walk(from: i, to: next) }
        }
        for i in pixels {
            for next in links[i] ?? [] where !used.contains(edge(i, next)) { walk(from: i, to: next) }
        }
        return paths.filter { path in path.count > 2 || (links[path[0]]?.count ?? 0) < 3 || (links[path[path.count - 1]]?.count ?? 0) < 3 }
    }

    /// Every other pixel, averaged with its neighbours, so the pen doesn't follow the pixel stairs.
    private static func smoothed(_ points: [CGPoint]) -> [CGPoint] {
        guard points.count > 2 else { return points.count == 1 ? [points[0], CGPoint(x: points[0].x + 2, y: points[0].y + 1)] : points }
        let kept = stride(from: 0, to: points.count, by: 2).map { points[$0] } + (points.count.isMultiple(of: 2) ? [points[points.count - 1]] : [])
        guard kept.count > 2 else { return kept }
        return kept.indices.map { k in
            guard k > 0, k < kept.count - 1 else { return kept[k] }
            return CGPoint(x: (kept[k - 1].x + 2 * kept[k].x + kept[k + 1].x) / 4, y: (kept[k - 1].y + 2 * kept[k].y + kept[k + 1].y) / 4)
        }
    }
}

/// Word accuracy and character error rate against a transcript, after folding case and punctuation. Accents are kept.
enum TranscriptScore {
    static func words(_ text: String) -> [String] {
        let folded = text.lowercased().unicodeScalars.map { CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0) ? Character($0) : " " }
        return String(folded).split(separator: " ").map(String.init)
    }

    /// The share of transcript words read exactly, in order: the matches on the cheapest word-by-word alignment.
    static func wordAccuracy(read: String, transcript: String) -> Double {
        let truth = words(transcript), seen = words(read)
        guard !truth.isEmpty else { return 0 }
        return Double(alignedMatches(truth, seen)) / Double(truth.count)
    }

    /// Edits needed to turn what was read into the transcript, per transcript character, both folded to words and single spaces.
    static func characterErrorRate(read: String, transcript: String) -> Double {
        let truth = Array(words(transcript).joined(separator: " ")), seen = Array(words(read).joined(separator: " "))
        guard !truth.isEmpty else { return 0 }
        return Double(distance(truth, seen)) / Double(truth.count)
    }

    static func distance<T: Equatable>(_ a: [T], _ b: [T]) -> Int {
        guard !a.isEmpty, !b.isEmpty else { return max(a.count, b.count) }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var next = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                next[j] = min(row[j] + 1, next[j - 1] + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            row = next
        }
        return row[b.count]
    }

    private static func alignedMatches(_ a: [String], _ b: [String]) -> Int {
        guard !b.isEmpty else { return 0 }
        var cost = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        var hits = cost
        for i in 0...a.count { cost[i][0] = i }
        for j in 0...b.count { cost[0][j] = j }
        for i in 1...a.count {
            for j in 1...b.count {
                let same = a[i - 1] == b[j - 1]
                let options = [(cost[i - 1][j - 1] + (same ? 0 : 1), hits[i - 1][j - 1] + (same ? 1 : 0)),
                               (cost[i - 1][j] + 1, hits[i - 1][j]), (cost[i][j - 1] + 1, hits[i][j - 1])]
                let best = options.min { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 > $1.1 }!
                (cost[i][j], hits[i][j]) = best
            }
        }
        return hits[a.count][b.count]
    }
}
