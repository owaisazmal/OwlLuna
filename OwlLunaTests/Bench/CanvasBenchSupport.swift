import XCTest
import PencilKit
@testable import OwlLuna

/// An editor on a notebook in a test window the size of an 11-inch iPad, for the canvas benchmarks.
@MainActor
struct BenchEditor {
    let document: NotebookDocument
    let session: EditorSession
    let controller: PageStackController
    let window: UIWindow

    static let windowSize = CGSize(width: 834, height: 1194)

    static func open(_ id: UUID, root: StorageRoot, in testCase: XCTestCase) async throws -> BenchEditor {
        let document = try await NotebookDocument.open(id, root: root)
        document.saveDelay = .seconds(600)
        let session = EditorSession(document: document)
        let controller = PageStackController(session: session)
        session.canvas = controller
        // Light whatever the device wears, so ink is dark on the white the pixel checks compare against.
        let appearance = UserDefaults.standard.object(forKey: SettingsKey.appearance)
        UserDefaults.standard.set(AppAppearance.light.rawValue, forKey: SettingsKey.appearance)
        testCase.addTeardownBlock { UserDefaults.standard.set(appearance, forKey: SettingsKey.appearance) }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: windowSize)
        window.makeKeyAndVisible()
        window.overrideUserInterfaceStyle = .light
        testCase.addTeardownBlock { @MainActor in window.isHidden = true }
        var shown = false
        controller.onFirstInk = { _ in shown = true }
        window.rootViewController = controller
        controller.view.layoutIfNeeded()
        let deadline = Date.now.addingTimeInterval(20)
        while !shown, Date.now < deadline { await BenchEditor.pause(0.02) }
        XCTAssertTrue(shown, "the first page's ink is drawn")
        await pause(0.3)
        return BenchEditor(document: document, session: session, controller: controller, window: window)
    }

    var scrollView: UIScrollView {
        get throws { try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first) }
    }

    /// Async tests run as a main-queue job, so sleeping is how the main run loop gets to run.
    static func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// Adds `stroke` to a page's canvas as one undo step, through the same delegate call a drawn stroke makes.
    func write(_ stroke: PKStroke, onPage index: Int) throws {
        let canvas = try XCTUnwrap(controller.canvas(forPage: index))
        let delegate = canvas.delegate
        canvas.delegate = nil
        var drawing = canvas.drawing
        drawing.strokes.append(stroke)
        canvas.drawing = drawing
        canvas.delegate = delegate
        document.undoManager.beginUndoGrouping()
        delegate?.canvasViewDrawingDidChange?(canvas)
        document.undoManager.endUndoGrouping()
    }
}

/// What a stroke is, for telling whether two lists of strokes are the same: points, ends, date and ink.
struct StrokeSignature: Hashable, CustomStringConvertible {
    let points: Int
    let first: [Int]
    let last: [Int]
    let created: Int64
    let ink: String

    init(_ stroke: PKStroke) {
        let path = stroke.path
        let round = { (p: CGPoint) -> [Int] in
            let q = p.applying(stroke.transform)
            return [Int((q.x * 10).rounded()), Int((q.y * 10).rounded())]
        }
        points = path.count
        first = path.first.map { round($0.location) } ?? []
        last = path.last.map { round($0.location) } ?? []
        created = Int64((path.creationDate.timeIntervalSinceReferenceDate * 1000).rounded())
        ink = stroke.ink.inkType.rawValue
    }

    static func of(_ drawing: PKDrawing?) -> [StrokeSignature] { (drawing?.strokes ?? []).map(StrokeSignature.init) }

    var description: String { "\(points) points from \(first) to \(last)" }
}

/// The longest interval between main-thread timer ticks: how long the main thread was unavailable.
@MainActor
final class BenchGapMonitor {
    private(set) var longest: CFTimeInterval = 0
    private(set) var gaps: [CFTimeInterval] = []
    private var last = CACurrentMediaTime()
    private var timer: Timer?

    func start() {
        reset()
        timer = Timer.scheduledTimer(withTimeInterval: 0.002, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func reset() {
        longest = 0
        gaps = []
        last = CACurrentMediaTime()
    }

    /// Runs `work` without counting its time as a block: for the bench's own snapshots.
    func excluding<T>(_ work: () throws -> T) rethrows -> T {
        tick()
        defer { last = CACurrentMediaTime() }
        return try work()
    }

    func stop() {
        tick()
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let gap = now - last
        longest = max(longest, gap)
        if gap > 0.05 { gaps.append(gap) }
        last = now
    }
}

@MainActor
enum BenchHost {
    static var conditions: [String: String] {
        ["window": "\(Int(BenchEditor.windowSize.width))x\(Int(BenchEditor.windowSize.height)) pt"]
    }
}
