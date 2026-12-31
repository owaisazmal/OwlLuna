import UIKit
import PencilKit

/// A canvas bound to one page. Its undo manager is a proxy so PencilKit never writes to the document stack.
final class PageCanvasView: PKCanvasView {
    var pageID: UUID? {
        didSet { if pageID != oldValue { for canvas in both { canvas.mayShowGoneInk = false } } }
    }
    var isLoaded = false
    weak var undoProxy: UndoManager?
    /// Counted lazily, only when an assistive technology asks, and reset whenever the drawing changes.
    var strokeCount: Int?
    /// Renders still to be looked over for a lost tile after ink was put on from the page's side.
    var tileChecks = 0
    /// A render found a tile of this canvas blank where ink runs, and it waits to be drawn again when the page is at rest.
    var awaitsRedraw = false
    /// The canvas was given a drawing while it drew the stroke that landed live, so its tiles may picture strokes it no longer has.
    var mayShowGoneInk = false
    /// The canvas held ink when its page was taken from it, so on an empty page of another size its tiles may go on picturing that ink.
    var mayShowOldInk = false
    private let holdGuard = LoneFingerHoldGuard()
    /// How many of PencilKit's handwriting holds wait for the guard, for tests.
    private(set) var guardedHolds = 0
    /// The highlighter's canvas, under this one: its ink is multiplied into a light page, so print shows through it.
    private(set) var ground: PageCanvasView?
    /// On the highlighter's canvas, the page's canvas it lies under.
    private(set) weak var sheet: PageCanvasView?
    /// The page's paper is dark. Charcoal is, though PencilKit shows its ink as on light paper.
    var paperIsDark = false {
        didSet { if paperIsDark != oldValue, let ground { tint(ground) } }
    }
    /// Whether ink is laid over the paper as it is, with none of it multiplied in.
    private var onDark: Bool { paperIsDark || overrideUserInterfaceStyle == .dark }
    /// PencilKit's own lasso is used on this canvas, so with it in hand all the ink is here.
    var lassoesItself = false
    private var lay = InkLay.apart {
        didSet {
            pageTrail.isEnabled = lay == .doubled
            followed = nil
        }
    }
    private var drawsUnder = false
    /// Which of the page's strokes are the highlighter's, in the order the page keeps them.
    private var marks: [Bool] = []
    private var whole: PKDrawing?
    private var isLaying = false
    /// The canvas that is drawing ink a tool change moved to it. Until it has, the other goes on showing that ink.
    private weak var awaited: PageCanvasView?
    /// The highlights as flat shapes, under the highlighter's canvas, while they are kept even.
    private(set) var wash: HighlightWashView?
    /// Whether highlights keep one strength where they cross. The wash then shows the highlighter's ink and the ground
    /// holds it out of sight, in ink that draws nothing once it has been laid there; `ink` gives every stroke back as
    /// it was written.
    var evens = false {
        didSet { if evens != oldValue { turnEven() } }
    }
    /// `evens` was changed and the page is not yet shown the new way: turned on, the ground goes on showing the
    /// highlights until the wash has them worked out, and turned off, the wash does until the ground has drawn them.
    private var turning: Turning?
    /// Where on the page the eraser last was, while the wash mirrors it.
    private var rubbed: CGPoint?
    /// What the strokes the ground still draws itself cover of the page, and a little round them, in patches that
    /// don't touch one another, with how many strokes the ground held when that was so.
    private var covered: (count: Int, patches: [(box: CGRect, path: CGPath)])?
    /// The veil's shape for those patches at the ground's scale, kept from one stroke to the next.
    private var seen: (scale: CGFloat, path: CGMutablePath)?
    private let trail = TouchTrail()
    private let pageTrail = TouchTrail()
    /// The touch whose way an eraser's mirror follows, and where it was last mirrored.
    private var followed: (touch: ObjectIdentifier, isPencil: Bool, at: CGPoint?)?
    /// The highlights the ground showed when an eraser came down on this canvas, where each lies, the outlines asked
    /// for so far, and those the object eraser has passed over.
    private var rubbing: (strokes: [PKStroke], boxes: [CGRect], outlines: [Int: CGPath], taken: Set<Int>)?
    /// What a pixel eraser has swept of the ground's highlights, until the ground has drawn what is left: its way in
    /// the page's points, a run for each width, and the layer that strokes the run out of the ground's mask.
    private var swept: [(way: CGMutablePath, cut: CAShapeLayer)] = []
    /// Drawings the ground was given for an eraser and has yet to draw, and how many it has been given in all.
    private var owed = 0, echoes = 0
    /// Strokes the page already holds reshaped while the canvas goes on showing them as drawn: by when each was drawn, with how many points.
    private var held: [Date: (points: Int, reshaped: PKStroke)] = [:]
    private var atRest: CanvasRest?
    /// How many rests the held strokes have waited for PencilKit to draw the ink as it landed.
    private var heldWaits = 0

    /// Where a page's ink lies: the highlighter's under and the rest over, or all of it on one of the two canvases.
    /// Doubled, all of it is over, the highlighter's unseen there, and the highlighter's is under as well, in sight.
    private enum InkLay { case apart, under, over, doubled }
    private enum Turning { case on, off }

    override var undoManager: UndoManager? { undoProxy ?? super.undoManager }

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(holdGuard)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        if guardedHolds == 0 { guardedHolds = holdGuard.guardHolds(in: self) }
    }

    /// The stack scrolls, never the canvas. PencilKit turns the canvas's own pan back on after it drags a selection.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer !== panGestureRecognizer && super.gestureRecognizerShouldBegin(gestureRecognizer)
    }

    // MARK: The highlighter's canvas

    /// This canvas and the one under it.
    var both: [PageCanvasView] { ground.map { [self, $0] } ?? [self] }
    /// The page's canvas, asked of either of the two.
    var owner: PageCanvasView { sheet ?? self }

    /// Lays the highlighter's canvas under this one. It goes wherever this one is put.
    func layGround() {
        guard ground == nil, sheet == nil else { return }
        let under = PageCanvasView(frame: frame)
        under.sheet = self
        under.isAccessibilityElement = false
        under.accessibilityElementsHidden = true
        under.drawingGestureRecognizer.addTarget(self, action: #selector(groundTouched))
        under.addGestureRecognizer(trail)
        pageTrail.isEnabled = false
        addGestureRecognizer(pageTrail)
        for (trail, canvas) in [(trail, under), (pageTrail, self)] {
            trail.onTouch = { [weak self, weak trail, weak canvas] touch in
                guard let self, let trail, let canvas else { return }
                let id = ObjectIdentifier(touch), moved = touch.phase == .moved && followed?.touch == id
                follow(id, isPencil: touch.type == .pencil, phase: touch.phase, alone: trail.touchesDown == 1,
                       way: moved ? trail.take(near: touch.location(in: canvas)) : [], on: canvas)
            }
        }
        ground = under
        _ = canvasRest
        tint(under)
        if let superview { superview.insertSubview(under, belowSubview: self) }
    }

    private func tint(_ under: PageCanvasView) {
        under.overrideUserInterfaceStyle = overrideUserInterfaceStyle
        blend()
        guard let wash, wash.onDark != onDark || wash.appearance != overrideUserInterfaceStyle else { return }
        wash.onDark = onDark
        wash.appearance = overrideUserInterfaceStyle
        if hides { wash.show(ink.strokes) }
    }

    /// The ground multiplies its ink into light paper, as highlights are. While it holds the pens' ink for an eraser
    /// and shows no highlight of its own, it lays that ink over the page as the pens' canvas does.
    private func blend() {
        guard let ground else { return }
        var over = onDark
        if !over, lay == .under || awaited != nil {
            let strokes = ground.drawing.strokes
            over = strokes.contains { $0.ink.inkType != .marker } && !strokes.contains(where: draws)
        }
        let filter = EvenHighlights.filter(onDark: over)
        if ground.layer.compositingFilter as? String != filter { ground.layer.compositingFilter = filter }
    }

    /// The lowest of the views that show this page's ink. What lies under the ink goes below it.
    var lowest: UIView { wash ?? ground ?? self }

    override var overrideUserInterfaceStyle: UIUserInterfaceStyle {
        didSet { if overrideUserInterfaceStyle != oldValue, let ground { tint(ground) } }
    }

    override var drawingPolicy: PKCanvasViewDrawingPolicy {
        didSet { ground?.drawingPolicy = drawingPolicy }
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        guard let ground else { return }
        if let superview { superview.insertSubview(ground, belowSubview: self) } else { ground.removeFromSuperview() }
        guard let wash else { return }
        if let superview { superview.insertSubview(wash, belowSubview: ground) } else { wash.removeFromSuperview() }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        drawsUnder ? nil : super.hitTest(point, with: event)
    }

    /// Both canvases are the same window onto the page: `frame`, with the page `content` large and scrolled to `offset`.
    /// While the page is pinched, by `pinch` so far, each covers only the part of that window its strokes reach.
    func place(frame: CGRect, content: CGSize, offset: CGPoint, scale: CGFloat, pinch: CGFloat? = nil) {
        for canvas in both {
            let (frame, offset) = canvas.window(frame, content: content, offset: offset, scale: scale, pinch: pinch)
            if canvas.zoomScale != scale || canvas.minimumZoomScale != scale || canvas.maximumZoomScale != scale {
                // PencilKit tiles what the canvas shows at its old scale until it is laid out, so until then it is shown no more than before.
                let kept = min(1, scale / canvas.zoomScale)
                canvas.frame.size = CGSize(width: min(canvas.frame.width * kept, frame.width), height: min(canvas.frame.height * kept, frame.height))
                canvas.minimumZoomScale = min(canvas.minimumZoomScale, scale)
                canvas.maximumZoomScale = max(canvas.maximumZoomScale, scale)
                canvas.zoomScale = scale
                canvas.minimumZoomScale = scale
                canvas.maximumZoomScale = scale
                canvas.layoutIfNeeded()
            }
            if canvas.frame != frame { canvas.frame = frame }
            if canvas.contentSize != content { canvas.contentSize = content }
            if canvas.contentOffset != offset { canvas.contentOffset = offset }
        }
        wash?.place(frame: frame, offset: offset, scale: scale)
    }

    /// Where the strokes lie on the page, kept from the start of a pinch to its end.
    private var pinchedInk: [CGRect]?
    /// The ink in reach of the last part of the page worked out, for as long as the page shows that part.
    private var inkReach: (shown: CGRect, reach: CGRect)?

    /// A pinch out shows ever more of the page, and PencilKit tiles all of it at the scale the pinch began at, ink or not.
    /// So a pinched canvas covers its strokes in view and no more, and one without any covers a single point.
    /// Each new size leaves PencilKit more tiles at the old scale, cleared 32 at a time before any are drawn at the new one, so a pinch out grows it in steps.
    private func window(_ frame: CGRect, content: CGSize, offset: CGPoint, scale: CGFloat, pinch: CGFloat?) -> (CGRect, CGPoint) {
        guard let pinch, scale > 0 else {
            pinchedInk = nil
            inkReach = nil
            return (frame, offset)
        }
        if pinchedInk == nil { pinchedInk = drawing.strokes.map(\.renderBounds) }
        let shown = CGRect(x: offset.x / scale, y: offset.y / scale, width: frame.width / scale, height: frame.height / scale)
        if inkReach?.shown != shown {
            inkReach = (shown, (pinchedInk ?? []).reduce(CGRect.null) { $1.intersects(shown) ? $0.union($1) : $0 })
        }
        let ink = (inkReach?.reach ?? .null).insetBy(dx: -2, dy: -2).intersection(shown)
        guard !ink.isNull, !ink.isEmpty else { return (CGRect(origin: frame.origin, size: CGSize(width: 1, height: 1)), offset) }
        var x = ((ink.minX - shown.minX) * scale).rounded(.down), y = ((ink.minY - shown.minY) * scale).rounded(.down)
        var size = CGSize(width: min((ink.width * scale).rounded(.up) + 1, frame.width - x), height: min((ink.height * scale).rounded(.up) + 1, frame.height - y))
        if pinch < 1 {
            let step: CGFloat = 512
            let left = ((offset.x + x) / step).rounded(.down) * step, top = ((offset.y + y) / step).rounded(.down) * step
            let right = min(((offset.x + x + size.width) / step).rounded(.up) * step, content.width)
            let bottom = min(((offset.y + y + size.height) / step).rounded(.up) * step, content.height)
            (x, y, size) = (left - offset.x, top - offset.y, CGSize(width: right - left, height: bottom - top))
        }
        return (CGRect(origin: CGPoint(x: frame.minX + x, y: frame.minY + y), size: size), CGPoint(x: offset.x + x, y: offset.y + y))
    }

    /// Takes the tool in hand. The highlighter draws on the canvas under this one, and an eraser kept to its ink rubs
    /// there. An eraser at all the ink rubs here, where the highlighter's strokes are laid unseen for it while the
    /// ground goes on showing them. With highlights kept even the wash shows them, and all the ink is put under.
    func take(_ tool: PKTool, ruler: Bool, highlighterOnly: Bool) {
        let erases = tool is PKEraserTool
        let lay: InkLay = lassoesItself && tool is PKLassoTool ? .over : erases && !highlighterOnly ? (evens ? .under : .doubled) : .apart
        drawsUnder = ground != nil && lay != .over && lay != .doubled && (erases || (tool as? PKInkingTool)?.inkType == .marker)
        for canvas in both { canvas.tool = tool }
        isRulerActive = ruler && !drawsUnder
        ground?.isRulerActive = ruler && drawsUnder
        guard lay != self.lay, ground != nil else { return }
        let ink = ink
        self.lay = lay
        put(ink, handingOver: true)
        veilAtRest()
    }

    var rulerIsOut: Bool { both.contains { $0.isRulerActive } }

    /// Whether a stroke is being drawn or rubbed out.
    var isInUse: Bool { both.contains { [.began, .changed].contains($0.drawingGestureRecognizer.state) } }

    /// All the page's ink, from both canvases, in the order the page keeps it.
    var ink: PKDrawing {
        get {
            guard let ground else { return withHeld(drawing) }
            if let whole { return whole }
            var merged = lay == .under ? UnseenInk.shown(ground.drawing) : lay == .doubled ? UnseenInk.shown(drawing) : drawing
            let under = lay == .apart ? UnseenInk.shown(ground.drawing).strokes : []
            if !under.isEmpty {
                let over = drawing.strokes
                var strokes: [PKStroke] = []
                var u = 0, o = 0
                for mark in marks {
                    if mark, u < under.count {
                        strokes.append(under[u])
                        u += 1
                    } else if !mark, o < over.count {
                        strokes.append(over[o])
                        o += 1
                    }
                }
                merged = over.isEmpty ? UnseenInk.shown(ground.drawing) : PKDrawing(strokes: strokes + over[o...] + under[u...])
            }
            marks = merged.strokes.map { $0.ink.inkType == .marker }
            merged = withHeld(merged)
            whole = merged
            return merged
        }
        set { put(newValue, handingOver: false) }
    }

    // MARK: Strokes held reshaped

    /// Tells when this page's two canvases can be given a drawing. A touch on either counts if it could draw: with Pencil-only drawing a finger scrolls and a palm rests.
    var canvasRest: CanvasRest {
        let rest = atRest ?? CanvasRest()
        atRest = rest
        for canvas in both { rest.watch(canvas) { [weak self] touch in self?.drawingPolicy != .pencilOnly || touch.type == .pencil } }
        return rest
    }

    /// Whether the canvas still shows as drawn a stroke the page holds reshaped.
    var isHolding: Bool { !held.isEmpty }

    /// The page holds `reshaped` in place of `drawn`, which the canvas goes on showing until `showHeld`.
    func hold(_ reshaped: PKStroke, for drawn: PKStroke) {
        held[drawn.path.creationDate] = (drawn.path.count, reshaped)
        whole = nil
    }

    /// The reshaped stroke the page holds in place of one on a canvas, if that one is still whole as it was drawn.
    private func reshaped(for stroke: PKStroke) -> PKStroke? {
        guard let waiting = held[stroke.path.creationDate], stroke.mask == nil, stroke.path.count == waiting.points,
              stroke.transform == waiting.reshaped.transform else { return nil }
        return waiting.reshaped
    }

    /// `laid` as the page holds it, with each stroke that is held reshaped in place of the one drawn. One no canvas has whole any more is forgotten.
    private func withHeld(_ laid: PKDrawing) -> PKDrawing {
        guard !held.isEmpty else { return laid }
        var found: Set<Date> = []
        let strokes = laid.strokes.map { stroke -> PKStroke in
            guard let reshaped = reshaped(for: stroke) else { return stroke }
            found.insert(stroke.path.creationDate)
            return reshaped
        }
        if found.count != held.count { held = held.filter { found.contains($0.key) } }
        return found.isEmpty ? laid : PKDrawing(strokes: strokes)
    }

    /// Whether the canvases can be given the strokes held reshaped: PencilKit has drawn every tile ink runs through, or has had twenty rests to. Given a drawing before it has drawn a stroke that just landed, a canvas shows nothing of that stroke for a moment.
    func isReadyToShowHeld() -> Bool {
        guard heldWaits < 20, both.contains(where: \.hasBlankInkTile) else { return true }
        heldWaits += 1
        return false
    }

    /// Gives the canvases the reshaped strokes in place of the ones drawn, and returns those it gave a drawing: only a canvas that has one, and its own drawing with those strokes changed.
    @discardableResult
    func showHeld() -> [PageCanvasView] {
        guard !held.isEmpty else { return [] }
        heldWaits = 0
        var shown: [PageCanvasView] = []
        isLaying = true
        for canvas in both {
            var drawing = canvas.drawing
            let strokes = drawing.strokes
            guard strokes.contains(where: { reshaped(for: $0) != nil }) else { continue }
            drawing.strokes = strokes.map { reshaped(for: $0).map(Self.redrawn) ?? $0 }
            canvas.drawing = drawing
            shown.append(canvas)
        }
        isLaying = false
        held.removeAll()
        whole = nil
        return shown
    }

    /// From iOS 27 PencilKit is known to draw again a stroke it knows once its path has changed. Before, the canvas is given a new stroke to be sure.
    private static func redrawn(_ stroke: PKStroke) -> PKStroke {
        if #available(iOS 27.0, *) { return stroke }
        return PKStroke(ink: stroke.ink, path: stroke.path, transform: stroke.transform, mask: stroke.mask, randomSeed: stroke.randomSeed)
    }

    /// The stroke as one PencilKit has not met, in the render group it was drawn in.
    private static func anew(_ stroke: PKStroke) -> PKStroke {
        var copy = PKStroke(ink: stroke.ink, path: stroke.path, transform: stroke.transform, mask: stroke.mask, randomSeed: stroke.randomSeed)
        if #available(iOS 27.0, *) {
            copy.renderGroupID = stroke.renderGroupID
            copy.renderState = stroke.renderState
        }
        return copy
    }

    /// Ink a tool change moves from one canvas to the other is taken off the first only once the second has drawn
    /// it, so it never blinks.
    private func put(_ ink: PKDrawing, handingOver: Bool) {
        held.removeAll()
        heldWaits = 0
        // Nothing waits to be shown any more, but a canvas that lost a tile still waits for its rest; an emptied one has nothing to draw again.
        if ink.strokes.isEmpty { for canvas in both { canvas.awaitsRedraw = false } }
        // PencilKit can draw such a canvas's tiles from the drawing it had, and show a stroke that was taken away until the next one lands (iOS 27.0 to 27.2).
        for canvas in both where canvas.drawsLandedInkLive { canvas.mayShowGoneInk = true }
        if !both.contains(where: \.awaitsRedraw) { atRest?.cancel() }
        guard let ground else { return drawing = ink }
        let strokes = ink.strokes
        marks = strokes.map { $0.ink.inkType == .marker }
        var under = PKDrawing(), over = PKDrawing()
        switch lay {
        case .under: under = ink
        case .over: over = ink
        case .apart where !marks.contains(true), .doubled where !marks.contains(true): over = ink
        case .apart where !marks.contains(false): under = ink
        case .apart:
            under = PKDrawing(strokes: zip(strokes, marks).filter { $0.1 }.map(\.0))
            over = PKDrawing(strokes: zip(strokes, marks).filter { !$0.1 }.map(\.0))
        case .doubled:
            under = PKDrawing(strokes: zip(strokes, marks).filter { $0.1 }.map(\.0))
            over = PKDrawing(strokes: strokes.map(UnseenInk.hidden))
        }
        if hides, marks.contains(true) { under = PKDrawing(strokes: under.strokes.map(UnseenInk.hidden)) }
        // PencilKit keeps the picture of a stroke it knows, so a ground that still draws a highlight itself is emptied first.
        let afresh = hides && ground.drawing.strokes.contains(where: draws)
        covered = hides ? (count: under.strokes.count, patches: []) : nil
        seen = nil
        awaited = nil
        rubbing = nil
        swept = []
        owed = 0
        // PencilKit keeps the picture of a stroke it knows, so a highlight this canvas holds unseen is given in its
        // own ink as a new stroke, and the other way about.
        let known = Dictionary(drawing.strokes.filter { $0.ink.inkType == .marker }.map { ($0.path.creationDate, UnseenInk.isUnseen($0)) }) { $1 }
        if !known.isEmpty {
            over = PKDrawing(strokes: over.strokes.map { stroke in
                guard let unseen = known[stroke.path.creationDate], unseen != UnseenInk.isUnseen(stroke) else { return stroke }
                return Self.anew(stroke)
            })
        }
        isLaying = true
        for (canvas, laid) in [(ground, under), (self, over)] where canvas.drawing != laid {
            // Ink that goes to the other canvas stays until that one has drawn it. Unseen ink on this one has nothing to wait for.
            let unseen = canvas === self ? canvas.drawing.strokes.filter(UnseenInk.isUnseen).count : 0
            if handingOver, laid.strokes.count < canvas.drawing.strokes.count - unseen { continue }
            if afresh, canvas === ground { canvas.drawing = PKDrawing() }
            canvas.drawing = laid
            if handingOver { awaited = canvas }
        }
        isLaying = false
        whole = ink
        blend()
        if !handingOver || awaited == nil {
            CATransaction.withoutActions {
                layWash(strokes)
                veilAtRest()
            }
        }
        guard handingOver else { return }
        guard let awaited else { return settle() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self, weak awaited] in
            if let awaited { self?.didFinishRendering(awaited) }
        }
    }

    /// Takes off each canvas the ink that has been handed to the other.
    private func settle() {
        awaited = nil
        guard ground != nil else { return }
        isLaying = true
        for canvas in both {
            let strokes = canvas.drawing.strokes
            let kept = strokes.filter { stays($0, on: canvas) }
            if kept.count != strokes.count { canvas.drawing = PKDrawing(strokes: kept) }
        }
        isLaying = false
        blend()
        CATransaction.withoutActions {
            layWash(ink.strokes)
            veilAtRest()
        }
    }

    /// Whether a stroke belongs on one of the two canvases as the ink now lies.
    private func stays(_ stroke: PKStroke, on canvas: PageCanvasView) -> Bool {
        let isMark = stroke.ink.inkType == .marker
        switch lay {
        case .apart: return isMark == (canvas === ground)
        case .under: return canvas === ground
        case .over: return canvas === self
        case .doubled: return isMark || canvas === self
        }
    }

    func didFinishRendering(_ canvas: PageCanvasView) {
        if awaited === canvas { settle() }
        if turning == .off, canvas === ground { finishTurningOff() }
        if canvas === ground, owed > 0 {
            owed -= 1
            uncut()
        }
    }

    /// The ink on one of the two canvases changed. Returns whether PencilKit changed it, and not this canvas laying it.
    func inkDidChange() -> Bool {
        guard !isLaying else { return false }
        if awaited != nil { settle() }
        whole = nil
        if hides { land() }
        if lay == .doubled { echo() }
        blend()
        return true
    }

    // MARK: Even highlights

    /// Whether the highlighter's strokes on the ground are in unseen ink. PencilKit's own lasso needs them as they are.
    private var hides: Bool { evens && turning != .on && lay != .over && ground != nil }

    private func layWash(_ strokes: [PKStroke]) {
        guard hides else {
            if turning == nil { clearWash() }
            return
        }
        guard let wash = wash ?? makeWash() else { return }
        wash.isHidden = false
        wash.show(strokes)
    }

    private func makeWash() -> HighlightWashView? {
        guard let ground else { return nil }
        let made = HighlightWashView(frame: ground.frame)
        made.onDark = onDark
        made.appearance = overrideUserInterfaceStyle
        made.place(frame: ground.frame, offset: ground.contentOffset, scale: ground.zoomScale)
        ground.superview?.insertSubview(made, belowSubview: ground)
        wash = made
        return made
    }

    private func clearWash() {
        wash?.show([])
        wash?.isHidden = true
    }

    /// Whether the ground draws a highlighter stroke itself: one the highlighter has drawn since ink was last laid.
    private func draws(_ stroke: PKStroke) -> Bool {
        stroke.ink.inkType == .marker && !UnseenInk.isUnseen(stroke) && stroke.ink.color.cgColor.alpha > 0
    }

    /// At rest the ground shows nothing of its own while the wash shows the highlights, whatever PencilKit has in its
    /// tiles. Ink moved to it by a tool change is seen once it has drawn it.
    private func veilAtRest() {
        guard let ground else { return }
        let veiled = turning == .off || (hides && (lay == .apart ? awaited == nil : awaited === ground))
        if !veiled {
            showSwept()
        } else if ground.layer.mask == nil || ground.layer.mask is CAShapeLayer {
            ground.layer.mask = CALayer()
        }
    }

    /// While the highlighter draws, the ground is seen, all but where it still draws earlier strokes itself: those the
    /// wash shows. Laying the ground afresh after each stroke instead costs the next stroke if it comes quickly.
    func unveil() {
        guard let ground, let veil = ground.layer.mask, !(veil is CAShapeLayer) else { return }
        let strokes = ground.drawing.strokes, scale = ground.zoomScale
        if covered?.count != strokes.count {
            covered = (count: strokes.count, patches: [])
            seen = nil
            for stroke in strokes where draws(stroke) { cover(stroke) }
        }
        guard let patches = covered?.patches, !patches.isEmpty else { return ground.layer.mask = nil }
        if seen?.scale != scale {
            let path = CGMutablePath(), toCanvas = CGAffineTransform(scaleX: scale, y: scale)
            path.addRect(CGRect(origin: .zero, size: ground.contentSize).insetBy(dx: -4096, dy: -4096))
            for patch in patches { path.addPath(patch.path, transform: toCanvas) }
            seen = (scale, path)
        }
        let mask = CAShapeLayer()
        mask.path = seen?.path
        mask.fillRule = .evenOdd
        ground.layer.mask = mask
    }

    /// Adds a stroke the ground draws itself to what is covered: its mark's outline and two points round it, where
    /// PencilKit's softer edge of the same stroke falls. It is joined only to the patches it touches, so a long run
    /// of highlights costs little more a stroke at its end than at its start.
    private func cover(_ stroke: PKStroke) {
        guard let outline = wash?.outline(of: stroke) else { return }
        var path = outline.union(outline.copy(strokingWithWidth: 4, lineCap: .round, lineJoin: .round, miterLimit: 2))
        var box = path.boundingBoxOfPath, apart: [(box: CGRect, path: CGPath)] = []
        for patch in covered?.patches ?? [] {
            if patch.box.intersects(box), patch.path.intersects(path) {
                path = path.union(patch.path)
                box = box.union(patch.box)
            } else {
                apart.append(patch)
            }
        }
        if apart.count == covered?.patches.count, let scale = seen?.scale {
            seen?.path.addPath(path, transform: CGAffineTransform(scaleX: scale, y: scale))
        } else {
            seen = nil
        }
        covered?.patches = apart + [(box, path)]
    }

    /// PencilKit keeps the picture of a stroke it knows, so the ground is emptied before it is given strokes whose
    /// ink went from seen to unseen, or back.
    private func layAfresh(_ strokes: [PKStroke]) {
        guard let ground else { return }
        isLaying = true
        ground.drawing = PKDrawing()
        ground.drawing = PKDrawing(strokes: strokes)
        isLaying = false
    }

    /// PencilKit changed the ground: the highlighter's stroke landed, or an eraser lifted. The wash takes the stroke
    /// in the same frame as the ground stops being seen. The ground keeps it in its own ink until ink is next laid.
    private func land() {
        guard let ground else { return }
        rubbed = nil
        let strokes = ground.drawing.strokes
        // One stroke more, and the highlighter's: the rest of the page is not gone through again.
        let one = lay == .apart && ground.tool is PKInkingTool && covered?.count == strokes.count - 1 && wash?.isWorking == false
        let drawn = one ? strokes.last.flatMap { draws($0) ? $0 : nil } : nil
        // In one transaction, or a frame could show the stroke twice.
        CATransaction.withoutActions {
            if let drawn, let wash { wash.add(drawn) } else { layWash(ink.strokes) }
            veilAtRest()
        }
        if let drawn {
            cover(drawn)
            covered?.count = strokes.count
        } else if lay == .under, strokes.contains(where: draws) {
            // The ground is in sight with an eraser in hand, so a highlight it has been given back is hidden at once.
            layAfresh(strokes.map { draws($0) ? UnseenInk.hidden($0) : $0 })
            covered = (count: strokes.count, patches: [])
            seen = nil
        } else {
            covered = nil
            seen = nil
        }
    }

    private func turnEven() {
        guard let ground else { return }
        turning = nil
        let ink = ink
        // An eraser at all the ink has it laid the other way.
        let relaid = lay == .under || lay == .doubled
        if relaid {
            let ruler = rulerIsOut
            lay = evens ? .under : .doubled
            drawsUnder = evens
            isRulerActive = ruler && !drawsUnder
            ground.isRulerActive = ruler && drawsUnder
        }
        guard ground.drawing.strokes.contains(where: { $0.ink.inkType == .marker }) else { return put(ink, handingOver: false) }
        if evens {
            turning = .on
            if relaid { put(ink, handingOver: false) }
            guard let wash = wash ?? makeWash() else { return finishTurningOn() }
            wash.isHidden = true
            wash.show(ink.strokes) { [weak self] in self?.finishTurningOn() }
        } else {
            turning = .off
            put(ink, handingOver: false)
            layAfresh(ground.drawing.strokes)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.finishTurningOff() }
        }
    }

    private func finishTurningOn() {
        guard turning == .on, let ground else { return }
        turning = nil
        put(ink, handingOver: false)
        layAfresh(ground.drawing.strokes)
    }

    private func finishTurningOff() {
        guard turning == .off else { return }
        turning = nil
        CATransaction.withoutActions {
            if !hides { clearWash() }
            veilAtRest()
        }
    }

    /// The highlighter draws on the ground in sight.
    @objc private func groundTouched(_ recognizer: UIGestureRecognizer) {
        guard let ground, hides else { return }
        switch recognizer.state {
        case .began, .changed:
            if !(ground.tool is PKEraserTool) { unveil() }
        case .ended:
            // PencilKit says what changed in a moment. If nothing did, the wash goes back to what is on the page.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.rest() }
        default:
            rest()
        }
    }

    /// Nothing is being drawn or rubbed out: the wash shows what the page holds, and the ground nothing.
    private func rest() {
        guard let ground, ground.drawingGestureRecognizer.state == .possible, followed == nil else { return }
        restWash()
    }

    private func restWash() {
        CATransaction.withoutActions {
            if rubbed != nil, hides { layWash(ink.strokes) }
            veilAtRest()
        }
        rubbed = nil
    }

    // MARK: An eraser's touch, mirrored where the highlights are shown

    /// An eraser's touch on the canvas it rubs, as that canvas's trail tells of it, with the `way` it has gone since
    /// in the canvas's points. PencilKit rubs its own ink out under the touch from where it lands, says what it took
    /// only when it lifts, and its recogniser begins seconds into a finger's rub. So the touch itself is mirrored
    /// where the highlights are shown: on the ground when the rub is on this canvas, and on the wash when it is on
    /// the ground. A Pencil is followed whatever else is down, and a finger while it is `alone`.
    func follow(_ id: ObjectIdentifier, isPencil: Bool, phase: UITouch.Phase, alone: Bool, way: [CGPoint], on canvas: PageCanvasView) {
        let onPage = canvas === self
        guard onPage ? lay == .doubled : hides, let eraser = canvas.tool as? PKEraserTool, canvas.drawingGestureRecognizer.isEnabled,
              drawingPolicy != .pencilOnly || isPencil else {
            guard followed?.touch == id else { return }
            followed = nil
            return onPage ? echo() : restWash()
        }
        switch phase {
        case .began:
            if isPencil || alone {
                followed = (id, isPencil, nil)
            } else if followed?.isPencil == false {
                // A second finger makes it a scroll or a pinch, and PencilKit gives the rub up.
                followed = nil
                onPage ? echo() : restWash()
            }
        case .moved:
            guard followed?.touch == id else { return }
            guard ![.cancelled, .failed].contains(canvas.drawingGestureRecognizer.state) else {
                followed = nil
                return onPage ? echo() : restWash()
            }
            let scale = max(canvas.zoomScale, 0.01), width = eraser.eraserType == .vector ? nil : eraser.width / scale
            var from = followed?.at
            for next in way.map({ CGPoint(x: $0.x / scale, y: $0.y / scale) }) {
                if onPage { rubGround(from: from ?? next, to: next, width: width) } else { wash?.rub(from: from ?? next, to: next, width: width) }
                from = next
            }
            followed?.at = from
            if !onPage, let from { rubbed = from }
        case .ended, .cancelled:
            guard followed?.touch == id else { return }
            followed = nil
            guard phase == .ended else { return onPage ? echo() : restWash() }
            // PencilKit says what changed in a moment. If nothing did, the mirror goes back to what is on the page.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self, followed == nil else { return }
                if !onPage { rest() } else if rubbing != nil || !swept.isEmpty { echo() }
            }
        default:
            break
        }
    }

    /// An eraser going from one point of the page to the next, mirrored on the ground: with a `width` what it sweeps
    /// is cut out of the ground's layer, and without one the highlights it passes over are taken off the ground.
    func rubGround(from: CGPoint, to: CGPoint, width: CGFloat?) {
        guard lay == .doubled, let ground else { return }
        if rubbing == nil {
            let strokes = ground.drawing.strokes
            rubbing = (strokes, strokes.map(\.renderBounds), [:], [])
        }
        guard var held = rubbing else { return }
        let reach = max(width ?? 2 / max(ground.zoomScale, 0.01), 0.1)
        let box = CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(to.x - from.x), height: abs(to.y - from.y))
            .insetBy(dx: -reach / 2, dy: -reach / 2)
        let near = held.strokes.indices.filter { !held.taken.contains($0) && held.boxes[$0].intersects(box) }
        guard !near.isEmpty else { return }
        guard width == nil else { return cut(from: from, to: to, reach: reach) }
        let way = HighlightWashView.swept(from: from, to: to, reach: reach)
        for index in near where held.outlines[index] == nil {
            held.outlines[index] = EvenHighlights.marks(of: [held.strokes[index]], onDark: false).first?.outline ?? CGMutablePath()
        }
        let passed = near.filter { held.outlines[$0]?.intersects(way) == true }
        held.taken.formUnion(passed)
        rubbing = held
        guard !passed.isEmpty else { return }
        giveGround(held.strokes.indices.filter { !held.taken.contains($0) }.map { held.strokes[$0] })
    }

    /// Adds a step of a pixel eraser's way to what is stroked out of the ground's mask. Joining the steps into one
    /// outline instead costs more with every step.
    private func cut(from: CGPoint, to: CGPoint, reach: CGFloat) {
        if swept.last?.cut.lineWidth != reach {
            let cut = CAShapeLayer()
            cut.lineWidth = reach
            cut.lineCap = .round
            cut.lineJoin = .round
            cut.fillColor = nil
            cut.strokeColor = UIColor.black.cgColor
            cut.compositingFilter = "destOut"
            swept.append((CGMutablePath(), cut))
        }
        guard let run = swept.last else { return }
        if run.way.isEmpty || run.way.currentPoint != from { run.way.move(to: from) }
        run.way.addLine(to: to)
        run.cut.path = run.way.copy()
        showSwept()
    }

    /// PencilKit changed this canvas under an eraser, or the eraser is gone and nothing changed. The ground is given
    /// the highlights as they are now, unless it shows just those.
    private func echo() {
        guard lay == .doubled, let ground else { return }
        rubbing = nil
        let left = drawing.strokes.filter { $0.ink.inkType == .marker }.map(UnseenInk.shown), shown = ground.drawing.strokes
        let alike = left.count == shown.count && zip(left, shown).allSatisfy {
            $0.path.creationDate == $1.path.creationDate && $0.path.count == $1.path.count && $0.transform == $1.transform && $0.mask?.cgPath == $1.mask?.cgPath
        }
        if alike { uncut() } else { giveGround(left) }
    }

    /// What an eraser cut out of the ground's layer stays cut until the ground has drawn these.
    private func giveGround(_ strokes: [PKStroke]) {
        guard let ground else { return }
        if ground.drawsLandedInkLive { ground.mayShowGoneInk = true }
        isLaying = true
        ground.drawing = PKDrawing(strokes: strokes)
        isLaying = false
        owed += 1
        echoes += 1
        let asked = echoes
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, echoes == asked else { return }
            owed = 0
            uncut()
        }
    }

    /// The ground has drawn what an eraser left and none is rubbing: nothing is cut out of its layer any more.
    private func uncut() {
        guard owed == 0, followed == nil, !swept.isEmpty else { return }
        swept = []
        showSwept()
    }

    /// Shows the ground all but where a pixel eraser has swept it.
    private func showSwept() {
        guard let ground else { return }
        guard let first = swept.first else { return ground.layer.mask = nil }
        let scale = ground.zoomScale
        CATransaction.withoutActions {
            let mask = first.cut.superlayer as? CAShapeLayer ?? CAShapeLayer()
            mask.path = CGPath(rect: CGRect(origin: .zero, size: ground.contentSize).insetBy(dx: -4096, dy: -4096), transform: nil)
            for run in swept {
                run.cut.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
                if run.cut.superlayer !== mask { mask.addSublayer(run.cut) }
            }
            if ground.layer.mask !== mask { ground.layer.mask = mask }
        }
    }

    /// PencilKit draws its tiles again only when the strokes change, so the canvas is emptied and given them back.
    func redrawTiles() {
        let strokes = drawing.strokes
        owner.isLaying = true
        drawing = PKDrawing(strokes: strokes.isEmpty ? [Self.unseenDot()] : [])
        drawing = PKDrawing(strokes: strokes)
        owner.isLaying = false
    }

    /// PencilKit draws nothing for a second empty drawing, and its late copy of a stroke it drew live would stay on it. So an empty canvas is given this stroke, which shows nothing, and has it taken away.
    private static func unseenDot() -> PKStroke {
        let point = PKStrokePoint(location: CGPoint(x: 1, y: 1), timeOffset: 0, size: CGSize(width: 1, height: 1), opacity: 0, force: 1, azimuth: 0, altitude: .pi / 2)
        return PKStroke(ink: PKInk(.pen, color: .clear), path: PKStrokePath(controlPoints: [point], creationDate: Date()))
    }

    /// A canvas emptied and resized in one pass goes on picturing its old ink.
    func wipeOldInk() {
        guard mayShowOldInk else { return }
        mayShowOldInk = false
        if drawing.strokes.isEmpty { redrawTiles() }
    }

    /// Whether a tile in the canvas's window is empty where a stroke runs through it: PencilKit can lose a tile's render when memory runs short and leave it blank until the strokes change. Tiles left outside the window keep no picture and don't count.
    var hasBlankInkTile: Bool {
        let shown = bounds
        let blank = tileLayers(in: self).filter { $0.contents == nil && !$0.isHidden }.map { $0.convert($0.bounds, to: layer).intersection(shown) }.filter { !$0.isEmpty }
        let scale = zoomScale, ink = drawing
        guard !blank.isEmpty, blank.contains(where: { $0.intersects(ink.bounds.scaled(by: scale)) }) else { return false }
        for stroke in ink.strokes where !UnseenInk.isUnseen(stroke) {
            let near = blank.filter { $0.intersects(stroke.renderBounds.scaled(by: scale)) }
            guard !near.isEmpty else { continue }
            for point in stroke.path.interpolatedPoints(by: .distance(4)) {
                let location = point.location.applying(stroke.transform)
                if near.contains(where: { $0.contains(CGPoint(x: location.x * scale, y: location.y * scale)) }) { return true }
            }
        }
        return false
    }

    /// Whether PencilKit still draws the stroke that last landed live, with its tiles put away until it has drawn them.
    var drawsLandedInkLive: Bool { tileHolders(in: self).contains { $0.isHidden && $0.layer.sublayers?.isEmpty == false } }

    private func tileLayers(in view: UIView) -> [CALayer] {
        tileHolders(in: view).flatMap { holder in (holder.layer.sublayers ?? []).filter { $0.delegate == nil } }
    }

    private func tileHolders(in view: UIView) -> [UIView] {
        guard NSStringFromClass(type(of: view)) == "PKCanvasAttachmentView" else { return view.subviews.flatMap { tileHolders(in: $0) } }
        return view.subviews
    }

    /// The page's own actions for assistive technologies, such as turning it in single flow.
    var pageActions: [UIAccessibilityCustomAction]?
    /// Asked each time the actions are read: pasting the clipboard's ink or picture, while there is one.
    var pasteAction: (() -> UIAccessibilityCustomAction?)?

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            let all = (pageActions ?? []) + [pasteAction?()].compactMap { $0 }
            return all.isEmpty ? nil : all
        }
        set { pageActions = newValue }
    }

    override var accessibilityValue: String? {
        get {
            let count = strokeCount ?? ink.strokes.count
            strokeCount = count
            return count == 0 ? String(localized: "canvas.empty", defaultValue: "Empty") : String(localized: "\(count) strokes")
        }
        set {}
    }
}

/// The page stack's scroll view. It leaves a drag to something else when asked, as when a finger lands on selected
/// ink, and holds its zoom while a handle is shaping that ink.
final class PageScrollView: UIScrollView {
    var yieldsDrag: ((UIPanGestureRecognizer) -> Bool)?
    var holdsZoom: (() -> Bool)?

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === panGestureRecognizer, yieldsDrag?(panGestureRecognizer) == true { return false }
        if gestureRecognizer === pinchGestureRecognizer, holdsZoom?() == true { return false }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }
}

/// Stays first responder so the page stack's key commands work on every page, and routes ⌘Z to the document.
final class ResponderAnchor: UIView {
    weak var undoProxy: UndoManager?
    var onResign: (() -> Void)?
    /// Of two notebooks side by side only the one being worked in takes the keys, whoever offers them.
    var isWanted: () -> Bool = { true }
    override var canBecomeFirstResponder: Bool { isWanted() }
    /// The system's own Undo comes here too, even with a sheet open.
    override var undoManager: UndoManager? { isWanted() ? undoProxy ?? super.undoManager : nil }

    @discardableResult
    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { onResign?() }
        return resigned
    }
}

/// The words of a text box while they are typed. Behind a sheet of the notebook beside this one they wait, and no key changes them.
final class BoxTextView: UITextView {
    var isBehindSheet: () -> Bool = { false }
    override var undoManager: UndoManager? { isBehindSheet() ? nil : super.undoManager }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        !isBehindSheet() && super.canPerformAction(action, withSender: sender)
    }
}

/// Marks where the words being looked for are on a page. The match being shown is outlined as well as filled,
/// so it never stands out by colour alone. Each mark is its own small layer: a page zoomed to 5× is too large to draw whole.
final class FindHighlightView: UIView {
    private var marks: [CAShapeLayer] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError() }

    func show(_ rects: [CGRect], current: CGRect?, scale: CGFloat, onDark: Bool) {
        while marks.count > rects.count { marks.removeLast().removeFromSuperlayer() }
        while marks.count < rects.count {
            let mark = CAShapeLayer()
            layer.addSublayer(mark)
            marks.append(mark)
        }
        CATransaction.withoutActions {
            for (mark, rect) in zip(marks, rects) {
                let box = rect.scaled(by: scale).insetBy(dx: -3, dy: -2)
                let shown = rect == current
                mark.path = CGPath(roundedRect: box, cornerWidth: 3, cornerHeight: 3, transform: nil)
                mark.fillColor = UIColor(hex: 0xE8B023, alpha: shown ? 0.5 : 0.3).cgColor
                mark.strokeColor = shown ? UIColor(hex: onDark ? 0xF7F1E3 : 0x1B2230).cgColor : UIColor(hex: 0xB07F0E).cgColor
                mark.lineWidth = shown ? 2 : 1
            }
        }
    }
}

/// A whiteboard among the pages: what is on it, on a card that opens it. Nothing is written here.
final class BoardCardView: UIView {
    private let picture = UIImageView()
    private let chip = UIView()
    private let label = UILabel()
    private let symbol = UIImageView(image: UIImage(systemName: "arrow.up.left.and.arrow.down.right",
                                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)))
    var onOpen: (() -> Void)?
    /// What the picture was drawn from, so it is only drawn again when that changes.
    var shownKey: String?

    var image: UIImage? {
        get { picture.image }
        set { picture.image = newValue }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.frame = bounds
        picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(picture)

        chip.backgroundColor = .board
        chip.layer.borderColor = UIColor.hairline.resolvedColor(with: traitCollection).cgColor
        chip.layer.borderWidth = 1
        chip.layer.shadowColor = UIColor(hex: 0x3A2A12).cgColor
        chip.layer.shadowOpacity = 0.16
        chip.layer.shadowRadius = 3
        chip.layer.shadowOffset = CGSize(width: 0, height: 1)
        chip.isUserInteractionEnabled = false
        label.text = String(localized: "Open Whiteboard")
        let style = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .subheadline)
        label.font = UIFont(descriptor: style.withSymbolicTraits(.traitBold) ?? style, size: 0)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = .ink
        symbol.tintColor = .ink
        let row = UIStackView(arrangedSubviews: [symbol, label])
        row.spacing = Space.x2
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        chip.translatesAutoresizingMaskIntoConstraints = false
        chip.addSubview(row)
        addSubview(chip)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: Space.x4),
            row.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -Space.x4),
            row.topAnchor.constraint(equalTo: chip.topAnchor, constant: Space.x2),
            row.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -Space.x2),
            chip.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            chip.centerXAnchor.constraint(equalTo: centerXAnchor),
            chip.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Space.x5),
            chip.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -Space.x4),
        ])
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(open)))
        addInteraction(UIPointerInteraction())
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityHint = String(localized: "Opens the whiteboard")
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self]) { (self: Self, _) in
            self.chip.layer.borderColor = UIColor.hairline.resolvedColor(with: self.traitCollection).cgColor
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        chip.layer.cornerRadius = Radius.plate
    }

    @objc private func open() { onOpen?() }

    override func accessibilityActivate() -> Bool {
        onOpen?()
        return true
    }
}

final class PageSlotView: UIView {
    var page: NotebookPage
    /// Whether the app is showing light paper dark. The slot is made again when that changes.
    let night: Bool
    var paper: PagePaperView?
    var card: BoardCardView?
    weak var canvas: PageCanvasView?
    var findView: FindHighlightView?
    private(set) var itemViews: [UUID: PageItemView] = [:]

    /// Pictures, stickers, text and links sit above the paper and below the canvas, back to front. Study tape sits
    /// above the canvas, so it covers the ink.
    func syncItems(assets: URL, scale: CGFloat, links: LinkTitles, lifted: Set<UUID>, onActivate: @escaping (UUID) -> Void) {
        let items = page.items.filter { $0.content != .unknown }
        let keep = Set(items.map(\.id))
        for (id, view) in itemViews where !keep.contains(id) {
            view.removeFromSuperview()
            itemViews[id] = nil
        }
        for item in items {
            let view = itemViews[item.id] ?? PageItemView(item: item, assets: assets)
            view.update(item, onDark: page.isDark(night: night), links: links, lifted: lifted.contains(item.id))
            view.onActivate = onActivate
            view.layout(scale: scale)
            itemViews[item.id] = view
            if item.isOverInk {
                continue
            } else if let canvas, canvas.superview === self {
                insertSubview(view, belowSubview: canvas.lowest)
            } else {
                addSubview(view)
            }
        }
        raiseTape()
    }

    /// Puts the tape back over the canvas, after either was added. Each goes in just above the canvas, so the last
    /// strip in the page's list ends on top and whatever is selected stays above them all.
    func raiseTape() {
        for item in page.items.reversed() where item.isOverInk {
            guard let view = itemViews[item.id] else { continue }
            if let canvas, canvas.superview === self { insertSubview(view, aboveSubview: canvas) } else { addSubview(view) }
        }
    }

    func showLifted(_ lifted: Set<UUID>, links: LinkTitles) {
        for item in page.items where item.isOverInk {
            itemViews[item.id]?.update(item, onDark: page.isDark(night: night), links: links, lifted: lifted.contains(item.id))
        }
    }

    func layoutItems(scale: CGFloat) {
        for view in itemViews.values { view.layout(scale: scale) }
    }

    init(page: NotebookPage, night: Bool = false) {
        self.page = page
        self.night = night
        super.init(frame: .zero)
        backgroundColor = PageRenderer.paperColor(page.effectivePaperColor, night: page.turnsDark(night))
        clipsToBounds = true
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError() }
}

extension CATransaction {
    /// Makes layer changes at once, without their implicit animations.
    static func withoutActions(_ changes: () -> Void) {
        begin()
        setDisableActions(true)
        changes()
        commit()
    }
}

extension UIView {
    /// Sets bounds and centre with the view unturned, then turns it by `transform`.
    func placeTurned(bounds: CGRect, center: CGPoint, transform: CGAffineTransform) {
        self.transform = .identity
        self.bounds = bounds
        self.center = center
        self.transform = transform
    }
}
