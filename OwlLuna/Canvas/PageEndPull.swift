import UIKit

private final class QuietLayer: CALayer {
    override func action(forKey event: String) -> CAAction? { nil }
}

private final class QuietShapeLayer: CAShapeLayer {
    override func action(forKey event: String) -> CAAction? { nil }
}

/// What a pull past the last page shows. Under it in continuous flow, a thread that fills as you pull; beside it in
/// single flow, the edge of the next sheet in the same paper. Letting go once it is armed adds a page like the last
/// one. The page stack sets its frame to the room the pull has opened, as wide as the last page below it or as tall as
/// the page beside it, and its progress as the pull goes.
///
/// A change of progress or frame moves layers and nothing else. The sheet's paper is drawn once off the main thread
/// when the page, scale, side or appearance is set, so set them before the pull starts.
final class PageEndPull: UIView {
    enum Side { case below, trailing }

    /// The pull in screen points that arms it.
    static let reach: CGFloat = 96

    var side: Side = .below {
        didSet {
            guard side != oldValue else { return }
            threadBlock.isHidden = side != .below
            sheet.isHidden = side != .trailing
            paperIsStale = true
            setNeedsLayout()
        }
    }
    /// The page letting go would add, for its paper.
    var page: NotebookPage? {
        didSet {
            paperIsStale = true
            applyColours()
            setNeedsLayout()
        }
    }
    /// Screen points per page point, to draw the paper at the size the pages are shown.
    var scale: CGFloat = 1 {
        didSet {
            guard scale != oldValue else { return }
            paperIsStale = true
            setNeedsLayout()
        }
    }
    /// 0 at rest, 1 where letting go adds the page; it runs past 1 as the pull goes on.
    var progress: CGFloat = 0 {
        didSet {
            restoreIfSettled()
            if side == .below { placeThread() }
            if (oldValue >= 1) != isArmed { armedDidChange() }
        }
    }
    var isArmed: Bool { progress >= 1 }

    override var isHidden: Bool {
        didSet { if !isHidden { restoreIfSettled() } }
    }

    override var semanticContentAttribute: UISemanticContentAttribute {
        didSet {
            paperIsStale = true
            setNeedsLayout()
        }
    }

    /// Called each time a piece of the sheet's paper has been drawn.
    var onPaperDrawn: (() -> Void)?

    private static let wellHeight: CGFloat = 4
    private static let wordsGap = Space.x2
    private static let handOff: TimeInterval = 0.2
    private static let fallBack: TimeInterval = 0.18

    private static var pullWords: String { String(localized: "Pull to Add a Page") }
    private static var releaseWords: String { String(localized: "Release to Add a Page") }

    // Thread
    private let threadBlock = UIView()
    private let words = UILabel()
    private let measurer = UILabel()
    private let well = QuietLayer()
    private let thread = QuietLayer()
    private var wordsFit: (key: String, font: UIFont, height: CGFloat)?

    // Sheet
    private let sheet = UIView()
    private let paperFill = QuietLayer()
    private let paper = QuietLayer()
    private let outline = QuietShapeLayer()
    private let plate = UIView()
    private let plateLabel = UILabel()
    private var plateSize: CGSize?

    private struct PaperKey: Equatable, Sendable {
        var background: PageBackground
        var color: PaperColor
        var size: CGSize
        var scale: CGFloat
        var density: CGFloat
        var night: Bool
        var rtl: Bool
        var width: CGFloat
    }

    private var paperKey: PaperKey?
    private var paperIsStale = true
    private var paperPoints = CGSize.zero
    private var stripWidth: CGFloat = 360
    private(set) var paperDraws = 0

    private var pending: (() -> Void)?
    private var settleID = 0
    private var isSettled = false

    private var isRightToLeft: Bool { effectiveUserInterfaceLayoutDirection == .rightToLeft }
    private var night: Bool { PaperNight.isOn(traitCollection) }
    private var isHighContrast: Bool { traitCollection.accessibilityContrast == .high }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        accessibilityIdentifier = "editor.pullToAdd"

        words.numberOfLines = 0
        words.textAlignment = .center
        words.text = Self.pullWords
        words.isAccessibilityElement = false
        measurer.numberOfLines = 0
        threadBlock.layer.addSublayer(well)
        threadBlock.layer.addSublayer(thread)
        threadBlock.addSubview(words)
        well.cornerRadius = 2
        thread.cornerRadius = 2
        addSubview(threadBlock)

        paper.contentsGravity = .topLeft
        outline.fillColor = nil
        plate.layer.cornerRadius = Radius.plate
        plate.alpha = 0
        plateLabel.text = String(localized: "Release")
        plateLabel.textAlignment = .center
        plateLabel.isAccessibilityElement = false
        plate.addSubview(plateLabel)
        sheet.layer.addSublayer(paperFill)
        sheet.layer.addSublayer(paper)
        sheet.layer.addSublayer(outline)
        sheet.addSubview(plate)
        sheet.isHidden = true
        addSubview(sheet)

        applyColours()
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self,
                                 UITraitPreferredContentSizeCategory.self, UITraitDisplayScale.self]) { (view: PageEndPull, _) in
            view.traitsDidChange()
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        traitsDidChange()
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        if superview != nil { restoreIfSettled() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        threadBlock.frame = bounds
        sheet.frame = bounds
        switch side {
        case .below: layoutThread()
        case .trailing: layoutSheet()
        }
    }

    // MARK: Looks

    private func traitsDidChange() {
        wordsFit = nil
        plateSize = nil
        paperIsStale = true
        applyColours()
        setNeedsLayout()
    }

    /// The paper as it is shown, and the traits chrome drawn on it takes: light paper kept light in Dark Mode wants dark lines.
    private var paperColour: UIColor { page?.paperShown(night: night) ?? PageRenderer.paperColor(.white) }
    private var paperTraits: UITraitCollection {
        let dark = page?.isDark(night: night) ?? false
        return traitCollection.modifyingTraits { $0.userInterfaceStyle = dark ? .dark : .light }
    }

    private func applyColours() {
        let traits = traitCollection
        words.textColor = .ink
        well.backgroundColor = UIColor.well.resolvedColor(with: traits).cgColor
        well.borderWidth = isHighContrast ? 1 : 0
        well.borderColor = UIColor.ink.withAlphaComponent(0.5).resolvedColor(with: traits).cgColor
        thread.backgroundColor = UIColor.primaryCloth.resolvedColor(with: traits).cgColor
        plate.backgroundColor = .primaryCloth
        plateLabel.textColor = .onPrimaryCloth
        paperFill.backgroundColor = paperColour.cgColor
        applyOutline()
    }

    private func applyOutline() {
        let high = isHighContrast
        outline.lineDashPattern = isArmed ? nil : [5, 4]
        outline.lineWidth = isArmed ? (high ? 2 : 1.5) : (high ? 1.5 : 1)
        let ink = UIColor.ink.withAlphaComponent(high ? 0.7 : 0.35)
        outline.strokeColor = (isArmed ? UIColor.ink : ink).resolvedColor(with: paperTraits).cgColor
        setNeedsLayout()
    }

    private func armedDidChange() {
        applyOutline()
        let text = isArmed ? Self.releaseWords : Self.pullWords
        let show = isArmed ? CGFloat(1) : 0
        if window != nil, !isSettled {
            UIView.transition(with: words, duration: 0.12, options: [.transitionCrossDissolve, .allowUserInteraction]) { self.words.text = text }
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) { self.plate.alpha = show }
        } else {
            words.text = text
            plate.alpha = show
        }
    }

    // MARK: Thread

    /// The words in the biggest type that gets both lines of them into the room the pull has opened by the time it arms.
    private func fitWords(width: CGFloat) -> (font: UIFont, height: CGFloat) {
        let key = "\(Int(width.rounded()))|\(traitCollection.preferredContentSizeCategory.rawValue)"
        if let fit = wordsFit, fit.key == key { return (fit.font, fit.height) }
        let base = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traitCollection)
        let limit = Self.reach - 2 * Space.x2 - Self.wellHeight - Self.wordsGap
        var best = (font: base, height: CGFloat(0))
        for step in 0...10 {
            let font = base.withSize(base.pointSize * (1 - CGFloat(step) * 0.05))
            measurer.font = font
            let height = [Self.pullWords, Self.releaseWords].map { text -> CGFloat in
                measurer.text = text
                return ceil(measurer.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
            }.max() ?? 0
            best = (font, height)
            if height <= limit { break }
        }
        wordsFit = (key, best.font, best.height)
        return best
    }

    private func snap(_ value: CGFloat) -> CGFloat {
        let pixel = 1 / max(traitCollection.displayScale, 1)
        return (value / pixel).rounded() * pixel
    }

    private func layoutThread() {
        let inset = Space.x2
        let textWidth = max(bounds.width - 2 * inset, 0)
        let fit = fitWords(width: textWidth)
        if words.font != fit.font { words.font = fit.font }
        let high = isHighContrast
        let wellHeight = Self.wellHeight + (high ? 2 : 0)
        let content = fit.height + Self.wordsGap + wellHeight
        let top = snap(max(min((bounds.height - content) / 2, Space.x6), 2))
        words.frame = CGRect(x: inset, y: top, width: textWidth, height: fit.height)
        well.frame = CGRect(x: 0, y: snap(top + fit.height + Self.wordsGap), width: bounds.width, height: wellHeight)
        well.borderWidth = high ? 1 : 0
        thread.anchorPoint = CGPoint(x: isRightToLeft ? 1 : 0, y: 0.5)
        placeThread()
        threadBlock.alpha = min(max((bounds.height - 0.35 * content) / (0.65 * content), 0), 1)
    }

    /// The thread fills the well from its leading edge; a dot shows as soon as there is a pull.
    private func placeThread() {
        let edge: CGFloat = isHighContrast ? 1 : 0
        let inner = well.frame.insetBy(dx: edge, dy: edge)
        let fraction = min(max(progress, 0), 1)
        thread.isHidden = fraction == 0 || inner.isEmpty
        thread.bounds = CGRect(x: 0, y: 0, width: max(inner.height, inner.width * fraction), height: inner.height)
        thread.position = CGPoint(x: isRightToLeft ? inner.maxX : inner.minX, y: inner.midY)
    }

    // MARK: Sheet

    private func layoutSheet() {
        paperFill.frame = bounds
        if bounds.width > stripWidth, let page, stripWidth < page.size.width * scale {
            stripWidth = (bounds.width / 60).rounded(.up) * 60 + 120
            paperIsStale = true
        }
        if paperIsStale {
            paperIsStale = false
            refreshPaper()
        }
        let width = paperPoints.width
        paper.frame = CGRect(x: isRightToLeft ? bounds.width - width : 0, y: 0, width: width, height: paperPoints.height)

        let line = outline.lineWidth
        outline.frame = bounds
        outline.path = UIBezierPath(rect: bounds.insetBy(dx: line / 2, dy: line / 2)).cgPath

        let natural = plateSizeNeeded()
        let room = max(bounds.width - 2 * Space.x1, 1)
        let fit = min(1, room / natural.width)
        plate.transform = .identity
        plate.bounds = CGRect(origin: .zero, size: natural)
        plateLabel.frame = plate.bounds
        plate.center = CGPoint(x: bounds.midX, y: bounds.midY)
        plate.transform = CGAffineTransform(scaleX: fit, y: fit)
        sheet.alpha = min(bounds.width / 16, 1)
    }

    private func plateSizeNeeded() -> CGSize {
        if let plateSize { return plateSize }
        let font = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traitCollection)
        plateLabel.font = UIFont.systemFont(ofSize: font.pointSize, weight: .semibold)
        let text = plateLabel.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        let size = CGSize(width: ceil(text.width) + 2 * Space.x3, height: ceil(text.height) + 2 * Space.x2)
        plateSize = size
        return size
    }

    private func refreshPaper() {
        guard side == .trailing, let page, scale > 0, page.template != nil, !page.isBoard else {
            paperKey = nil
            paper.contents = nil
            paperPoints = .zero
            return
        }
        let pageWidth = page.size.width * scale, pageHeight = page.size.height * scale
        let width = min(pageWidth, stripWidth)
        var density = max(traitCollection.displayScale, 2)
        let pixelLimit: CGFloat = 6_000_000
        if width * pageHeight * density * density > pixelLimit { density = (pixelLimit / (width * pageHeight)).squareRoot() }
        let key = PaperKey(background: page.background, color: page.effectivePaperColor, size: page.size, scale: scale, density: density,
                           night: page.turnsDark(night), rtl: isRightToLeft, width: width)
        guard key != paperKey else { return }
        var sameSheet = key
        sameSheet.width = paperKey?.width ?? width
        if sameSheet != paperKey {
            paper.contents = nil
            paperPoints = .zero
        }
        paperKey = key
        paperDraws += 1
        let order = paperDraws
        let widthPixels = Int((width * density).rounded(.up)), pageWidthPixels = Int((pageWidth * density).rounded(.up))
        let pixels = CGRect(x: key.rtl ? max(pageWidthPixels - widthPixels, 0) : 0, y: 0, width: widthPixels,
                            height: Int((pageHeight * density).rounded(.up)))
        let isNight = key.night
        Task.detached(priority: .userInitiated) { [weak self] in
            let image = PagePaperView.image(of: page, assets: FileManager.default.temporaryDirectory, unit: key.scale, density: key.density,
                                            pixels: pixels, night: isNight).map(SharedImage.init)
            await MainActor.run { self?.show(image, density: key.density, order: order) }
        }
    }

    private func show(_ image: SharedImage?, density: CGFloat, order: Int) {
        guard order == paperDraws else { return }
        paper.contents = image?.image
        paper.contentsScale = density
        paperPoints = image.map { CGSize(width: CGFloat($0.image.width) / density, height: CGFloat($0.image.height) / density) } ?? .zero
        setNeedsLayout()
        onPaperDrawn?()
    }

    // MARK: Hand-off

    /// Plays the hand-off: `added` when letting go added the page, otherwise it falls back. The stack hides it after.
    func settle(added: Bool, completion: @escaping () -> Void) {
        finishSettle()
        isSettled = false
        thread.removeAllAnimations()
        thread.transform = CATransform3DIdentity
        settleID += 1
        let id = settleID
        pending = completion
        guard window != nil else {
            alpha = 0
            isSettled = true
            complete()
            return
        }
        var hold: TimeInterval = 0
        var duration = Self.fallBack
        if added {
            duration = Self.handOff
            if side == .below { hold = 0.04 }
        } else if side == .below, !UIAccessibility.isReduceMotionEnabled {
            let drain = CABasicAnimation(keyPath: "transform.scale.x")
            drain.fromValue = 1
            drain.toValue = 0.001
            drain.duration = Self.fallBack
            drain.timingFunction = CAMediaTimingFunction(name: .easeOut)
            thread.transform = CATransform3DMakeScale(0.001, 1, 1)
            thread.add(drain, forKey: "drain")
        }
        UIView.animate(withDuration: duration, delay: hold, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.alpha = 0
        } completion: { [weak self] finished in
            guard let self, id == settleID else { return }
            if finished { isSettled = true }
            complete()
        }
    }

    private func complete() {
        guard let done = pending else { return }
        pending = nil
        done()
    }

    /// An earlier hand-off still running ends where it is.
    private func finishSettle() {
        guard pending != nil else { return }
        settleID += 1
        layer.removeAllAnimations()
        thread.removeAllAnimations()
        complete()
    }

    /// A pull that starts again, or the view shown again, finds it as new.
    private func restoreIfSettled() {
        guard isSettled else { return }
        isSettled = false
        layer.removeAllAnimations()
        thread.removeAllAnimations()
        thread.transform = CATransform3DIdentity
        alpha = 1
    }

    // MARK: For tests

    /// The words above the thread, where they are, and how tall they need to be to show whole.
    var wordsShown: String { words.text ?? "" }
    var wordsFrame: CGRect { words.frame }
    var wordsHeightNeeded: CGFloat { words.sizeThatFits(CGSize(width: words.bounds.width, height: .greatestFiniteMagnitude)).height }
    /// Where the thread's fill and its well are, in the view's own space.
    var threadFill: CGRect { thread.isHidden ? .zero : thread.frame }
    var wellFrame: CGRect { well.frame }
    /// The sheet's drawn strip of paper and the picture in it.
    var paperFrame: CGRect { paper.frame }
    var paperPicture: CGImage? { paper.contents.map { $0 as! CGImage } }
    var isPaperDrawn: Bool { paper.contents != nil }
    var plateFrame: CGRect { plate.frame }
    var plateAlpha: CGFloat { plate.alpha }
    var outlineIsDashed: Bool { outline.lineDashPattern != nil }
    var outlineWidth: CGFloat { outline.lineWidth }
    var outlineColour: UIColor? { outline.strokeColor.map(UIColor.init(cgColor:)) }
    var paperFillColour: UIColor? { paperFill.backgroundColor.map(UIColor.init(cgColor:)) }
}
