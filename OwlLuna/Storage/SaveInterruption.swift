#if DEBUG
import UIKit
import PencilKit
import os

/// Debug only: named points in a save where the saving benchmarks kill the app, as iPadOS ends one, or copy the files.
enum SaveInterruption {
    enum Point: String, CaseIterable, Sendable {
        case beforeInk = "before-ink"
        case afterFirstInk = "after-first-ink"
        case beforeManifest = "before-manifest"
        case afterManifestBackup = "after-manifest-backup"
        case afterManifest = "after-manifest"
    }

    private struct State {
        var inkSaves = 0
        var armed = false
        var observer: (@Sendable (Point, URL) -> Void)?
    }

    private static let state = OSAllocatedUnfairLock(initialState: State())
    private static let killPoint = LaunchOptions.value("-benchKillSave").flatMap(Point.init(rawValue:))
    private static let killOnSave = LaunchOptions.value("-benchKillOnSave").flatMap(Int.init) ?? 2
    /// Edits wait for a flush (going to the background, closing), so a benchmark knows which save holds them.
    static let holdsSaves = LaunchOptions.arguments.contains("-benchHoldSaves")
    private static let reports = LaunchOptions.arguments.contains("-benchSaveReport")

    /// Unit benches: `observer` sees every point of every save until it is set back to nil.
    static func observe(_ observer: (@Sendable (Point, URL) -> Void)?) {
        state.withLock { $0.observer = observer }
    }

    /// A save with `inkPages` pages of ink is starting; the one numbered `-benchKillOnSave` is killed at `-benchKillSave`.
    @MainActor static func saveStarting(inkPages: Int) {
        saveStarted = ContinuousClock.now
        guard killPoint != nil, inkPages > 0 else { return }
        state.withLock { state in
            state.inkSaves += 1
            state.armed = state.inkSaves == killOnSave
        }
    }

    static func reached(_ point: Point, package: URL) {
        let (observer, armed) = state.withLock { ($0.observer, $0.armed) }
        observer?(point, package)
        guard armed, point == killPoint else { return }
        print("BENCH-KILL \(point.rawValue)")
        kill(getpid(), SIGKILL)
    }

    // MARK: Report

    @MainActor private static var label: UILabel?
    @MainActor private static var window: UIWindow?
    @MainActor private static var sequence = 0
    @MainActor private static var opens = 0
    @MainActor private static var saves = 0
    @MainActor private static var saveStarted: ContinuousClock.Instant?
    @MainActor private static var lastSaveMs: Double?
    @MainActor private static var noticesAtOpen: [String] = []
    @MainActor private static var openBeganAt: ContinuousClock.Instant?
    @MainActor private static var closeBeganAt: ContinuousClock.Instant?
    /// Times the app measures itself, shown with the report: `openToInkMs` and `backToGoneMs` (the latest, with the counts `inks` and `closes`),
    /// and `launchToLoadedMs` for the first notebook opened in this process.
    @MainActor private static var timings: [String: Any] = [:]
    @MainActor private static var lastReport: [String: Any] = [:]

    /// When the kernel started this process, in seconds since 1970.
    private static let processStart: TimeInterval = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return Date.now.timeIntervalSince1970 }
        let start = info.kp_proc.p_un.__p_starttime
        return TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000
    }()

    private static func milliseconds(since start: ContinuousClock.Instant) -> Double {
        let took = (ContinuousClock.now - start).components
        return Double(took.seconds) * 1000 + Double(took.attoseconds) / 1e15
    }

    /// The notebook was tapped in the library, or the app opened the one it had open.
    @MainActor static func openBegan() {
        guard reports else { return }
        openBeganAt = .now
    }

    /// The first page's ink is on screen.
    @MainActor static func firstInkShown() {
        guard reports, let began = openBeganAt else { return }
        openBeganAt = nil
        record("openToInkMs", milliseconds(since: began), counting: "inks")
    }

    /// Back, or another way of closing, started the editor's save and close.
    @MainActor static func closeBegan() {
        guard reports else { return }
        closeBeganAt = .now
    }

    /// The editor's view has left the screen.
    @MainActor static func editorGone() {
        guard reports, let began = closeBeganAt else { return }
        closeBeganAt = nil
        record("backToGoneMs", milliseconds(since: began), counting: "closes")
    }

    @MainActor private static func record(_ key: String, _ ms: Double, counting count: String) {
        timings[key] = ms
        timings[count] = (timings[count] as? Int ?? 0) + 1
        showReport()
    }

    @MainActor private static func showReport() {
        guard !lastReport.isEmpty else { return }
        var report = lastReport
        report.merge(timings) { _, new in new }
        guard let data = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]) else { return }
        show(String(decoding: data, as: UTF8.self))
    }

    @MainActor static func opened(_ document: NotebookDocument) {
        guard reports else { return }
        opens += 1
        noticesAtOpen = document.notices.map(\.message)
        Task { @MainActor [weak document] in
            var phase = "opened"
            while let open = document {
                await publish(open, phase: phase)
                phase = "live"
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    @MainActor static func saved(_ document: NotebookDocument) {
        state.withLock { $0.armed = false }
        guard reports else { return }
        saves += 1
        if let saveStarted {
            let took = (ContinuousClock.now - saveStarted).components
            lastSaveMs = Double(took.seconds) * 1000 + Double(took.attoseconds) / 1e15
        }
        Task { await publish(document, phase: "saved") }
    }

    @MainActor private static func publish(_ document: NotebookDocument, phase: String) async {
        var drawings: [PKDrawing] = []
        for page in document.pages { drawings.append(await document.ink(page.id)) }
        if timings["launchToLoadedMs"] == nil { timings["launchToLoadedMs"] = (Date.now.timeIntervalSince1970 - processStart) * 1000 }
        var pages: [[String: Any]] = []
        for (page, drawing) in zip(document.pages, drawings) {
            let marks = drawing.strokes.map { stroke in
                let box = stroke.renderBounds
                return "\(Int(box.minX.rounded())),\(Int(box.minY.rounded())),\(Int(box.width.rounded())),\(Int(box.height.rounded())),\(stroke.path.count)"
            }
            pages.append(["id": page.id.uuidString, "strokes": marks.count, "unique": Set(marks).count,
                          "sig": NotebookPackage.hash(Data(marks.joined(separator: ";").utf8)), "damaged": document.damagedPages.contains(page.id)])
        }
        sequence += 1
        var report: [String: Any] = ["seq": sequence, "phase": phase, "opens": opens, "saves": saves, "title": document.title,
                                     "unsaved": document.hasUnsavedChanges, "pages": pages, "notices": noticesAtOpen,
                                     "quarantined": await document.package.quarantinedFiles()]
        if let lastSaveMs { report["lastSaveMs"] = lastSaveMs }
        report["inkSaves"] = state.withLock { $0.inkSaves }
        lastReport = report
        showReport()
    }

    @MainActor private static func show(_ text: String) {
        if label == nil {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(x: 0, y: 0, width: 2, height: 2)
            window.windowLevel = .alert + 1
            window.isUserInteractionEnabled = false
            window.rootViewController = UIViewController()
            let label = UILabel(frame: window.bounds)
            label.isAccessibilityElement = true
            label.accessibilityIdentifier = "bench.saveReport"
            label.accessibilityLabel = "Save report"
            window.rootViewController?.view.addSubview(label)
            window.isHidden = false
            self.window = window
            self.label = label
        }
        label?.accessibilityValue = text
    }
}
#endif
