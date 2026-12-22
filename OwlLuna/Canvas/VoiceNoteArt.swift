import UIKit

/// The paper label a voice note is drawn as: a square to tap, its name, how loud it runs and how long. Thread-safe.
enum VoiceNoteArt {
    static let height: CGFloat = 46
    static let widths: ClosedRange<CGFloat> = 190...320
    /// How long each new line of the wave stands for while a note is recorded, until the label is full of them.
    static let growth: TimeInterval = 0.4

    enum State: Sendable, Equatable { case idle, playing, paused, recording }

    /// What changes while a note is recorded or played.
    struct Live: Sendable, Equatable {
        var state = State.idle
        /// Seconds recorded, or played so far.
        var time: TimeInterval = 0
        /// The loudness so far of a note being recorded, about ten readings a second.
        var levels: [UInt8] = []
    }

    private static let board = UIColor(hex: 0xFAF7F0)
    private static let cobalt = UIColor(hex: 0x2747B8)
    private static let tomato = UIColor(hex: 0xC9452F)
    private static let onCobalt = UIColor(hex: 0xF1EDE4)
    private static let quiet = UIColor(hex: 0x404656)

    private static func name(_ title: String, size: CGFloat) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        return NSAttributedString(string: title, attributes: [.font: OwlLunaFonts.coverLabel(size: size), .foregroundColor: ArtPalette.ink,
                                                              .paragraphStyle: paragraph])
    }

    private static func clock(_ seconds: TimeInterval, size: CGFloat, color: UIColor) -> NSAttributedString {
        NSAttributedString(string: RecordingStop.clock(seconds), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: .medium),
                                                                            .foregroundColor: color])
    }

    /// The size a note is placed at, wide enough for its name.
    static func size(for note: VoiceNote) -> CGSize {
        let text = name(note.displayTitle, size: 13).size().width.rounded(.up)
        return CGSize(width: min(max(49 + text + 10, widths.lowerBound), widths.upperBound), height: height)
    }

    /// A whole number from 0 to `most`, whatever `value` is: a size or a length read from a file can be anything.
    private static func count(_ value: Double, most: Int) -> Int {
        value >= 0 ? Int(min(value, Double(most))) : 0
    }

    /// How many lines of the wave a label of this size has room for beside a time of `seconds`.
    static func bars(in size: CGSize, showing seconds: TimeInterval) -> Int {
        let unit = size.height / height
        let room = size.width - (50 + 9 + 8) * unit - clock(seconds, size: 11 * unit, color: quiet).size().width
        return count((room / (5 * unit)).rounded(.down) + 1, most: 256)
    }

    /// Draws in a y-down context. Lines of the wave not yet played are faint; a note being recorded has only the lines so far.
    static func draw(_ note: VoiceNote, live: Live = Live(), in ctx: CGContext, rect: CGRect) {
        guard rect.width > 0, rect.height > 0 else { return }
        let unit = rect.height / height
        // A corner is never rounder than its side has room for, whatever size a file gives the label.
        func rounded(_ rect: CGRect, corner: CGFloat) -> CGPath {
            let radius = max(min(corner, rect.width / 2, rect.height / 2), 0)
            return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }
        func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, corner: CGFloat) -> CGPath {
            rounded(CGRect(x: rect.minX + x * unit, y: rect.minY + y * unit, width: width * unit, height: height * unit), corner: corner * unit)
        }
        ctx.saveGState()
        let edge = min(0.75 * unit, rect.width / 2)
        let body = rounded(rect.insetBy(dx: edge, dy: edge), corner: 4 * unit)
        ctx.addPath(body)
        ctx.setFillColor(board.cgColor)
        ctx.fillPath()
        ctx.addPath(body)
        ctx.setStrokeColor(ArtPalette.ink.cgColor)
        ctx.setLineWidth(1.5 * unit)
        ctx.strokePath()

        let recording = live.state == .recording
        ctx.addPath(box(7, 7, 32, 32, corner: 3))
        ctx.setFillColor((recording ? tomato : cobalt).cgColor)
        ctx.fillPath()
        ctx.setFillColor((recording ? UIColor.white : onCobalt).cgColor)
        switch live.state {
        case .recording:
            ctx.addPath(box(17, 17, 12, 12, corner: 1.5))
        case .playing:
            ctx.addPath(box(16.5, 15, 4.5, 16, corner: 1))
            ctx.addPath(box(25, 15, 4.5, 16, corner: 1))
        case .idle, .paused:
            ctx.addLines(between: [CGPoint(x: rect.minX + 18.5 * unit, y: rect.minY + 15 * unit), CGPoint(x: rect.minX + 29.5 * unit, y: rect.minY + 23 * unit),
                                   CGPoint(x: rect.minX + 18.5 * unit, y: rect.minY + 31 * unit)])
            ctx.closePath()
        }
        ctx.fillPath()

        let seconds = live.state == .idle ? note.duration : live.time
        let time = clock(seconds, size: 11 * unit, color: live.state == .idle ? quiet : ArtPalette.ink), timeSize = time.size()
        let timeOrigin = CGPoint(x: rect.maxX - 9 * unit - timeSize.width, y: rect.minY + 32 * unit - timeSize.height / 2)

        let room = bars(in: rect.size, showing: seconds)
        let shown = recording ? count((live.time / growth).rounded(.up), most: room) : room
        let levels = VoiceNote.spread(recording ? live.levels : note.levels, over: shown)
        let played = live.state == .idle || recording ? shown : note.duration > 0 ? count((live.time / note.duration * Double(shown)).rounded(), most: shown) : 0
        ctx.setLineWidth(2.2 * unit)
        ctx.setLineCap(.round)
        for faint in [true, false] {
            for (index, level) in levels.enumerated() where (index >= played) == faint {
                let x = rect.minX + (50 + CGFloat(index) * 5) * unit, half = (1 + CGFloat(min(level, VoiceNote.loudest)) / CGFloat(VoiceNote.loudest) * 5) * unit
                ctx.addLines(between: [CGPoint(x: x, y: rect.minY + 32 * unit - half), CGPoint(x: x, y: rect.minY + 32 * unit + half)])
            }
            ctx.setStrokeColor(ArtPalette.ink.withAlphaComponent(faint ? 0.28 : 1).cgColor)
            ctx.strokePath()
        }
        ctx.restoreGState()

        let title = name(note.displayTitle, size: 13 * unit)
        UIGraphicsPushContext(ctx)
        title.draw(with: CGRect(x: rect.minX + 49 * unit, y: rect.minY + 6.5 * unit, width: rect.width - 58 * unit, height: title.size().height),
                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        time.draw(at: timeOrigin)
        UIGraphicsPopContext()
    }
}

extension VoiceNote {
    /// How long it runs, as VoiceOver says it.
    var spokenLength: String {
        Duration.seconds(Int(duration.rounded())).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}
