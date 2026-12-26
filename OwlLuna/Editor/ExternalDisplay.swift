import UIKit

extension Notification.Name {
    static let owlLunaExternalDisplayChanged = Notification.Name("owlLunaExternalDisplayChanged")
}

enum LaserEvent {
    /// Where the laser is on the presented page, in the page's points.
    case began(CGPoint), moved(CGPoint)
    case ended, cleared
}

/// A line while it is drawn, in the page's points. It stands in for the ink until a picture of the page holds that.
enum InkTraceEvent {
    case began(color: UIColor, width: CGFloat)
    case moved([CGPoint])
    case ended, dropped
    /// The ink of the lines ended so far is on the page.
    case landed
}

/// A line through the points of a touch, curved as PencilKit curves the stroke: a B-spline with the points as its controls.
struct InkTrace {
    private let settled = CGMutablePath()
    private var last: (before: CGPoint, point: CGPoint)?

    mutating func add(_ point: CGPoint) {
        guard let (b, c) = last else {
            settled.move(to: point)
            last = (point, point)
            return
        }
        settled.addCurve(to: CGPoint(x: (b.x + 4 * c.x + point.x) / 6, y: (b.y + 4 * c.y + point.y) / 6),
                         control1: CGPoint(x: (2 * b.x + c.x) / 3, y: (2 * b.y + c.y) / 3),
                         control2: CGPoint(x: (b.x + 2 * c.x) / 3, y: (b.y + 2 * c.y) / 3))
        last = (c, point)
    }

    /// The curve so far, and on to where the touch is.
    var path: CGPath {
        guard let last, let path = settled.mutableCopy() else { return settled }
        path.addLine(to: last.point)
        return path
    }
}

/// Where a page sits on the second screen so that the part showing on the iPad fills it.
enum PresentationStage {
    /// The part of `page` to show while the iPad shows `seen`: as much of the page as fits there, kept on the page as the pages scroll by.
    static func part(of page: CGRect, seen: CGRect) -> CGRect {
        let width = min(seen.width, page.width), height = min(seen.height, page.height)
        return CGRect(x: min(max(seen.minX, page.minX), page.maxX - width), y: min(max(seen.minY, page.minY), page.maxY - height),
                      width: width, height: height)
    }

    /// `viewport` is the part of the page to show, as fractions of the page. The result is the whole page's frame.
    static func pageFrame(pageSize: CGSize, viewport: CGRect, in bounds: CGSize) -> CGRect {
        guard pageSize.width > 0, pageSize.height > 0, bounds.width > 0, bounds.height > 0 else { return .zero }
        let shown = viewport.width > 0.01 && viewport.height > 0.01 ? viewport : CGRect(x: 0, y: 0, width: 1, height: 1)
        let scale = min(bounds.width / (shown.width * pageSize.width), bounds.height / (shown.height * pageSize.height))
        let size = CGSize(width: pageSize.width * scale, height: pageSize.height * scale)
        return CGRect(x: bounds.width / 2 - shown.midX * size.width, y: bounds.height / 2 - shown.midY * size.height, width: size.width, height: size.height)
    }

    /// How wide to render a page for a screen of `pixels`: what fits, or twice that for zooming in, within a sensible memory budget.
    static func renderWidth(pageSize: CGSize, pixels: CGSize, zooms: Bool = true) -> CGFloat {
        guard pageSize.width > 0, pageSize.height > 0 else { return 1 }
        let fit = min(pixels.width / pageSize.width, pixels.height / pageSize.height)
        let budget = (12_000_000 / (pageSize.width * pageSize.height)).squareRoot()
        return (pageSize.width * min(fit * (zooms ? 2 : 1), budget)).rounded()
    }
}

/// A screen the iPad is plugged into or sending to. OwlLuna takes it over while a notebook is presented, or is open with
/// Second Screen set to the page: then it shows the page, and nothing else. The rest of the time it is left to mirror the iPad.
@MainActor
@Observable
final class ExternalDisplay {
    static let shared = ExternalDisplay()

    /// True while a page is on the second screen.
    private(set) var isShowing = false
    @ObservationIgnored private var scenes: [UIWindowScene] = []
    @ObservationIgnored private var window: UIWindow?
    @ObservationIgnored private var stage: PresentationStageController?
    @ObservationIgnored private weak var presenter: AnyObject?
    @ObservationIgnored private var isPresenting = false
    @ObservationIgnored private var isBlank = false
    @ObservationIgnored private var handingBack: Task<Void, Never>?

    /// No editor has the screen.
    var isFree: Bool { presenter == nil }

    func connect(_ scene: UIWindowScene) {
        guard !scenes.contains(scene) else { return }
        scenes.append(scene)
        if presenter != nil { open() }
    }

    func disconnect(_ scene: UIScene) {
        scenes.removeAll { $0 === scene }
        if window?.windowScene === scene || window?.windowScene == nil {
            close()
            if presenter != nil { open() }
        }
    }

    /// The pixels the page is rendered for, or nil when there is no second screen to show it on.
    func pixelSize(for presenter: AnyObject) -> CGSize? {
        guard presenter === self.presenter, let stage, let scene = window?.windowScene else { return nil }
        let scale = scene.screen.scale
        return CGSize(width: stage.view.bounds.width * scale, height: stage.view.bounds.height * scale)
    }

    /// Gives the screen to `presenter`. One that is `presenting` keeps it from an editor that only shows its page there.
    func begin(for presenter: AnyObject, presenting: Bool) {
        guard presenter === self.presenter || isFree || presenting || !isPresenting else { return }
        handingBack?.cancel()
        self.presenter = presenter
        isPresenting = presenting
        open()
    }

    /// `lingering` leaves the page up for a moment, so going from one notebook to another doesn't flash the iPad between them.
    func end(for presenter: AnyObject, lingering: Bool = false) {
        guard presenter === self.presenter else { return }
        self.presenter = nil
        isPresenting = false
        guard lingering, window != nil else { return close() }
        handingBack = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled, let self, isFree else { return }
            close()
        }
        NotificationCenter.default.post(name: .owlLunaExternalDisplayChanged, object: nil)
    }

    /// `rect` is the part of the page the picture shows, in the page's points, and `landed` the last traced line that is in it.
    func show(_ image: UIImage, of page: UUID, rect: CGRect, landed: Int, by presenter: AnyObject) {
        guard presenter === self.presenter else { return }
        stage?.show(image, of: page, rect: rect, landed: landed)
    }

    /// The part of the page to fill the screen with, in the page's points. Nil shows all that is pictured.
    func setViewport(_ viewport: CGRect?, of page: UUID, by presenter: AnyObject) {
        guard presenter === self.presenter else { return }
        stage?.setViewport(viewport, of: page)
    }

    /// Leaves the screen black, as for a notebook that is locked.
    func setBlank(_ blank: Bool, by presenter: AnyObject) {
        guard presenter === self.presenter else { return }
        isBlank = blank
        stage?.isBlank = blank
    }

    func trace(_ event: InkTraceEvent, on page: UUID, by presenter: AnyObject) {
        guard presenter === self.presenter else { return }
        stage?.trace(event, on: page)
    }

    /// The last traced line whose ink is on the page.
    func landedTrace(for presenter: AnyObject) -> Int { presenter === self.presenter ? stage?.landed ?? 0 : 0 }

    func laser(_ event: LaserEvent, color: UIColor, by presenter: AnyObject) {
        guard presenter === self.presenter else { return }
        stage?.laser(event, color: color)
    }

    private func open() {
        guard window == nil else { return }
        let stage = PresentationStageController()
        let window: UIWindow
        if let scene = scenes.first {
            window = UIWindow(windowScene: scene)
        } else {
            #if DEBUG
            guard let inset = SecondScreenInset.window() else { return }
            window = inset
            #else
            return
            #endif
        }
        stage.isBlank = isBlank
        window.rootViewController = stage
        window.isHidden = false
        self.window = window
        self.stage = stage
        isShowing = true
        NotificationCenter.default.post(name: .owlLunaExternalDisplayChanged, object: nil)
    }

    private func close() {
        window?.isHidden = true
        window = nil
        stage = nil
        guard isShowing else { return }
        isShowing = false
        NotificationCenter.default.post(name: .owlLunaExternalDisplayChanged, object: nil)
    }
}

final class ExternalDisplaySceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        ExternalDisplay.shared.connect(scene)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        ExternalDisplay.shared.disconnect(scene)
    }
}

/// What the audience sees: the page on black, the line being drawn, and the laser.
final class PresentationStageController: UIViewController {
    private let pageView = UIImageView()
    private let trail = LaserTrailView()
    /// Holds the traced lines in the page's points.
    private let traceLayer = CALayer()
    private var traces: [(number: Int, line: InkTrace, layer: CAShapeLayer)] = []
    private var traceCount = 0, ended = 0
    private(set) var landed = 0
    private var shown: (page: UUID, rect: CGRect)?
    private var viewport: (page: UUID, rect: CGRect?)?
    var isBlank = false {
        didSet {
            guard isBlank != oldValue else { return }
            loadViewIfNeeded()
            pageView.isHidden = isBlank
            trail.clear()
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.clipsToBounds = true
        view.accessibilityIdentifier = "presentation.stage"
        pageView.contentMode = .scaleToFill
        pageView.clipsToBounds = true
        pageView.accessibilityIdentifier = "presentation.stage.page"
        view.addSubview(pageView)
        traceLayer.anchorPoint = .zero
        pageView.layer.addSublayer(traceLayer)
        trail.frame = view.bounds
        trail.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(trail)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // A dot sized for a tablet at arm's length is lost on a projector.
        trail.weight = max(1, min(view.bounds.width, view.bounds.height) / 480)
        place()
    }

    func show(_ image: UIImage, of page: UUID, rect: CGRect, landed: Int) {
        loadViewIfNeeded()
        dropTraces { page != shown?.page || $0 <= landed }
        shown = (page, rect)
        pageView.image = image
        place()
    }

    /// Waits for the page's picture when that isn't up yet.
    func setViewport(_ rect: CGRect?, of page: UUID) {
        if let viewport, viewport == (page, rect) { return }
        viewport = (page, rect)
        place()
    }

    private func place() {
        guard isViewLoaded, let shown, shown.rect.width > 0, shown.rect.height > 0 else { return }
        let rect = shown.rect, part = viewport?.page == shown.page ? viewport?.rect ?? rect : rect
        let frame = PresentationStage.pageFrame(pageSize: rect.size, viewport: CGRect(
            x: (part.minX - rect.minX) / rect.width, y: (part.minY - rect.minY) / rect.height,
            width: part.width / rect.width, height: part.height / rect.height), in: view.bounds.size)
        pageView.frame = frame
        let scale = frame.width / rect.width
        CATransaction.withoutActions {
            traceLayer.setAffineTransform(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: -rect.minX * scale, ty: -rect.minY * scale))
        }
    }

    func laser(_ event: LaserEvent, color: UIColor) {
        loadViewIfNeeded()
        guard !isBlank, let shown, shown.rect.width > 0 else { return trail.clear() }
        trail.color = color
        let frame = pageView.frame, scale = frame.width / shown.rect.width
        func onScreen(_ point: CGPoint) -> CGPoint {
            CGPoint(x: frame.minX + (point.x - shown.rect.minX) * scale, y: frame.minY + (point.y - shown.rect.minY) * scale)
        }
        switch event {
        case .began(let point): trail.begin(at: onScreen(point))
        case .moved(let point): trail.move(to: onScreen(point))
        case .ended: trail.end()
        case .cleared: trail.clear()
        }
    }

    // MARK: The line being drawn

    func trace(_ event: InkTraceEvent, on page: UUID) {
        switch event {
        case .began(let color, let width):
            traceCount += 1
            guard page == shown?.page else { return }
            let line = CAShapeLayer()
            line.fillColor = nil
            line.strokeColor = color.cgColor
            line.lineWidth = width
            line.lineCap = .round
            line.lineJoin = .round
            traceLayer.addSublayer(line)
            traces.append((traceCount, InkTrace(), line))
        case .moved(let points):
            guard let index = traces.indices.last, traces[index].number == traceCount, ended < traceCount else { return }
            for point in points { traces[index].line.add(point) }
            CATransaction.withoutActions { traces[index].layer.path = traces[index].line.path }
        case .ended:
            ended = traceCount
            // A touch that left no ink behind takes its line with it.
            let number = traceCount
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.5))
                guard let self, landed < number else { return }
                dropTraces { $0 == number }
            }
        case .dropped:
            ended = traceCount
            dropTraces { $0 == traceCount }
        case .landed:
            landed = ended
        }
    }

    private func dropTraces(_ isDone: (Int) -> Bool) {
        CATransaction.withoutActions {
            for trace in traces where isDone(trace.number) { trace.layer.removeFromSuperlayer() }
        }
        traces.removeAll { isDone($0.number) }
    }

    /// How many lines stand in for ink now (for tests).
    var standIns: Int { traces.count }
}
