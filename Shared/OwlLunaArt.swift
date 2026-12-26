import Foundation
import CoreGraphics

struct OwlLunaRGBA: Sendable, Hashable {
    var r, g, b, a: CGFloat

    init(hex: UInt32, alpha: CGFloat = 1) {
        r = CGFloat((hex >> 16) & 0xFF) / 255
        g = CGFloat((hex >> 8) & 0xFF) / 255
        b = CGFloat(hex & 0xFF) / 255
        a = alpha
    }

    init(white: CGFloat, alpha: CGFloat = 1) {
        r = white; g = white; b = white; a = alpha
    }

    var cgColor: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

enum OwlLunaTheme: String, CaseIterable, Sendable {
    case cobalt, tomato, moss, oxblood, mustard, print
}

enum OwlLunaAppearance: String, CaseIterable, Sendable {
    case light, dark, tinted
}

/// Every colour of the logo. The ground is optional: the dark and tinted icons sit on the system's own backdrop.
struct OwlLunaPalette: Sendable {
    var ground: OwlLunaRGBA?
    /// Riso halftone dots over the ground, for the Print icon.
    var dots: OwlLunaRGBA?
    var moon, paint, paintShade: OwlLunaRGBA
    var wood = OwlLunaRGBA(hex: 0xF0CFA0), lead = OwlLunaRGBA(hex: 0x1B2230)
    var fur = OwlLunaRGBA(hex: 0x8C5A32), belly = OwlLunaRGBA(hex: 0xE9B48A)
    var rims = OwlLunaRGBA(hex: 0x1B2230), lenses = OwlLunaRGBA(hex: 0xF7F1E3)
    var pupils = OwlLunaRGBA(hex: 0x1B2230), glints = OwlLunaRGBA(white: 1)
    var beak = OwlLunaRGBA(hex: 0xF07019), toes = OwlLunaRGBA(hex: 0xF07019)

    init(ground: UInt32, moon: UInt32, paint: UInt32, shade: UInt32) {
        self.ground = OwlLunaRGBA(hex: ground)
        self.moon = OwlLunaRGBA(hex: moon)
        self.paint = OwlLunaRGBA(hex: paint)
        paintShade = OwlLunaRGBA(hex: shade)
    }

    static func icon(_ theme: OwlLunaTheme, _ appearance: OwlLunaAppearance) -> OwlLunaPalette {
        var palette = switch theme {
        case .cobalt: OwlLunaPalette(ground: 0x2747B8, moon: 0xF4DE3C, paint: 0xC9452F, shade: 0xA5341F)
        case .tomato: OwlLunaPalette(ground: 0xC9452F, moon: 0xFFEFA8, paint: 0x2747B8, shade: 0x1E389A)
        case .moss: OwlLunaPalette(ground: 0x24503A, moon: 0xF4DE3C, paint: 0xC9452F, shade: 0xA5341F)
        case .oxblood: OwlLunaPalette(ground: 0x6E2A2A, moon: 0xF4DE3C, paint: 0x2F7D6B, shade: 0x225F51)
        case .mustard: OwlLunaPalette(ground: 0xE8B023, moon: 0xFFF6D2, paint: 0x2747B8, shade: 0x1E389A)
        case .print: OwlLunaPalette(ground: 0xF7F4EC, moon: 0xFFE800, paint: 0xFF48B0, shade: 0xD92C8E)
        }
        if theme == .print { palette.dots = OwlLunaRGBA(hex: 0x0078BF) }
        switch appearance {
        case .light: break
        case .dark:
            palette.ground = nil; palette.dots = nil
            palette.lead = OwlLunaRGBA(hex: 0x6E7688)
        case .tinted: palette.turnGrey()
        }
        return palette
    }

    /// The in-app mark at night: the primary icon on midnight blue.
    static var night: OwlLunaPalette {
        var palette = icon(.cobalt, .light)
        palette.ground = OwlLunaRGBA(hex: 0x1A2F7A)
        return palette
    }

    /// Greys picked by hand, since the system tints by brightness: the moon and the pencil light, and the owl dark against both.
    private mutating func turnGrey() {
        ground = nil; dots = nil
        moon = OwlLunaRGBA(white: 0.86)
        paint = OwlLunaRGBA(white: 0.66); paintShade = OwlLunaRGBA(white: 0.48)
        wood = OwlLunaRGBA(white: 0.92); lead = OwlLunaRGBA(white: 0.4)
        fur = OwlLunaRGBA(white: 0.34); belly = OwlLunaRGBA(white: 0.74)
        rims = OwlLunaRGBA(white: 0.08); lenses = OwlLunaRGBA(white: 1); pupils = OwlLunaRGBA(white: 0.08)
        beak = OwlLunaRGBA(white: 0.6); toes = OwlLunaRGBA(white: 0.95)
    }
}

/// The OwlLuna logo: an owl in round glasses on a pencil, in front of a full moon. Drawn in a 1024-unit square with y down.
enum OwlLunaArt {
    private static let canvas: CGFloat = 1024

    /// Draws the logo, back to front, into a bitmap of `size` points with (0, 0) at the bottom left.
    static func draw(in ctx: CGContext, size: CGFloat, palette: OwlLunaPalette) {
        func fill(_ path: CGPath, _ colour: OwlLunaRGBA) {
            ctx.addPath(path)
            ctx.setFillColor(colour.cgColor)
            ctx.fillPath()
        }
        func stroke(_ path: CGPath, _ colour: OwlLunaRGBA, width: CGFloat) {
            ctx.addPath(path)
            ctx.setStrokeColor(colour.cgColor)
            ctx.setLineWidth(width)
            ctx.strokePath()
        }
        ctx.saveGState()
        ctx.translateBy(x: 0, y: size)
        ctx.scaleBy(x: size / canvas, y: -size / canvas)
        ctx.setLineCap(.round)
        if let ground = palette.ground { fill(CGPath(rect: CGRect(x: 0, y: 0, width: canvas, height: canvas), transform: nil), ground) }
        if let dots = palette.dots { drawDots(ctx, dots) }
        fill(discs(398, at: [CGPoint(x: 512, y: 458)]), palette.moon)

        fill(body, palette.fur)
        fill(belly, palette.belly)
        stroke(feathers, palette.fur, width: 14)
        let lenses = discs(108, at: [CGPoint(x: 404, y: 402), CGPoint(x: 620, y: 402)])
        fill(lenses, palette.lenses)
        stroke(lenses, palette.rims, width: 26)
        fill(discs(52, at: [CGPoint(x: 420, y: 408), CGPoint(x: 604, y: 408)]), palette.pupils)
        fill(discs(17, at: [CGPoint(x: 437, y: 389), CGPoint(x: 621, y: 389)]), palette.glints)
        fill(beak, palette.beak)

        fill(wood, palette.wood)
        fill(barrel(from: -0.5), palette.paint)
        fill(barrel(from: 0.17), palette.paintShade)
        fill(lead, palette.lead)
        fill(toes, palette.toes)
        ctx.restoreGState()
    }

    /// A halftone that deepens towards the foot.
    private static func drawDots(_ ctx: CGContext, _ colour: OwlLunaRGBA) {
        ctx.setFillColor(colour.cgColor)
        let cell: CGFloat = 30
        for y in stride(from: cell / 2, to: canvas, by: cell) {
            for x in stride(from: cell / 2, to: canvas, by: cell) {
                let depth = ((x - 512) * -0.34 + (y - 512) * 0.94) / 900 + 0.25
                let radius = cell * 0.34 * max(0, min(1, depth))
                guard radius > cell * 0.06 else { continue }
                ctx.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
        }
    }

    // MARK: Shapes

    /// The whole owl in one outline, ears to tail.
    private static var body: CGPath {
        mirrored(from: CGPoint(x: 512, y: 254), [
            (CGPoint(x: 580, y: 254), CGPoint(x: 644, y: 240), CGPoint(x: 702, y: 190)),
            (CGPoint(x: 726, y: 250), CGPoint(x: 742, y: 310), CGPoint(x: 742, y: 386)),
            (CGPoint(x: 742, y: 430), CGPoint(x: 736, y: 460), CGPoint(x: 726, y: 486)),
            (CGPoint(x: 750, y: 540), CGPoint(x: 756, y: 584), CGPoint(x: 748, y: 634)),
            (CGPoint(x: 732, y: 722), CGPoint(x: 644, y: 770), CGPoint(x: 512, y: 770)),
        ])
    }

    private static var belly: CGPath {
        mirrored(from: CGPoint(x: 512, y: 520), [
            (CGPoint(x: 606, y: 520), CGPoint(x: 660, y: 574), CGPoint(x: 660, y: 642)),
            (CGPoint(x: 660, y: 716), CGPoint(x: 600, y: 770), CGPoint(x: 512, y: 770)),
        ])
    }

    private static var feathers: CGPath {
        let path = CGMutablePath()
        for (x, y) in [(417, 610), (491, 610), (565, 610), (454, 660), (528, 660)] {
            path.move(to: CGPoint(x: x, y: y))
            path.addQuadCurve(to: CGPoint(x: x + 42, y: y), control: CGPoint(x: x + 21, y: y + 25))
        }
        return path
    }

    private static var beak: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 474, y: 492))
        path.addQuadCurve(to: CGPoint(x: 550, y: 492), control: CGPoint(x: 512, y: 473))
        path.addQuadCurve(to: CGPoint(x: 512, y: 576), control: CGPoint(x: 537, y: 542.4))
        path.addQuadCurve(to: CGPoint(x: 474, y: 492), control: CGPoint(x: 487, y: 542.4))
        path.closeSubpath()
        return path
    }

    /// Two toes a foot, curled over the pencil.
    private static var toes: CGPath {
        let path = CGMutablePath()
        for (x, y) in [(385, 750), (431, 746), (555, 733), (601, 729)] {
            path.addRoundedRect(in: CGRect(x: x, y: y, width: 38, height: 80), cornerWidth: 19, cornerHeight: 19)
        }
        return path
    }

    // MARK: Pencil

    /// The pencil is drawn level, `thickness` tall about `pencilCentre`, then tilted up to the right.
    private static let thickness: CGFloat = 118
    private static let pencilCentre = CGPoint(x: 512, y: 812)
    private static let tilt = CGAffineTransform(translationX: pencilCentre.x, y: pencilCentre.y).rotated(by: -6 * .pi / 180)
        .translatedBy(x: -pencilCentre.x, y: -pencilCentre.y)

    /// A point `depth` thicknesses below the pencil's middle.
    private static func at(_ x: CGFloat, _ depth: CGFloat) -> CGPoint { CGPoint(x: x, y: pencilCentre.y + thickness * depth) }

    private static var wood: CGPath {
        let path = CGMutablePath()
        path.addLines(between: [at(790, -0.5), at(966, 0), at(790, 0.5)], transform: tilt)
        path.closeSubpath()
        return path
    }

    /// The paint from `top` down to the foot, scalloped where it was sharpened. It runs well off the canvas to the left.
    private static func barrel(from top: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: at(-900, top), transform: tilt)
        path.addLine(to: at(800, top), transform: tilt)
        for (bend, foot) in [(-0.335, -0.17), (0, 0.17), (0.335, 0.5)] where foot > top {
            path.addQuadCurve(to: at(800, foot), control: at(828, bend), transform: tilt)
        }
        path.addLine(to: at(-900, 0.5), transform: tilt)
        path.closeSubpath()
        return path
    }

    private static var lead: CGPath {
        let path = CGMutablePath()
        path.move(to: at(908, -0.17), transform: tilt)
        path.addQuadCurve(to: at(908, 0.17), control: at(898, 0), transform: tilt)
        path.addLine(to: at(966, 0), transform: tilt)
        path.closeSubpath()
        return path
    }

    // MARK: Helpers

    private static func discs(_ radius: CGFloat, at centres: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        for centre in centres { path.addEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)) }
        return path
    }

    /// A closed outline from its right half: curves from `top` down to the foot, then the same back up the left side.
    private static func mirrored(from top: CGPoint, _ curves: [(CGPoint, CGPoint, end: CGPoint)]) -> CGPath {
        func across(_ point: CGPoint) -> CGPoint { CGPoint(x: canvas - point.x, y: point.y) }
        let path = CGMutablePath()
        path.move(to: top)
        for curve in curves { path.addCurve(to: curve.end, control1: curve.0, control2: curve.1) }
        for index in curves.indices.reversed() {
            let start = index == 0 ? top : curves[index - 1].end
            path.addCurve(to: across(start), control1: across(curves[index].1), control2: across(curves[index].0))
        }
        path.closeSubpath()
        return path
    }
}
