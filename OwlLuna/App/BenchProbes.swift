import UIKit
import PencilKit

#if DEBUG || BENCH
/// `-benchProbes`: when a cold launch or a return is ready for ink and has its first stroke on disk, shown as JSON in `bench.startWriting.phases`.
/// A cold launch's marks are also printed as a `BENCH-LAUNCH` line once it is ready, for launches timed with no test attached.
@MainActor
final class BenchProbes: NSObject {
    static let shared = BenchProbes()
    static let isOn = LaunchOptions.arguments.contains("-benchProbes")

    private struct Record {
        let kind: String
        let sequence: Int
        /// Seconds since 1970: the process's start for a cold launch, the move to the foreground for a return.
        let start: TimeInterval
        var marks: [String: Double] = [:]
        var stroke: (date: Date, file: URL)?
    }

    private var record: Record?
    private var sequence = 0
    private var link: CADisplayLink?
    private var shown = false
    private var launchPrinted = false
    private var wentAway = false
    private var window: UIWindow?
    private var label: UILabel?

    static func start() {
        guard isOn else { return }
        shared.begin("cold", at: processStart())
        shared.mark("didFinishLaunching")
        for (name, action) in [(UIApplication.didEnterBackgroundNotification, #selector(wentToBackground)),
                               (UIApplication.willEnterForegroundNotification, #selector(cameBack))] {
            NotificationCenter.default.addObserver(shared, selector: action, name: name, object: nil)
        }
    }

    /// The library has its notebooks or the editor is on screen: the next frame is the first one worth looking at.
    static func shownSomething() {
        guard isOn else { return }
        phase(shared.shown ? "editorAppeared" : "startReturned")
        shared.shown = true
    }

    /// A step of a cold launch's startup was passed; only the first time counts.
    static func phase(_ name: String) {
        guard isOn, shared.record?.kind == "cold" else { return }
        shared.mark(name)
    }

    static func readyForInk() {
        guard isOn else { return }
        shared.mark("editorReady")
    }

    static func touchDown() {
        guard isOn else { return }
        shared.mark("touchDown")
    }

    /// The first stroke since the record began has ended: from here the page's ink file is watched until it holds it.
    static func strokeEnded(_ stroke: @autoclosure () -> PKStroke?, file: @autoclosure () -> URL) {
        guard isOn, var record = shared.record, record.stroke == nil, record.marks["touchDown"] != nil, let stroke = stroke() else { return }
        let file = file()
        record.stroke = (stroke.path.creationDate, file)
        shared.record = record
        shared.mark("strokeEnd")
        let sequence = record.sequence, date = stroke.path.creationDate
        Task.detached(priority: .utility) {
            let kept = await watch(file, for: date)
            await MainActor.run { shared.finish(sequence, kept: kept) }
        }
    }

    private func begin(_ kind: String, at start: TimeInterval) {
        sequence += 1
        record = Record(kind: kind, sequence: sequence, start: start)
        link?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard shown || record?.kind == "return" else { return }
        let shownAt = Date.now.timeIntervalSince1970 + (link.targetTimestamp - CACurrentMediaTime())
        mark("firstFrame", at: shownAt)
        link.invalidate()
        self.link = nil
    }

    private func mark(_ name: String, at time: TimeInterval = Date.now.timeIntervalSince1970) {
        guard var record, record.marks[name] == nil else { return }
        record.marks[name] = (time - record.start) * 1000
        self.record = record
        if record.kind == "cold", !launchPrinted, record.marks["editorReady"] != nil, record.marks["firstFrame"] != nil {
            launchPrinted = true
            FileHandle.standardOutput.write(Data("BENCH-LAUNCH \(Self.json(record))\n".utf8))
        }
    }

    @objc private func wentToBackground() {
        wentAway = true
    }

    @objc private func cameBack() {
        guard wentAway else { return }
        wentAway = false
        begin("return", at: Date.now.timeIntervalSince1970)
    }

    private func finish(_ sequence: Int, kept: Bool) {
        guard record?.sequence == sequence else { return }
        if kept { mark("retained") }
        publish()
    }

    private func publish() {
        guard let record else { return }
        if label == nil { install() }
        label?.text = Self.json(record)
    }

    private static func json(_ record: Record) -> String {
        var fields: [String: Any] = ["kind": record.kind, "sequence": record.sequence, "retained": record.marks["retained"] != nil]
        for (name, value) in record.marks { fields[name + "Ms"] = (value * 10).rounded() / 10 }
        let data = (try? JSONSerialization.data(withJSONObject: fields, options: .sortedKeys)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    private func install() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.session.role == .windowApplication }) else { return }
        let window = UntouchedWindow(windowScene: scene)
        window.windowLevel = .alert + 2
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        let label = UILabel(frame: CGRect(x: 8, y: window.bounds.height - 64, width: 600, height: 20))
        label.autoresizingMask = [.flexibleTopMargin]
        label.font = .systemFont(ofSize: 8)
        label.alpha = 0.3
        label.accessibilityIdentifier = "bench.startWriting.phases"
        controller.view.addSubview(label)
        window.rootViewController = controller
        window.isHidden = false
        self.window = window
        self.label = label
    }

    /// Waits up to 20 s for the page's saved ink to hold the stroke drawn at `date`, reading the file again each time it changes.
    private nonisolated static func watch(_ file: URL, for date: Date) async -> Bool {
        var seen: Date?
        let deadline = Date.now.addingTimeInterval(20)
        while Date.now < deadline {
            let modified = (try? FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false)))?[.modificationDate] as? Date
            if let modified, modified != seen {
                seen = modified
                if let data = try? Data(contentsOf: file), let drawing = try? PKDrawing(data: data),
                   drawing.strokes.contains(where: { abs($0.path.creationDate.timeIntervalSince(date)) < 0.001 }) { return true }
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    /// When the kernel started this process, in seconds since 1970.
    private static func processStart() -> TimeInterval {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return Date.now.timeIntervalSince1970 }
        let start = info.kp_proc.p_un.__p_starttime
        return TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000
    }
}

private final class UntouchedWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
}
#else
enum BenchProbes {
    static func start() {}
    static func shownSomething() {}
    static func phase(_ name: String) {}
    static func readyForInk() {}
    static func touchDown() {}
    static func strokeEnded(_ stroke: @autoclosure () -> PKStroke?, file: @autoclosure () -> URL) {}
}
#endif
