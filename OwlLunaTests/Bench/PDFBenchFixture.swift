import UIKit
import PDFKit
import PencilKit
@testable import OwlLuna

/// How a fixture page is laid out: its media box, its /Rotate and the size a viewer shows it at.
struct PDFBenchPage: Equatable {
    enum Kind: String { case portrait, landscape, rotated90, rotated180, rotated270 }

    let number: Int
    let kind: Kind

    var rotation: Int {
        switch kind {
        case .rotated90: 90
        case .rotated180: 180
        case .rotated270: 270
        default: 0
        }
    }

    var mediaSize: CGSize { kind == .landscape ? CGSize(width: 792, height: 612) : CGSize(width: 612, height: 792) }

    var displaySize: CGSize {
        let media = mediaSize
        return rotation == 90 || rotation == 270 ? CGSize(width: media.height, height: media.width) : media
    }

    var isLandscape: Bool { displaySize.width > displaySize.height }

    static func layout(_ number: Int) -> PDFBenchPage {
        let kind: Kind
        if number % 29 == 5 { kind = .landscape }
        else if number % 31 == 10 { kind = .rotated90 }
        else if number % 37 == 16 { kind = .rotated270 }
        else if number % 41 == 21 { kind = .rotated180 }
        else { kind = .portrait }
        return PDFBenchPage(number: number, kind: kind)
    }
}

/// What a reader found on one rendered page.
struct PDFBenchRead {
    var size: CGSize
    var number: Int?
    var magenta: CGRect?
    var blue: CGRect?
    var text: String?
}

enum PDFBenchFixture {
    enum Kind: String {
        case text, scan

        var pageCount: Int { self == .text ? 200 : 60 }
        var title: String { self == .text ? "Bench Text Heavy" : "Bench Image Heavy Scan" }
    }

    static let markCells = 14
    static let markOrigin = CGPoint(x: 20, y: 20)
    static let markCell: CGFloat = 10

    // MARK: Annotations

    static let magenta = UIColor(red: 1, green: 0, blue: 1, alpha: 1)
    static let blue = UIColor(red: 0, green: 0.35, blue: 1, alpha: 1)

    /// Two bars a page: a magenta one along the top right and a blue one down the left, so a turned or mirrored page puts them elsewhere.
    static func annotationStrokes(for size: CGSize) -> [PKStroke] {
        [bar(from: CGPoint(x: size.width * 0.55, y: size.height * 0.15), to: CGPoint(x: size.width * 0.85, y: size.height * 0.15), color: magenta),
         bar(from: CGPoint(x: size.width * 0.12, y: size.height * 0.60), to: CGPoint(x: size.width * 0.12, y: size.height * 0.90), color: blue)]
    }

    static func expectedBoxes(for size: CGSize) -> (magenta: CGRect, blue: CGRect) {
        (CGRect(x: size.width * 0.55, y: size.height * 0.15, width: size.width * 0.30, height: 0).insetBy(dx: -3, dy: -3),
         CGRect(x: size.width * 0.12, y: size.height * 0.60, width: 0, height: size.height * 0.30).insetBy(dx: -3, dy: -3))
    }

    private static func bar(from start: CGPoint, to end: CGPoint, color: UIColor) -> PKStroke {
        let points = (0..<12).map { index -> PKStrokePoint in
            let t = CGFloat(index) / 11
            return PKStrokePoint(location: CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t),
                                 timeOffset: TimeInterval(t) * 0.3, size: CGSize(width: 8, height: 8), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.pen, color: color), path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 1_790_000_000)))
    }

    struct Verdict {
        var order: Bool
        var orientation: Bool
        var ink: Bool
        var inkWhy = ""
    }

    /// Whether a page read back is the page `number`, shown the way it should be, with its ink where it was drawn and none where it wasn't.
    static func judge(_ read: PDFBenchRead, number: Int, annotated: Bool) -> Verdict {
        let expected = PDFBenchPage.layout(number)
        var verdict = Verdict(order: read.number == number,
                              orientation: read.number != nil && abs(read.size.width - expected.displaySize.width) < 1 && abs(read.size.height - expected.displaySize.height) < 1,
                              ink: true)
        if annotated {
            let boxes = expectedBoxes(for: expected.displaySize)
            for (name, found, want) in [("magenta", read.magenta, boxes.magenta), ("blue", read.blue, boxes.blue)] {
                guard let found else { verdict.ink = false; verdict.inkWhy += " no \(name) bar;"; continue }
                let off = max(abs(found.minX - want.minX), abs(found.minY - want.minY), abs(found.maxX - want.maxX), abs(found.maxY - want.maxY))
                if off > 6 { verdict.ink = false; verdict.inkWhy += " \(name) bar \(Int(off)) pt from its place;" }
            }
        } else if read.magenta != nil || read.blue != nil {
            verdict.ink = false
            verdict.inkWhy = " ink on a page that had none;"
        }
        return verdict
    }

    // MARK: Page mark

    /// A white plate with a black cell at each end and the page number between them in binary, black for 1, at the top left of the page as it is shown.
    static func drawMark(number: Int, in ctx: CGContext) {
        let plate = CGRect(x: markOrigin.x - 4, y: markOrigin.y - 4, width: CGFloat(markCells) * markCell + 8, height: markCell + 8)
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.fill(plate)
        ctx.setFillColor(UIColor.black.cgColor)
        for cell in 0..<markCells {
            let black = cell == 0 || cell == markCells - 1 || (number >> (markCells - 2 - cell)) & 1 == 1
            if black { ctx.fill(CGRect(x: markOrigin.x + CGFloat(cell) * markCell, y: markOrigin.y, width: markCell, height: markCell)) }
        }
    }

    static func drawLabel(number: Int, in ctx: CGContext) {
        UIGraphicsPushContext(ctx)
        defer { UIGraphicsPopContext() }
        (label(number) as NSString).draw(at: CGPoint(x: 36, y: 42), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 18), .foregroundColor: UIColor.black])
    }

    static func label(_ number: Int) -> String { String(format: "PAGE %03d", number) }

    /// The number a page shows, read from a bitmap whose pixels are points; nil when the frame cells aren't where they should be.
    static func decodeMark(_ pixels: [UInt8], width: Int, height: Int) -> Int? {
        func isBlack(_ cell: Int) -> Bool {
            let x = Int(markOrigin.x + CGFloat(cell) * markCell + markCell / 2), y = Int(markOrigin.y + markCell / 2)
            guard x < width, y < height else { return false }
            let offset = (y * width + x) * 4
            return Int(pixels[offset]) + Int(pixels[offset + 1]) + Int(pixels[offset + 2]) < 240
        }
        guard isBlack(0), isBlack(markCells - 1) else { return nil }
        var number = 0
        for cell in 1..<(markCells - 1) { number = number << 1 | (isBlack(cell) ? 1 : 0) }
        return number
    }

    /// Where the bars of `color` are on a bitmap whose pixels are points, ignoring a few stray pixels.
    static func inkBox(_ pixels: [UInt8], width: Int, height: Int, matching: (Int, Int, Int) -> Bool) -> CGRect? {
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1, count = 0
        pixels.withUnsafeBufferPointer { buffer in
            for y in 0..<height {
                var offset = y * width * 4
                for x in 0..<width {
                    if matching(Int(buffer[offset]), Int(buffer[offset + 1]), Int(buffer[offset + 2])) {
                        count += 1
                        if x < minX { minX = x }
                        if x > maxX { maxX = x }
                        if y < minY { minY = y }
                        if y > maxY { maxY = y }
                    }
                    offset += 4
                }
            }
        }
        guard count >= 40 else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    static func isMagenta(_ r: Int, _ g: Int, _ b: Int) -> Bool { r > 190 && g < 110 && b > 190 }
    static func isBlue(_ r: Int, _ g: Int, _ b: Int) -> Bool { r < 80 && g > 60 && g < 160 && b > 200 }

    // MARK: Fixtures

    /// Maps the picture of a page, drawn upright at its displayed size, into its media box as /Rotate will turn it back.
    private static func uprightTransform(_ page: PDFBenchPage) -> CGAffineTransform {
        let media = page.mediaSize
        switch page.rotation {
        case 90: return CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: media.height)
        case 180: return CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: media.width, ty: media.height)
        case 270: return CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: media.width, ty: 0)
        default: return .identity
        }
    }

    private static let words = ["the", "of", "and", "cell", "energy", "membrane", "protein", "which", "that", "with", "from", "this", "each", "into", "between",
        "during", "process", "enzyme", "reaction", "molecule", "structure", "function", "system", "organ", "tissue", "growth", "nucleus", "chromosome",
        "sequence", "pathway", "signal", "receptor", "gradient", "transport", "synthesis", "oxygen", "carbon", "water", "light", "stage", "phase",
        "result", "model", "measure", "rate", "level", "change", "figure", "table", "chapter", "section", "example", "problem", "answer", "review",
        "when", "then", "also", "more", "less", "than", "because", "however", "therefore", "although", "while", "after", "before", "under", "over"]

    private static func paragraph(characters: Int, rng: inout SplitMix64) -> String {
        var text = ""
        var sentence = 0
        while text.count < characters {
            let word = words[Int(rng.next() % UInt64(words.count))]
            text += (sentence == 0 ? word.capitalized : word)
            sentence += 1
            if sentence > 8 && rng.next() % 5 == 0 { text += ". "; sentence = 0 } else { text += " " }
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    /// Pages of body text in system fonts, each with its number as a heading and the coded mark. PDFKit sets /Rotate afterwards.
    static func writeText(pages count: Int, to url: URL) throws {
        var rng = SplitMix64(state: 20_261_203)
        let plain = url.deletingLastPathComponent().appending(path: "plain-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: plain) }
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: "Bench text-heavy fixture"]
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792), format: format).writePDF(to: plain) { context in
            for number in 1...count {
                let page = PDFBenchPage.layout(number)
                autoreleasepool {
                    context.beginPage(withBounds: CGRect(origin: .zero, size: page.mediaSize), pageInfo: [:])
                    let ctx = context.cgContext
                    ctx.saveGState()
                    ctx.concatenate(uprightTransform(page))
                    let size = page.displaySize
                    drawLabel(number: number, in: ctx)
                    let style = NSMutableParagraphStyle()
                    style.lineBreakMode = .byWordWrapping
                    style.paragraphSpacing = 6
                    ctx.saveGState()
                    let body = CGRect(x: 54, y: 78, width: size.width - 108, height: size.height - 78 - 54)
                    ctx.clip(to: body)
                    UIGraphicsPushContext(ctx)
                    var y = body.minY
                    while y < body.maxY {
                        let font = rng.next() % 9 == 0 ? UIFont.italicSystemFont(ofSize: 10.5) : UIFont.systemFont(ofSize: 10.5)
                        let text = paragraph(characters: 380 + Int(rng.next() % 520), rng: &rng) as NSString
                        let box = text.boundingRect(with: CGSize(width: body.width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin,
                                                    attributes: [.font: font, .paragraphStyle: style], context: nil)
                        text.draw(in: CGRect(x: body.minX, y: y, width: body.width, height: ceil(box.height)),
                                  withAttributes: [.font: font, .paragraphStyle: style, .foregroundColor: UIColor(white: 0.1, alpha: 1)])
                        y += ceil(box.height) + 6
                    }
                    UIGraphicsPopContext()
                    ctx.restoreGState()
                    drawMark(number: number, in: ctx)
                    ctx.restoreGState()
                }
            }
        }
        guard let document = PDFDocument(url: plain) else { throw ImportError.invalidPDF }
        for number in 1...count {
            let page = PDFBenchPage.layout(number)
            if page.rotation != 0 { document.page(at: number - 1)?.rotation = page.rotation }
        }
        guard document.write(to: url) else { throw ImportError.unreadable }
    }

    private static func noiseTile(rng: inout SplitMix64) -> UIImage {
        let side = 256
        var pixels = [UInt8](repeating: 255, count: side * side * 4)
        for index in 0..<(side * side) {
            let value = UInt8(truncatingIfNeeded: 150 + Int(rng.next() % 106))
            pixels[index * 4] = value
            pixels[index * 4 + 1] = value
            pixels[index * 4 + 2] = value
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false,
                            intent: .defaultIntent)!
        return UIImage(cgImage: image)
    }

    /// A page of a scan as one JPEG at 150 pixels an inch: paper tone, uneven light, blotches of warm colour, grain, small print and the marks.
    private static func scanJPEG(_ page: PDFBenchPage, noise: UIImage, rng: inout SplitMix64) -> (data: Data, width: Int, height: Int) {
        let size = page.displaySize
        let k: CGFloat = 150.0 / 72.0
        let pixels = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: pixels, format: format).image { renderer in
            let ctx = renderer.cgContext
            ctx.setFillColor(UIColor(red: 0.93, green: 0.90, blue: 0.82, alpha: 1).cgColor)
            ctx.fill(CGRect(origin: .zero, size: pixels))
            for _ in 0..<26 {
                let hue = 0.04 + CGFloat(rng.next() % 100) / 100 * 0.10
                let color = UIColor(hue: hue, saturation: 0.25 + CGFloat(rng.next() % 40) / 100, brightness: 0.45 + CGFloat(rng.next() % 50) / 100, alpha: 0.10 + CGFloat(rng.next() % 12) / 100)
                let w = 200 + CGFloat(rng.next() % 700), h = 200 + CGFloat(rng.next() % 700)
                let box = CGRect(x: CGFloat(rng.next() % UInt64(pixels.width)) - w / 2, y: CGFloat(rng.next() % UInt64(pixels.height)) - h / 2, width: w, height: h)
                ctx.setFillColor(color.cgColor)
                ctx.fillEllipse(in: box)
            }
            let colors = [UIColor.clear.cgColor, UIColor(white: 0, alpha: 0.28).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.55, 1]) {
                ctx.drawRadialGradient(gradient, startCenter: CGPoint(x: pixels.width / 2, y: pixels.height / 2), startRadius: 0,
                                       endCenter: CGPoint(x: pixels.width / 2, y: pixels.height / 2), endRadius: hypot(pixels.width, pixels.height) / 2, options: .drawsAfterEndLocation)
            }
            ctx.saveGState()
            ctx.scaleBy(x: k, y: k)
            UIGraphicsPushContext(ctx)
            let font = UIFont.systemFont(ofSize: 10.5)
            var y: CGFloat = 78
            while y < size.height - 54 {
                let text = paragraph(characters: 300 + Int(rng.next() % 400), rng: &rng) as NSString
                let rect = CGRect(x: 54, y: y, width: size.width - 108, height: 120)
                text.draw(in: rect, withAttributes: [.font: font, .foregroundColor: UIColor(white: 0.18, alpha: 0.9)])
                y += 14 * CGFloat(2 + Int(rng.next() % 4)) + 6
            }
            UIGraphicsPopContext()
            drawLabel(number: page.number, in: ctx)
            ctx.restoreGState()
            // UIImage draws with its own blend and alpha, so the grain is laid over the print by passing them in.
            let offset = CGFloat(rng.next() % 256)
            var tileY = -offset
            while tileY < pixels.height {
                var tileX = -offset
                while tileX < pixels.width {
                    noise.draw(at: CGPoint(x: tileX, y: tileY), blendMode: .multiply, alpha: 0.35)
                    tileX += 256
                }
                tileY += 256
            }
            ctx.scaleBy(x: k, y: k)
            drawMark(number: page.number, in: ctx)
        }
        return (image.jpegData(compressionQuality: 0.55) ?? Data(), Int(pixels.width), Int(pixels.height))
    }

    /// A scan as a scanner writes it: a JPEG drawn over each page, with /Rotate set on the pages that came through sideways or upside down.
    static func writeScan(pages count: Int, to url: URL) throws {
        var rng = SplitMix64(state: 20_261_204)
        let noise = noiseTile(rng: &rng)
        var file = Data("%PDF-1.4\n".utf8)
        var offsets: [Int] = []
        func object(_ body: String, stream: Data? = nil) {
            offsets.append(file.count)
            file.append(Data("\(offsets.count) 0 obj\n\(body)".utf8))
            if let stream {
                file.append(Data("\nstream\n".utf8))
                file.append(stream)
                file.append(Data("\nendstream".utf8))
            }
            file.append(Data("\nendobj\n".utf8))
        }
        let kids = (0..<count).map { "\(3 + $0 * 3) 0 R" }.joined(separator: " ")
        object("<< /Type /Catalog /Pages 2 0 R >>")
        object("<< /Type /Pages /Kids [\(kids)] /Count \(count) >>")
        for number in 1...count {
            let page = PDFBenchPage.layout(number)
            let media = page.mediaSize
            let base = 3 + (number - 1) * 3
            let matrix: String
            switch page.rotation {
            case 90: matrix = "0 \(Int(media.height)) -\(Int(media.width)) 0 \(Int(media.width)) 0"
            case 180: matrix = "-\(Int(media.width)) 0 0 -\(Int(media.height)) \(Int(media.width)) \(Int(media.height))"
            case 270: matrix = "0 -\(Int(media.height)) \(Int(media.width)) 0 0 \(Int(media.height))"
            default: matrix = "\(Int(media.width)) 0 0 \(Int(media.height)) 0 0"
            }
            let content = Data("q \(matrix) cm /Im0 Do Q".utf8)
            autoreleasepool {
                let jpeg = scanJPEG(page, noise: noise, rng: &rng)
                object("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(Int(media.width)) \(Int(media.height))] /Rotate \(page.rotation) /Resources << /XObject << /Im0 \(base + 2) 0 R >> >> /Contents \(base + 1) 0 R >>")
                object("<< /Length \(content.count) >>", stream: content)
                object("<< /Type /XObject /Subtype /Image /Width \(jpeg.width) /Height \(jpeg.height) /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length \(jpeg.data.count) >>", stream: jpeg.data)
            }
        }
        let xref = file.count
        var table = "xref\n0 \(offsets.count + 1)\n0000000000 65535 f \n"
        for offset in offsets { table += String(format: "%010d 00000 n \n", offset) }
        table += "trailer\n<< /Size \(offsets.count + 1) /Root 1 0 R >>\nstartxref\n\(xref)\n%%EOF\n"
        file.append(Data(table.utf8))
        try file.write(to: url)
    }

    static func make(_ kind: Kind, in directory: URL) throws -> URL {
        let url = directory.appending(path: "\(kind.title).pdf")
        switch kind {
        case .text: try writeText(pages: kind.pageCount, to: url)
        case .scan: try writeScan(pages: kind.pageCount, to: url)
        }
        return url
    }
}

/// Reads a PDF back one page at a time with a reader of its own, drawing each page as a viewer would.
enum PDFBenchReader {
    enum Engine: String, CaseIterable { case cgpdf = "CGPDFDocument", pdfkit = "PDFKit" }

    static func count(_ engine: Engine, of url: URL) -> Int? {
        switch engine {
        case .cgpdf: CGPDFDocument(url as CFURL)?.numberOfPages
        case .pdfkit: PDFDocument(url: url)?.pageCount
        }
    }

    /// Calls `body` with the read of each page in turn, so only one page's bitmap is alive at a time.
    static func pages(_ engine: Engine, of url: URL, readsText: Bool = false, _ body: (Int, PDFBenchRead) -> Void) {
        switch engine {
        case .cgpdf:
            guard let document = CGPDFDocument(url as CFURL) else { return }
            for index in 1...max(document.numberOfPages, 1) {
                guard let page = document.page(at: index) else { continue }
                autoreleasepool { body(index - 1, read(page)) }
            }
        case .pdfkit:
            guard let document = PDFDocument(url: url) else { return }
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { continue }
                autoreleasepool { body(index, read(page, readsText: readsText)) }
            }
        }
    }

    private static func bitmap(_ size: CGSize, draw: (CGContext) -> Void) -> (pixels: [UInt8], width: Int, height: Int) {
        let width = max(Int(size.width.rounded()), 1), height = max(Int(size.height.rounded()), 1)
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            draw(ctx)
        }
        return (pixels, width, height)
    }

    private static func analyse(_ pixels: [UInt8], width: Int, height: Int, size: CGSize) -> PDFBenchRead {
        PDFBenchRead(size: size, number: PDFBenchFixture.decodeMark(pixels, width: width, height: height),
                     magenta: PDFBenchFixture.inkBox(pixels, width: width, height: height, matching: PDFBenchFixture.isMagenta),
                     blue: PDFBenchFixture.inkBox(pixels, width: width, height: height, matching: PDFBenchFixture.isBlue))
    }

    private static func read(_ page: CGPDFPage) -> PDFBenchRead {
        let box = page.getBoxRect(.cropBox)
        let turned = ((page.rotationAngle % 360) + 360) % 360
        let size = turned == 90 || turned == 270 ? CGSize(width: box.height, height: box.width) : box.size
        let drawn = bitmap(size) { ctx in
            ctx.concatenate(page.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: CGSize(width: ctx.width, height: ctx.height)), rotate: 0, preserveAspectRatio: true))
            ctx.drawPDFPage(page)
        }
        return analyse(drawn.pixels, width: drawn.width, height: drawn.height, size: size)
    }

    private static func read(_ page: PDFPage, readsText: Bool) -> PDFBenchRead {
        let box = page.bounds(for: .cropBox)
        let turned = ((page.rotation % 360) + 360) % 360
        let size = turned == 90 || turned == 270 ? CGSize(width: box.height, height: box.width) : box.size
        let drawn = bitmap(size) { ctx in
            if let picture = page.thumbnail(of: CGSize(width: ctx.width, height: ctx.height), for: .cropBox).cgImage {
                ctx.draw(picture, in: CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
            }
        }
        var result = analyse(drawn.pixels, width: drawn.width, height: drawn.height, size: size)
        if readsText { result.text = page.string }
        return result
    }
}
