import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Tells when a canvas can be given a drawing without costing a stroke. PencilKit drops the stroke being drawn when its
/// canvas is given a drawing, and blinks the stroke just landed when it is given one in the same pass.
@MainActor
final class CanvasRest {
    /// How long after a stroke lands its canvas may be given a drawing.
    static let pause: TimeInterval = 0.03
    /// How long after the last touch lifts, when no stroke lands for it.
    static let liftPause: TimeInterval = 0.2

    private var watches: [TouchWatch] = []
    private var work: (() -> Void)?
    private var turn = 0

    /// A touch is on one of the watched views.
    var isTouched: Bool { watches.contains { $0.isDown } }
    /// Work is waiting for the canvas to rest.
    var isWaiting: Bool { work != nil }

    /// Counts the touches on `view` as touches on the canvas: all of them, or those `counts` says could draw there.
    func watch(_ view: UIView, counting counts: ((UITouch) -> Bool)? = nil) {
        watches.removeAll { $0.view == nil }
        guard !watches.contains(where: { $0.view === view }) else { return }
        let watch = TouchWatch(counts: counts)
        watch.onChange = { [weak self] in self?.touchesChanged() }
        view.addGestureRecognizer(watch)
        watches.append(watch)
    }

    /// Runs `work` once the canvas is at rest: `pause` from now if nothing touches it by then, or else after the touches
    /// on it have lifted. Call it as a stroke lands. Work still waiting from an earlier call is replaced.
    func whenAtRest(_ work: @escaping () -> Void) {
        self.work = work
        wait(Self.pause)
    }

    /// Forgets the work that is waiting.
    func cancel() {
        work = nil
        turn += 1
    }

    private func wait(_ delay: TimeInterval) {
        turn += 1
        let mine = turn
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, turn == mine, !isTouched, let work else { return }
            self.work = nil
            self.turn += 1
            work()
        }
    }

    /// A touch landing puts the work off, and the last one lifting starts the longer wait.
    private func touchesChanged() {
        guard work != nil else { return }
        if isTouched { turn += 1 } else { wait(Self.liftPause) }
    }
}

/// Follows the touches on its view without ever recognising.
private final class TouchWatch: UIGestureRecognizer {
    private let counts: ((UITouch) -> Bool)?
    /// Every touch on the view, and those of them that count.
    private var all: Set<UITouch> = [], counted: Set<UITouch> = []
    var onChange: (() -> Void)?

    /// A touch that counts is down. One whose end was never told here is not taken for down.
    var isDown: Bool { counted.contains { $0.phase != .ended && $0.phase != .cancelled } }

    init(counts: ((UITouch) -> Bool)?) {
        self.counts = counts
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        all.formUnion(touches)
        let was = counted.count
        for touch in touches where counts?(touch) ?? true { counted.insert(touch) }
        if counted.count != was { onChange?() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { lifted(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { lifted(touches) }

    /// The watch gives up only once every touch has left the view: had it failed with a palm still down, it would not be told of the next stroke.
    private func lifted(_ touches: Set<UITouch>) {
        all.subtract(touches)
        let was = counted.count
        counted.subtract(touches)
        if all.isEmpty { state = .failed }
        if counted.count != was { onChange?() }
    }

    override func reset() {
        all.removeAll()
        guard !counted.isEmpty else { return }
        counted.removeAll()
        onChange?()
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}
