import SwiftUI
import PencilKit

/// A slip of ruled paper in Settings to write on, which shows the writing at the line smoothness chosen.
struct SmoothnessTryPad: View {
    let level: LineSmoothness
    @State private var slip = TrySlip()
    @PaperNight private var night
    @AppStorage(SettingsKey.drawingInput) private var drawingInput: DrawingInput = .initial
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle.thumb
        ZStack(alignment: .topLeading) {
            Text("Write here to try it")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, SlipRules.hintTop)
                .padding(.leading, SlipRules.writingInset)
                .padding(.trailing, Space.x4)
                .padding(.bottom, SlipRules.bottom)
                .opacity(slip.showsSample ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: SlipRules.height, alignment: .topLeading)
        .background {
            SlipCanvases(slip: slip, level: level, policy: policy, night: night, flipped: direction == .rightToLeft, showsSample: slip.showsSample)
        }
        .overlay(alignment: .bottomTrailing) {
            if slip.count > 0 {
                Button("Clear") { slip.clear() }
                    .buttonStyle(.owlLuna(.secondary, compact: true))
                    .accessibilityIdentifier("settings.pencil.smoothness.clear")
                    .padding(Space.x1)
                    .transition(.opacity)
            }
        }
        .clipShape(shape)
        .background {
            RuledSlip(night: night)
                .flipsForRightToLeftLayoutDirection(true)
                .clipShape(shape)
                .shadow(color: Elevation.shade(scheme == .dark).opacity(scheme == .dark ? 0.4 : 0.1), radius: 1.5, y: 1)
        }
        .overlay { shape.strokeBorder(contrast == .increased ? plateEdge(contrast) : Color.hairline).allowsHitTesting(false) }
        .environment(\.colorScheme, night ? .dark : .light)
        .animation(Motion.quick, value: slip.showsSample)
        .animation(Motion.quick, value: slip.count > 0)
    }

    /// What may write on the slip, as on a page: what Draw With says, and on a Mac the pointer.
    private var policy: PKCanvasViewDrawingPolicy {
        guard !Device.isMac else { return .anyInput }
        switch drawingInput {
        case .system: return UIPencilInteraction.prefersPencilOnlyDrawing ? .pencilOnly : .anyInput
        default: return drawingInput.policy
        }
    }
}

/// Where the slip is ruled, and where the sample and the hint sit on it.
private enum SlipRules {
    static let top: CGFloat = 12
    static let gap: CGFloat = 30
    static let lines = 4
    static let bottom: CGFloat = 12
    static let margin: CGFloat = 26
    static let writingInset: CGFloat = 38
    static var height: CGFloat { top + gap * CGFloat(lines) + bottom }
    static var baseline: CGFloat { top + gap - 2 }
    static var hintTop: CGFloat { top + gap + 8 }
}

/// White paper ruled as the notebooks are, dark at night as their pages are.
private struct RuledSlip: View {
    let night: Bool

    var body: some View {
        Canvas { context, size in
            let ink = TemplateInk.for(.white, night: night)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(uiColor: PageRenderer.paperColor(.white, night: night))))
            var rules = Path()
            var y = SlipRules.top + SlipRules.gap
            while y < size.height - SlipRules.bottom / 2 {
                rules.move(to: CGPoint(x: 0, y: y))
                rules.addLine(to: CGPoint(x: size.width, y: y))
                y += SlipRules.gap
            }
            context.stroke(rules, with: .color(Color(uiColor: ink.line)), lineWidth: 1)
            var margin = Path()
            margin.move(to: CGPoint(x: SlipRules.margin, y: 0))
            margin.addLine(to: CGPoint(x: SlipRules.margin, y: size.height))
            context.stroke(margin, with: .color(Color(uiColor: ink.accent)), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

private struct SlipCanvases: UIViewRepresentable {
    let slip: TrySlip
    let level: LineSmoothness
    let policy: PKCanvasViewDrawingPolicy
    let night: Bool
    let flipped: Bool
    let showsSample: Bool

    func makeUIView(context: Context) -> SlipView { slip.makeView() }

    func updateUIView(_ view: SlipView, context: Context) {
        slip.update(level: level, policy: policy, night: night, flipped: flipped)
        let alpha: CGFloat = showsSample ? 1 : 0
        guard view.sample.alpha != alpha else { return }
        UIView.animate(withDuration: 0.15) { view.sample.alpha = alpha }
    }
}

/// What is written on the slip, kept as drawn and shown at the level chosen. The canvas is only given a drawing when
/// nothing touches it and no stroke is on its way, so no stroke is lost or blinks.
@MainActor @Observable
private final class TrySlip: NSObject, PKCanvasViewDelegate {
    /// How many strokes are written on the slip.
    private(set) var count = 0
    /// A stroke has begun and not landed yet.
    private(set) var isWriting = false
    var showsSample: Bool { count == 0 && !isWriting }

    @ObservationIgnored private var level = LineSmoothness.standard
    @ObservationIgnored private var flipped = false
    @ObservationIgnored private var raw: [PKStroke] = []
    /// How many of the canvas's strokes are already in `raw`.
    @ObservationIgnored private var known = 0
    /// The canvas shows something other than `raw` at `level`.
    @ObservationIgnored private var isStale = false
    @ObservationIgnored private var isSetting = false
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private let rest = CanvasRest()
    @ObservationIgnored private weak var view: SlipView?

    override init() {
        super.init()
    }

    func makeView() -> SlipView {
        let view = SlipView()
        view.canvas.delegate = self
        view.canvas.spoken = { [weak self] in self?.spoken }
        view.widthChanged = { [weak self] in self?.showSample() }
        rest.watch(view.canvas) { [weak canvas = view.canvas] touch in canvas?.drawingPolicy != .pencilOnly || touch.type == .pencil }
        self.view = view
        known = 0
        isStale = !raw.isEmpty
        settle()
        return view
    }

    func update(level: LineSmoothness, policy: PKCanvasViewDrawingPolicy, night: Bool, flipped: Bool) {
        guard let view else { return }
        if view.canvas.drawingPolicy != policy { view.canvas.drawingPolicy = policy }
        let style: UIUserInterfaceStyle = night ? .dark : .light
        for canvas in [view.sample, view.canvas] where canvas.overrideUserInterfaceStyle != style {
            canvas.overrideUserInterfaceStyle = style
        }
        guard level != self.level || flipped != self.flipped else { return }
        let reshapes = level != self.level
        self.level = level
        self.flipped = flipped
        showSample()
        guard reshapes, !raw.isEmpty else { return }
        isStale = true
        settleWhenStill()
    }

    func clear() {
        raw = []
        count = 0
        isStale = true
        settleWhenStill()
    }

    private var spoken: String {
        count == 0 ? String(localized: "Sample") : String(localized: "\(count) strokes")
    }

    private func showSample() {
        guard let view, view.bounds.width > 0, let tool = view.canvas.tool as? PKInkingTool else { return }
        let strokes = SlipSample.strokes(width: view.bounds.width, flipped: flipped, tool: tool)
        view.sample.drawing = PKDrawing(strokes: strokes.map { LineSmoothing.reshaped($0, level) ?? $0 })
    }

    /// At once if nothing touches the slip, or else once it is at rest.
    private func settleWhenStill() {
        if rest.isTouched || isWriting {
            rest.whenAtRest { [weak self] in self?.settle() }
        } else {
            rest.cancel()
            settle()
        }
    }

    private func settle() {
        guard isStale, let canvas = view?.canvas else { return }
        guard !rest.isTouched, !isWriting else {
            rest.whenAtRest { [weak self] in self?.settle() }
            return
        }
        isStale = false
        isSetting = true
        canvas.drawing = PKDrawing(strokes: raw.map { LineSmoothing.reshaped($0, level) ?? $0 })
        isSetting = false
        known = raw.count
    }

    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
        turn += 1
        isWriting = true
    }

    /// The stroke lands a moment after the lift; if none does, the slip is as it was.
    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        let mine = turn
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, turn == mine, isWriting else { return }
            isWriting = false
        }
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isSetting else { return }
        let strokes = canvasView.drawing.strokes
        guard strokes.count > known else { return }
        let fresh = strokes[known...]
        known = strokes.count
        raw += fresh
        count = raw.count
        isWriting = false
        if fresh.contains(where: { LineSmoothing.reshaped($0, level) != nil }) { isStale = true }
        if isStale { rest.whenAtRest { [weak self] in self?.settle() } }
    }
}

/// The slip's two canvases: the sample under, and the one written on over it.
private final class SlipView: UIView {
    let sample = PKCanvasView()
    let canvas = SlipCanvas()
    var widthChanged: (() -> Void)?
    private var laidWidth: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        for view in [sample, canvas] {
            view.isScrollEnabled = false
            view.minimumZoomScale = 1
            view.maximumZoomScale = 1
            view.bounces = false
            view.bouncesZoom = false
            view.showsVerticalScrollIndicator = false
            view.showsHorizontalScrollIndicator = false
            view.contentInsetAdjustmentBehavior = .never
            view.scrollsToTop = false
            view.backgroundColor = .clear
            view.isOpaque = false
            view.maximumSupportedContentVersion = .latest
            addSubview(view)
        }
        sample.isUserInteractionEnabled = false
        sample.isAccessibilityElement = false
        sample.accessibilityElementsHidden = true
        canvas.tool = ToolShelf.starters[0].tool ?? PKInkingTool(.pen, color: .black, width: 2.7)
        canvas.isAccessibilityElement = true
        canvas.accessibilityTraits = .allowsDirectInteraction
        canvas.accessibilityLabel = String(localized: "Writing Slip")
        canvas.accessibilityHint = String(localized: "Write here to try it")
        canvas.accessibilityIdentifier = "settings.pencil.smoothness.pad"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        for view in [sample, canvas] where view.frame != bounds {
            view.frame = bounds
            view.contentSize = bounds.size
        }
        guard bounds.width != laidWidth else { return }
        laidWidth = bounds.width
        widthChanged?()
    }

    /// Writing on the slip holds still whatever would scroll or move with the touch: every pan above waits for the pen to give it up.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        var above = superview
        while let view = above {
            for pan in view.gestureRecognizers ?? [] where pan is UIPanGestureRecognizer {
                pan.require(toFail: canvas.drawingGestureRecognizer)
            }
            above = view.superview
        }
    }
}

/// The slip's canvas keeps nothing for Undo, so ⌘Z never takes back a stroke on a page because of the slip.
private final class SlipCanvas: PKCanvasView {
    var spoken: () -> String? = { nil }

    override var undoManager: UndoManager? { nil }

    override var accessibilityValue: String? {
        get { spoken() }
        set {}
    }
}

/// A zigzag, a wave and a coil written as a hand does: corners rounded over a couple of points with the touches closer together there.
@MainActor
private enum SlipSample {
    private static let spacing: CGFloat = 1.5
    private static let gap: CGFloat = 16
    private static let slant: CGFloat = 0.2

    /// Points up from the line, from 0 across. Legs long enough that Roundest's arc is not cut short.
    private static let zigzag = handCorners([(0, 1), (6.5, 18), (13, 1.5), (19.5, 17.5), (26, 1), (32.5, 18.5), (39, 2)]
        .map { (x: CGFloat, y: CGFloat) in CGPoint(x: x, y: y) }, roundings: [2.4, 2.1, 2.5, 2.2, 2.3])
    /// Bends gentle enough that Sharper does not take them for rounded corners.
    private static let wave = resampled(curve: stride(from: CGFloat(0), through: 60, by: 0.1).map { (x: CGFloat) -> CGPoint in
        let height: CGFloat = 6 + 0.5 * sin(x / 6)
        return CGPoint(x: x, y: 7 - height * cos(2 * CGFloat.pi * x / 40))
    })
    /// Loops that overlap like a coil, so they read as no letter.
    private static let loops = resampled(curve: stride(from: CGFloat(0), through: 10 * CGFloat.pi, by: 0.01).map { (t: CGFloat) -> CGPoint in
        CGPoint(x: 1.3 * t + 7 * sin(t), y: 7 * (1 - cos(t)))
    })

    static func strokes(width: CGFloat, flipped: Bool, tool: PKInkingTool) -> [PKStroke] {
        let figures = [zigzag, wave, loops]
        let extents = figures.map { (figure: [CGPoint]) in figure.map(\CGPoint.x).max() ?? 0 }
        let natural = extents.reduce(0, +) + gap * CGFloat(figures.count - 1)
        let scale = min(1, max(width - SlipRules.writingInset - Space.x4, 40) / natural)
        let size = CGSize(width: ShapeSnap.pointSize(for: tool), height: ShapeSnap.pointSize(for: tool))
        let ink = PKInk(tool.inkType, color: tool.color)
        var left = SlipRules.writingInset
        return zip(figures, extents).map { figure, extent in
            let start = left
            left += (extent + gap) * scale
            let points = figure.enumerated().map { index, p in
                let across = start + p.x * scale
                return PKStrokePoint(location: CGPoint(x: flipped ? width - across : across, y: SlipRules.baseline - p.y * scale),
                                     timeOffset: Double(index) / 120, size: size, opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
            }
            return PKStroke(ink: ink, path: PKStrokePath(controlPoints: points, creationDate: Date()))
        }
    }

    private static func slanted(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + p.y * slant, y: p.y) }

    /// Straight legs, each corner turned along a curve that starts `roundings` points before it and ends as far after.
    private static func handCorners(_ corners: [CGPoint], roundings: [CGFloat]) -> [CGPoint] {
        let v = corners.map(slanted)
        guard v.count > 1 else { return v }
        var points = [v[0]], from = v[0]
        for i in 1..<v.count {
            let corner = v[i]
            guard i < v.count - 1 else {
                points += line(from, corner)
                break
            }
            let reach = roundings[(i - 1) % roundings.count]
            let a = toward(corner, from, reach), b = toward(corner, v[i + 1], reach)
            points += line(from, a)
            points += (1...6).map { k in
                let t = CGFloat(k) / 6, s = 1 - t
                return CGPoint(x: s * s * a.x + 2 * s * t * corner.x + t * t * b.x, y: s * s * a.y + 2 * s * t * corner.y + t * t * b.y)
            }
            from = b
        }
        return points
    }

    private static func toward(_ p: CGPoint, _ q: CGPoint, _ distance: CGFloat) -> CGPoint {
        let length = max(hypot(q.x - p.x, q.y - p.y), 0.001)
        return CGPoint(x: p.x + (q.x - p.x) * distance / length, y: p.y + (q.y - p.y) * distance / length)
    }

    /// Points after `a` up to `b`, no more than `spacing` apart.
    private static func line(_ a: CGPoint, _ b: CGPoint) -> [CGPoint] {
        let steps = max(Int((hypot(b.x - a.x, b.y - a.y) / spacing).rounded(.up)), 1)
        return (1...steps).map { i in
            let f = CGFloat(i) / CGFloat(steps)
            return CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
        }
    }

    private static func resampled(curve: [CGPoint]) -> [CGPoint] {
        let curve = curve.map(slanted)
        guard var previous = curve.first, let last = curve.last else { return [] }
        var points = [previous], travelled: CGFloat = 0
        for point in curve.dropFirst() {
            travelled += hypot(point.x - previous.x, point.y - previous.y)
            previous = point
            if travelled >= spacing {
                points.append(point)
                travelled = 0
            }
        }
        if points.last != last { points.append(last) }
        return points
    }
}
