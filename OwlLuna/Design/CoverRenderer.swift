import UIKit
import CryptoKit

struct CoverRequest: Sendable, Hashable {
    var notebookID: UUID
    var spec: CoverSpec
    var title: String
    var meta: String
    var width: CGFloat
    var scale: CGFloat
    var dark: Bool
    var highContrast: Bool
    var firstPage: URL?
    var firstPageKey: String?
    var firstPageIsPDF: Bool
    /// The cloths of the notebooks that show over the top of a folder's slipcase; nil for a notebook's own cover.
    var slipcase: [ClothColor]?

    var size: CGSize { CGSize(width: width, height: (width * 4 / 3).rounded()) }

    var key: String {
        let raw = [notebookID.uuidString, spec.styleRaw, spec.clothRaw, spec.inksRaw.joined(separator: "+"), "\(spec.seed)",
                   title, meta, "\(Int(width))@\(scale)", dark ? "d" : "l", highContrast ? "hc" : "", firstPageKey ?? "",
                   firstPageIsPDF ? "pdf" : "", "r\(CoverRenderer.version)"].joined(separator: "|")
            + (slipcase.map { "|case " + $0.map(\.rawValue).joined(separator: "+") } ?? "")
        return SHA256.hash(data: Data(raw.utf8)).prefix(12).hex
    }
}

/// Draws covers with Core Graphics. Pure and thread-safe: every cover is a function of its request.
enum CoverRenderer {
    static let version = 6

    /// How far the page block shows past the board on the fore-edge and the tail. Nothing below shelf sizes.
    static func pageBlockInsets(for size: CGSize) -> (right: CGFloat, bottom: CGFloat) {
        guard size.width >= 100 else { return (0, 0) }
        return ((size.width * 0.028).rounded(), (size.height * 0.016).rounded())
    }

    static func render(_ request: CoverRequest, firstPage: CGImage? = nil) -> UIImage {
        let size = request.size
        let format = UIGraphicsImageRendererFormat(scale: request.scale)
        format.preferredRange = .extended
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let ctx = context.cgContext
            if let cloths = request.slipcase { return drawSlipcase(request, cloths: cloths, in: ctx, size: size) }
            let bounds = CGRect(origin: .zero, size: size)
            let inset = pageBlockInsets(for: size)
            let isBound = inset.right > 0
            let board = CGRect(x: 0, y: 0, width: size.width - inset.right, height: size.height - inset.bottom)
            if isBound { drawPageBlock(request, in: ctx, bounds: bounds, board: board) }
            ctx.saveGState()
            ctx.addPath(coverPath(board).cgPath)
            ctx.clip()
            switch request.spec.style {
            case .cloth: drawCloth(request, in: ctx, bounds: board)
            case .print: drawPrint(request, in: ctx, bounds: board)
            case .firstPage: drawFirstPage(request, image: firstPage, in: ctx, bounds: board)
            }
            if isBound {
                if request.spec.style == .print { drawStaples(request, in: ctx, board: board) } else { drawHinge(request, in: ctx, board: board) }
                drawBoardEdge(request, in: ctx, board: board)
            }
            if request.dark, request.spec.style != .cloth { dim(ctx, board) }
            ctx.restoreGState()
        }
        return image.cgImage.map { UIImage(cgImage: $0.inEightBits, scale: request.scale, orientation: .up) } ?? image
    }

    /// Night desk: covers sit about 10% darker so they don't glow, while cloth labels stay light.
    private static func dim(_ ctx: CGContext, _ bounds: CGRect) {
        ctx.setFillColor(UIColor(white: 0, alpha: 0.1).cgColor)
        ctx.fill(bounds)
    }

    static func coverPath(_ bounds: CGRect) -> UIBezierPath {
        let spine = bounds.width * 0.013, edge = bounds.width * 0.035
        let path = UIBezierPath()
        path.move(to: CGPoint(x: spine, y: 0))
        path.addLine(to: CGPoint(x: bounds.maxX - edge, y: 0))
        path.addQuadCurve(to: CGPoint(x: bounds.maxX, y: edge), controlPoint: CGPoint(x: bounds.maxX, y: 0))
        path.addLine(to: CGPoint(x: bounds.maxX, y: bounds.maxY - edge))
        path.addQuadCurve(to: CGPoint(x: bounds.maxX - edge, y: bounds.maxY), controlPoint: CGPoint(x: bounds.maxX, y: bounds.maxY))
        path.addLine(to: CGPoint(x: spine, y: bounds.maxY))
        path.addQuadCurve(to: CGPoint(x: 0, y: bounds.maxY - spine), controlPoint: CGPoint(x: 0, y: bounds.maxY))
        path.addLine(to: CGPoint(x: 0, y: spine))
        path.addQuadCurve(to: CGPoint(x: spine, y: 0), controlPoint: .zero)
        path.close()
        return path
    }

    // MARK: Binding

    /// Cream leaves past the fore-edge and tail. Drawn in thin strips: Core Graphics' cost follows each shape's bounding box.
    private static func drawPageBlock(_ request: CoverRequest, in ctx: CGContext, bounds: CGRect, board: CGRect) {
        let spine = bounds.width * 0.013, edge = bounds.width * 0.035, corner = board.width * 0.035
        let (w, h) = (bounds.maxX, bounds.maxY)
        let foreEdge = CGMutablePath()
        foreEdge.move(to: CGPoint(x: board.maxX - corner, y: 0))
        foreEdge.addLine(to: CGPoint(x: w - edge, y: 0))
        foreEdge.addQuadCurve(to: CGPoint(x: w, y: edge), control: CGPoint(x: w, y: 0))
        foreEdge.addLine(to: CGPoint(x: w, y: h - edge))
        foreEdge.addQuadCurve(to: CGPoint(x: w - edge, y: h), control: CGPoint(x: w, y: h))
        foreEdge.addLine(to: CGPoint(x: board.maxX - corner, y: h))
        foreEdge.closeSubpath()
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: 0, y: board.maxY - corner))
        tail.addLine(to: CGPoint(x: 0, y: h - spine))
        tail.addQuadCurve(to: CGPoint(x: spine, y: h), control: CGPoint(x: 0, y: h))
        tail.addLine(to: CGPoint(x: board.maxX, y: h))
        tail.addLine(to: CGPoint(x: board.maxX, y: board.maxY - corner))
        tail.closeSubpath()
        ctx.setFillColor(UIColor(hex: request.dark ? 0xD9D1BF : 0xF7F1E3).cgColor)
        for path in [foreEdge, tail] {
            ctx.addPath(path)
            ctx.fillPath()
        }

        func clearance(_ distance: CGFloat, round radius: CGFloat) -> CGFloat {
            let t = 1 - (min(distance, radius) / radius).squareRoot()
            return radius * t * t + 0.5
        }
        let line = max(0.5, bounds.width * 0.003)
        var down: [CGRect] = [], across: [CGRect] = []
        let turns = CGMutablePath()
        for leaf in 1...3 {
            let t = CGFloat(leaf) / 4
            let turn = CGPoint(x: board.maxX + (w - board.maxX) * t, y: board.maxY + (h - board.maxY) * t)
            let top = clearance(w - turn.x, round: edge), left = clearance(h - turn.y, round: spine)
            down.append(CGRect(x: turn.x - line / 2, y: top, width: line, height: turn.y - corner - top))
            across.append(CGRect(x: left, y: turn.y - line / 2, width: turn.x - corner - left, height: line))
            turns.move(to: CGPoint(x: turn.x, y: turn.y - corner))
            turns.addArc(tangent1End: turn, tangent2End: CGPoint(x: 0, y: turn.y), radius: corner)
        }
        let leafColor = UIColor(hex: 0x1B2230, alpha: request.highContrast ? 0.35 : 0.12).cgColor
        ctx.setFillColor(leafColor)
        ctx.fill(down)
        ctx.fill(across)
        ctx.addPath(turns)
        ctx.setStrokeColor(leafColor)
        ctx.setLineWidth(line)
        ctx.strokePath()
    }

    /// A 1 px bevel round the board: lit along the head and spine, shaded along the fore-edge and tail.
    private static func drawBoardEdge(_ request: CoverRequest, in ctx: CGContext, board: CGRect) {
        let pixel = 1 / request.scale
        ctx.setFillColor(UIColor(white: 1, alpha: 0.18).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: board.width - pixel, height: pixel))
        ctx.fill(CGRect(x: 0, y: pixel, width: pixel, height: board.height - pixel * 2))
        ctx.setFillColor(UIColor(white: 0, alpha: 0.2).cgColor)
        ctx.fill(CGRect(x: board.maxX - pixel, y: 0, width: pixel, height: board.height))
        ctx.fill(CGRect(x: 0, y: board.maxY - pixel, width: board.width - pixel, height: pixel))
    }

    /// The groove where the board bends at the joint.
    private static func drawHinge(_ request: CoverRequest, in ctx: CGContext, board: CGRect) {
        let pixel = 1 / request.scale
        let x = (board.width * 0.11 * request.scale).rounded() / request.scale
        ctx.setFillColor(UIColor(white: 0, alpha: 0.22).cgColor)
        ctx.fill(CGRect(x: x, y: 0, width: pixel, height: board.height))
        ctx.setFillColor(UIColor(white: 1, alpha: 0.1).cgColor)
        ctx.fill(CGRect(x: x + pixel, y: 0, width: pixel, height: board.height))
    }

    /// Print covers are saddle-stitched: a fold at the spine edge and two staples through it.
    private static func drawStaples(_ request: CoverRequest, in ctx: CGContext, board: CGRect) {
        let pixel = 1 / request.scale
        let fold = (board.width * 0.08 * request.scale).rounded() / request.scale - pixel
        ctx.setFillColor(UIColor(white: 0, alpha: 0.18).cgColor)
        ctx.fill(CGRect(x: fold, y: 0, width: pixel, height: board.height))
        let size = CGSize(width: board.width * 0.012, height: board.height * 0.06)
        let staples = [0.28, 0.72].map {
            CGRect(x: board.width * 0.04 - size.width / 2, y: board.height * $0 - size.height / 2, width: size.width, height: size.height)
        }
        ctx.setFillColor(UIColor(hex: 0x8E8A80).cgColor)
        ctx.fill(staples)
        ctx.setFillColor(UIColor(hex: 0xB9B6AE).cgColor)
        ctx.fill(staples.map { $0.insetBy(dx: pixel, dy: pixel) })
    }

    // MARK: Cloth

    private static func drawCloth(_ request: CoverRequest, in ctx: CGContext, bounds: CGRect) {
        let w = bounds.width
        ctx.setFillColor(request.spec.cloth.uiColor.cgColor)
        ctx.fill(bounds)
        if !request.highContrast { drawWeave(in: ctx, bounds: bounds) }
        drawSpine(in: ctx, bounds: bounds, width: 0.08, color: UIColor(white: 0, alpha: 0.2), rounded: request.width >= 100 && !request.highContrast)
        if request.dark { dim(ctx, bounds) }
        drawLabel(request, in: ctx, width: w, at: CGPoint(x: w * 0.17, y: bounds.height * 0.17), labelWidth: w * (1 - 0.17 - 0.09))
    }

    /// The cream label pasted on cloth: a name, and a line of small capitals under it.
    private static func drawLabel(_ request: CoverRequest, in ctx: CGContext, width w: CGFloat, at origin: CGPoint, labelWidth: CGFloat) {
        let padding = w * 0.045
        let titleFont = OwlLunaFonts.coverLabel(size: w * 0.105) as UIFont
        let metaFont = smallCaps(size: w * 0.058, weight: .medium)
        let title = NSAttributedString(string: request.title, attributes: [
            .font: titleFont, .foregroundColor: UIColor(hex: 0x1B2230), .paragraphStyle: paragraph(lineHeight: 1.08),
        ])
        let meta = NSAttributedString(string: request.meta.uppercased(), attributes: [
            .font: metaFont, .kern: w * 0.004,
            .foregroundColor: UIColor(hex: 0x444A59),
        ])
        let textWidth = labelWidth - padding * 2
        let titleHeight = min(title.boundingRect(with: CGSize(width: textWidth, height: .greatestFiniteMagnitude),
                                                 options: [.usesLineFragmentOrigin], context: nil).height,
                              titleFont.lineHeight * 3.3)
        let metaHeight = request.meta.isEmpty ? 0 : metaFont.lineHeight
        let gap = request.meta.isEmpty ? 0 : w * 0.02
        let label = CGRect(origin: origin, size: CGSize(width: labelWidth, height: padding * 2 + titleHeight + gap + metaHeight))

        ctx.setFillColor(UIColor(hex: request.dark ? 0xE9E1CE : 0xF7F1E3).cgColor)
        ctx.fill(label)
        let rule = UIColor(hex: 0x1B2230, alpha: request.highContrast ? 0.55 : 0.3)
        ctx.setStrokeColor(rule.cgColor)
        ctx.setLineWidth(max(0.5, w * 0.005))
        ctx.stroke(label.insetBy(dx: w * 0.004, dy: w * 0.004))
        ctx.setStrokeColor(rule.withAlphaComponent(request.highContrast ? 0.45 : 0.18).cgColor)
        ctx.stroke(label.insetBy(dx: w * 0.02, dy: w * 0.02))

        UIGraphicsPushContext(ctx)
        title.draw(with: CGRect(x: label.minX + padding, y: label.minY + padding, width: textWidth, height: titleHeight),
                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        if metaHeight > 0 {
            meta.draw(with: CGRect(x: label.minX + padding, y: label.minY + padding + titleHeight + gap, width: textWidth, height: metaHeight),
                      options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        }
        UIGraphicsPopContext()
    }

    // MARK: Slipcase

    /// How far the notebooks in a slipcase stand over its top, and how round its corners are, as shares of its width.
    static let slipcaseRise: CGFloat = 0.13
    static let slipcaseCorner: CGFloat = 0.033

    /// A cloth case open at the top, with the heads of up to three notebooks showing over its edge.
    private static func drawSlipcase(_ request: CoverRequest, cloths: [ClothColor], in ctx: CGContext, size: CGSize) {
        let w = size.width, rise = (w * slipcaseRise).rounded(), pixel = 1 / request.scale
        let box = CGRect(x: 0, y: 0, width: w, height: size.height - rise)
        ctx.translateBy(x: 0, y: rise)

        let heads = Array(cloths.prefix(3)), heights: [CGFloat] = [[0.1], [0.12, 0.088], [0.1, 0.13, 0.078]][max(heads.count - 1, 0)]
        let side = w * 0.054, gap = w * 0.022, headWidth = (w - side * 2 - gap * CGFloat(max(heads.count - 1, 0))) / CGFloat(max(heads.count, 1))
        for (index, cloth) in heads.enumerated() {
            let height = w * heights[index]
            let head = CGRect(x: side + (headWidth + gap) * CGFloat(index), y: -height, width: headWidth, height: height + w * slipcaseCorner)
            ctx.saveGState()
            ctx.addPath(UIBezierPath(roundedRect: head, byRoundingCorners: [.topLeft, .topRight],
                                     cornerRadii: CGSize(width: w * 0.012, height: w * 0.012)).cgPath)
            ctx.clip()
            ctx.translateBy(x: head.minX, y: head.minY)
            let board = CGRect(origin: .zero, size: head.size)
            ctx.setFillColor(cloth.uiColor.cgColor)
            ctx.fill(board)
            if !request.highContrast {
                drawWeave(in: ctx, bounds: board, scale: w)
                // The case's edge shades the notebooks where they go into it.
                shade(ctx, from: height * 0.35, to: height, alpha: 0.22)
            }
            drawBoardEdge(request, in: ctx, board: board)
            if request.dark { dim(ctx, board) }
            ctx.restoreGState()
        }

        ctx.saveGState()
        ctx.addPath(UIBezierPath(roundedRect: box, cornerRadius: w * slipcaseCorner).cgPath)
        ctx.clip()
        ctx.setFillColor(request.spec.cloth.uiColor.cgColor)
        ctx.fill(box)
        if !request.highContrast { drawWeave(in: ctx, bounds: box) }
        // The board's thickness along the open edge, and the light on the fold under it.
        let lip = (w * slipcaseCorner * request.scale).rounded() / request.scale
        ctx.setFillColor(UIColor(white: 0, alpha: 0.28).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: lip))
        ctx.setFillColor(UIColor(white: 1, alpha: 0.18).cgColor)
        ctx.fill(CGRect(x: 0, y: lip, width: w, height: pixel))
        drawBoardEdge(request, in: ctx, board: box)
        if request.dark { dim(ctx, box) }
        drawLabel(request, in: ctx, width: w, at: CGPoint(x: w * 0.087, y: w * 0.31), labelWidth: w * (1 - 0.087 * 2))
        ctx.restoreGState()
    }

    /// Darkens what is drawn from one height down to another.
    private static func shade(_ ctx: CGContext, from top: CGFloat, to foot: CGFloat, alpha: CGFloat) {
        guard let gradient = CGGradient(colorsSpace: nil, colors: [UIColor(white: 0, alpha: 0).cgColor, UIColor(white: 0, alpha: alpha).cgColor] as CFArray,
                                        locations: [0, 1]) else { return }
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: foot), options: [.drawsAfterEndLocation])
    }

    /// `scale` is the width the threads are spun for, when it isn't the piece of cloth's own.
    private static func drawWeave(in ctx: CGContext, bounds: CGRect, scale: CGFloat? = nil) {
        let w = scale ?? bounds.width
        let period = max(2, w * 0.023), line = max(0.5, w * 0.011)
        ctx.saveGState()
        ctx.setLineWidth(line)
        for (alpha, white, direction) in [(0.06, 1.0, 1.0), (0.07, 0.0, -1.0)] {
            ctx.setStrokeColor(UIColor(white: white, alpha: alpha).cgColor)
            var offset = -bounds.height
            while offset < bounds.width + bounds.height {
                if direction > 0 {
                    ctx.move(to: CGPoint(x: offset, y: 0))
                    ctx.addLine(to: CGPoint(x: offset + bounds.height, y: bounds.height))
                } else {
                    ctx.move(to: CGPoint(x: offset + bounds.height, y: 0))
                    ctx.addLine(to: CGPoint(x: offset, y: bounds.height))
                }
                offset += period
            }
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawSpine(in ctx: CGContext, bounds: CGRect, width fraction: CGFloat, color: UIColor, rounded: Bool = false) {
        let spine = CGRect(x: 0, y: 0, width: bounds.width * fraction, height: bounds.height)
        if rounded, let gradient = CGGradient(colorsSpace: nil, colors: [0.28, 0.12, 0.22].map { UIColor(white: 0, alpha: $0).cgColor } as CFArray,
                                              locations: [0, 0.6, 1]) {
            ctx.saveGState()
            ctx.clip(to: spine)
            ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: spine.maxX, y: 0), options: [])
            ctx.restoreGState()
        } else {
            ctx.setFillColor(color.cgColor)
            ctx.fill(spine)
        }
        ctx.setFillColor(UIColor(white: 1, alpha: 0.12).cgColor)
        ctx.fill(CGRect(x: spine.maxX, y: 0, width: max(0.5, bounds.width * 0.005), height: bounds.height))
    }

    // MARK: Print

    enum PrintPattern: CaseIterable, Sendable { case dots, stripes, rings, halftone, disc, band, fill }

    struct PrintPlan: Sendable, Equatable {
        var base: PrintPattern
        var overlay: PrintPattern
        var baseInk: RisoInk
        var overlayInk: RisoInk
        var misregistration: CGSize
        var jitter: [CGFloat]
    }

    static func printPlan(for request: CoverRequest) -> PrintPlan {
        var rng = CoverRNG(id: request.notebookID, seed: request.spec.seed)
        let inks = request.spec.inks
        let bases: [PrintPattern] = [.dots, .stripes, .rings, .halftone, .fill]
        let overlays: [PrintPattern] = [.disc, .band, .dots, .stripes]
        let base = bases[Int(rng.next() % UInt64(bases.count))]
        var overlay = overlays[Int(rng.next() % UInt64(overlays.count))]
        if overlay == base { overlay = base == .dots ? .disc : .band }
        let swap = rng.next() % 2 == 0
        let dx = CGFloat(Double(rng.next() % 601) / 1000 - 0.3), dy = CGFloat(Double(rng.next() % 601) / 1000 - 0.3)
        let jitter = (0..<6).map { _ in CGFloat(Double(rng.next() % 1001) / 1000) }
        return PrintPlan(base: base, overlay: overlay, baseInk: swap ? inks.1 : inks.0, overlayInk: swap ? inks.0 : inks.1,
                         misregistration: CGSize(width: dx, height: dy), jitter: jitter)
    }

    private static func drawPrint(_ request: CoverRequest, in ctx: CGContext, bounds: CGRect) {
        let stock = UIColor(hex: RisoInk.paperStock)
        ctx.setFillColor(stock.cgColor)
        ctx.fill(bounds)
        let plan = printPlan(for: request)
        ctx.saveGState()
        ctx.setBlendMode(.multiply)
        if request.highContrast {
            ctx.setFillColor(plan.baseInk.uiColor.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height * 0.52))
            ctx.setFillColor(plan.overlayInk.uiColor.cgColor)
            ctx.fill(CGRect(x: 0, y: bounds.height * 0.52, width: bounds.width, height: bounds.height * 0.2))
        } else {
            drawPattern(plan.base, ink: plan.baseInk, jitter: plan.jitter, in: ctx, bounds: bounds)
            ctx.translateBy(x: plan.misregistration.width, y: plan.misregistration.height)
            drawPattern(plan.overlay, ink: plan.overlayInk, jitter: Array(plan.jitter.reversed()), in: ctx, bounds: bounds)
        }
        ctx.restoreGState()
        drawSpine(in: ctx, bounds: bounds, width: 0.08, color: UIColor(hex: 0x1C1C21, alpha: 0.24))
        drawPrintTitle(request.title, in: ctx, bounds: bounds)
    }

    private static func drawPattern(_ pattern: PrintPattern, ink: RisoInk, jitter j: [CGFloat], in ctx: CGContext, bounds: CGRect) {
        let w = bounds.width, h = bounds.height
        ctx.setFillColor(ink.uiColor.cgColor)
        ctx.setStrokeColor(ink.uiColor.cgColor)
        switch pattern {
        case .fill:
            ctx.setFillColor(ink.uiColor.withAlphaComponent(0.9).cgColor)
            ctx.fill(bounds)
        case .dots:
            let cell = w * (0.11 + 0.03 * j[0]), radius = cell * 0.36
            var y = cell / 2 - cell * j[1]
            while y < h + cell {
                var x = cell / 2 - cell * j[2]
                while x < w + cell {
                    ctx.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    x += cell
                }
                y += cell
            }
        case .halftone:
            let cell = w * (0.085 + 0.02 * j[0])
            let angle = (165 + 20 * (j[3] - 0.5)) * .pi / 180
            let direction = CGPoint(x: sin(angle), y: -cos(angle))
            var y = cell / 2
            while y < h + cell {
                var x = cell / 2
                while x < w + cell {
                    let t = ((x - w / 2) * direction.x + (y - h / 2) * direction.y) / (h * 0.6) + 0.5
                    let radius = cell * 0.48 * max(0, min(1, 1 - t))
                    if radius > cell * 0.05 {
                        ctx.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    }
                    x += cell
                }
                y += cell
            }
        case .stripes:
            let period = w * (0.1 + 0.03 * j[0]), band = period * 0.48
            ctx.saveGState()
            ctx.translateBy(x: w / 2, y: h / 2)
            ctx.rotate(by: (-45 + 30 * (j[4] - 0.5)) * .pi / 180)
            let reach = hypot(w, h)
            var x = -reach
            while x < reach {
                ctx.fill(CGRect(x: x, y: -reach, width: band, height: reach * 2))
                x += period
            }
            ctx.restoreGState()
        case .rings:
            let centre = CGPoint(x: w * (0.1 + 0.2 * j[0]), y: h * (0.78 + 0.15 * j[1]))
            let period = w * (0.1 + 0.02 * j[2]), ring = period * 0.46
            ctx.setLineWidth(ring)
            var radius = ring / 2
            while radius < hypot(w, h) {
                ctx.strokeEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
                radius += period
            }
        case .disc:
            let radius = w * (0.34 + 0.12 * j[0])
            let centre = CGPoint(x: w * (0.62 + 0.2 * j[1]), y: h * (0.2 + 0.15 * j[2]))
            ctx.fillEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
        case .band:
            let top = h * (0.44 + 0.2 * j[3])
            ctx.fill(CGRect(x: 0, y: top, width: w, height: h * (0.24 + 0.1 * j[4])))
        }
    }

    private static func drawPrintTitle(_ title: String, in ctx: CGContext, bounds: CGRect) {
        let w = bounds.width
        let font = OwlLunaFonts.printTitle(size: w * 0.14) as UIFont
        let text = NSAttributedString(string: title.uppercased(), attributes: [
            .font: font, .foregroundColor: UIColor(hex: 0x1C1C21), .paragraphStyle: paragraph(lineHeight: 0.92),
        ])
        let maxWidth = w * 0.72, pad = w * 0.035
        let measured = text.boundingRect(with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil)
        let height = min(measured.height, font.lineHeight * 0.92 * 3 + 1)
        let box = CGRect(x: w * 0.15, y: bounds.height * 0.93 - height - pad * 1.6, width: min(measured.width, maxWidth) + pad * 2, height: height + pad * 1.6)
        ctx.setFillColor(UIColor(hex: RisoInk.paperStock).cgColor)
        ctx.fill(box)
        UIGraphicsPushContext(ctx)
        text.draw(with: CGRect(x: box.minX + pad, y: box.minY + pad * 0.9, width: maxWidth, height: height),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        UIGraphicsPopContext()
    }

    // MARK: First page

    private static func drawFirstPage(_ request: CoverRequest, image: CGImage?, in ctx: CGContext, bounds: CGRect) {
        let w = bounds.width
        let area = CGRect(x: w * 0.09, y: 0, width: w * 0.91, height: bounds.height)
        let underSpine = CGRect(x: area.minX - 1, y: 0, width: area.width + 1, height: bounds.height)
        if let image {
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(underSpine)
            let aspect = CGFloat(image.width) / CGFloat(max(image.height, 1))
            let drawWidth = max(area.width, area.height * aspect)
            let rect = CGRect(x: area.minX, y: 0, width: drawWidth, height: drawWidth / aspect)
            ctx.saveGState()
            ctx.clip(to: area)
            ctx.translateBy(x: 0, y: rect.maxY)
            ctx.scaleBy(x: 1, y: -1)
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: rect.minX, y: 0, width: rect.width, height: rect.height))
            ctx.restoreGState()
        } else {
            ctx.setFillColor(UIColor(hex: 0xFFFDF8).cgColor)
            ctx.fill(underSpine)
        }
        ctx.setFillColor(request.spec.cloth.uiColor.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w * 0.09, height: bounds.height))
        if request.firstPageIsPDF {
            let font = UIFont.systemFont(ofSize: w * 0.07, weight: .bold)
            let tag = NSAttributedString(string: "PDF", attributes: [.font: font, .kern: w * 0.006, .foregroundColor: UIColor(hex: 0xF7F1E3)])
            let size = tag.size()
            let box = CGRect(x: w * 0.93 - size.width - w * 0.05, y: bounds.height * 0.95 - size.height - w * 0.02,
                             width: size.width + w * 0.05, height: size.height + w * 0.02)
            ctx.setFillColor(UIColor(hex: 0x1B2230).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: box, cornerRadius: w * 0.02).cgPath)
            ctx.fillPath()
            UIGraphicsPushContext(ctx)
            tag.draw(at: CGPoint(x: box.minX + w * 0.025, y: box.minY + w * 0.01))
            UIGraphicsPopContext()
        }
    }

    // MARK: Text helpers

    private static func paragraph(lineHeight multiple: CGFloat) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = multiple
        style.lineBreakMode = .byWordWrapping
        return style
    }

    private static func smallCaps(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let features: [[UIFontDescriptor.FeatureKey: Int]] = [
            [.type: kUpperCaseType, .selector: kUpperCaseSmallCapsSelector],
            [.type: kNumberSpacingType, .selector: kMonospacedNumbersSelector],
        ]
        return UIFont(descriptor: base.fontDescriptor.addingAttributes([.featureSettings: features]), size: size)
    }
}

/// Deterministic generator seeded from a notebook's ID and its cover seed, so a cover never changes on its own.
struct CoverRNG: RandomNumberGenerator {
    private var state: UInt64

    init(id: UUID, seed: UInt32) {
        let bytes = id.uuid
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in [bytes.0, bytes.1, bytes.2, bytes.3, bytes.4, bytes.5, bytes.6, bytes.7,
                     bytes.8, bytes.9, bytes.10, bytes.11, bytes.12, bytes.13, bytes.14, bytes.15] {
            hash = (hash ^ UInt64(byte)) &* 0x100_0000_01B3
        }
        state = hash ^ (UInt64(seed) << 17)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
