import UIKit

/// Clears the highlight a pointer or a hovering Apple Pencil leaves on a control when a card or a sheet comes up over it.
/// The control is never told that the pointer has gone, so its highlight stays up; the window is always told.
@MainActor
final class HoverKeeper: NSObject, UIGestureRecognizerDelegate {
    static let shared = HoverKeeper()
    private var observer: NSObjectProtocol?

    /// Nothing hovers over an iPhone, and the Mac draws no highlights.
    func start() {
        guard observer == nil, !Device.isPhone, !Device.isMac else { return }
        observer = NotificationCenter.default.addObserver(forName: UIWindow.didBecomeVisibleNotification, object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.watchWindows() }
        }
        watchWindows()
    }

    private func watchWindows() {
        for window in AppearanceKeeper.windows where window.gestureRecognizers?.contains(where: { $0 is HoverWatch }) != true {
            let watch = HoverWatch(target: self, action: #selector(hovered))
            watch.cancelsTouchesInView = false
            watch.delegate = self
            window.addGestureRecognizer(watch)
        }
    }

    @objc private func hovered(_ watch: HoverWatch) {
        guard let window = watch.view as? UIWindow else { return }
        let stale = watch.stale(in: window.screens, leaving: watch.state == .ended || watch.state == .cancelled)
        for screen in stale { screen.viewIfLoaded.map(Self.clear) }
    }

    /// Turning a pointer interaction off takes its highlight down. `invalidate()` leaves one that is under a card up.
    static func clear(_ view: UIView) {
        for case let pointer as UIPointerInteraction in view.interactions where pointer.isEnabled {
            pointer.isEnabled = false
            pointer.isEnabled = true
        }
        view.subviews.forEach(clear)
    }

    func gestureRecognizer(_ one: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

/// Follows what hovers over a window, and what was in front when it last did.
final class HoverWatch: UIHoverGestureRecognizer {
    private weak var front: UIViewController?
    private var depth = 0
    private var changed = false

    /// The screens whose highlights are to be cleared: those just covered, and all of them as the pointer leaves if
    /// anything has opened or closed since it last left. `screens` run from the back to the front.
    func stale(in screens: [UIViewController], leaving: Bool) -> [UIViewController] {
        var covered = false
        if screens.last !== front {
            covered = screens.count > depth
            front = screens.last
            depth = screens.count
            changed = true
        }
        if leaving, changed {
            changed = false
            return screens
        }
        return covered ? screens.dropLast() : []
    }
}

private extension UIWindow {
    /// The window's own screen and everything presented over it, from the back to the front.
    var screens: [UIViewController] {
        Array(sequence(first: rootViewController, next: { $0?.presentedViewController }).prefix { $0 != nil }.compactMap(\.self))
    }
}
