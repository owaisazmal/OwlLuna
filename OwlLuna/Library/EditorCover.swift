import SwiftUI
import UIKit.UIGestureRecognizerSubclass

extension View {
    /// The editor over the library. It closes itself by clearing `open` once saved; taken down any other way, it is saved on the way out.
    func editorCover<Editor: View>(_ open: Binding<OpenNotebook?>, enabled: Bool, window: EditorWindow,
                                   @ViewBuilder editor: @escaping (OpenNotebook) -> Editor) -> some View {
        modifier(EditorCover(open: open, enabled: enabled, window: window, editor: editor))
    }
}

private struct EditorCover<Editor: View>: ViewModifier {
    @Binding var open: OpenNotebook?
    let enabled: Bool
    let window: EditorWindow
    @ViewBuilder let editor: (OpenNotebook) -> Editor
    @Environment(LibraryStore.self) private var store
    @Environment(AppModel.self) private var app: AppModel?
    @State private var puttingAway = false

    func body(content: Content) -> some View {
        content.fullScreenCover(item: Binding(get: { enabled && !puttingAway ? open : nil }, set: { if $0 == nil { takenDown() } else { open = $0 } })) { item in
            editor(item).background(OutgoingSheetGuard())
        }
        .task(id: app?.phase == .ready) { await warmUp() }
        .onChange(of: open != nil) { _, opening in if opening { EditorWarmUp.start() } }
    }

    /// The first open is readied once the library has sat for a moment, or alongside a notebook that is already opening.
    private func warmUp() async {
        guard app?.phase != .starting else { return }
        if open == nil { try? await Task.sleep(for: .milliseconds(500)) }
        if !Task.isCancelled { EditorWarmUp.start() }
    }

    /// The library is back once what the editor had open is saved, and opens nothing meanwhile.
    private func takenDown() {
        guard enabled, let shown = open, !puttingAway else { return }
        puttingAway = true
        Task {
            await window.putAwayEverything(shown: shown.id, store: store)
            puttingAway = false
            open = nil
        }
    }
}

extension EditorWindow {
    /// Saves and closes every notebook the window's editor had open, with no editor left to ask, as when a window closes.
    func putAwayEverything(shown: UUID, store: LibraryStore) async {
        let ids = [shown, selected, beside?.id].compactMap { $0 }
        if let linkReturn, ids.contains(linkReturn.destination) { self.linkReturn = nil }
        var documents = park()
        for id in ids {
            guard let document = DocumentRegistry.shared.document(for: id), !documents.contains(where: { $0 === document }) else { continue }
            documents.append(document)
        }
        for document in documents { await EditorScreen.putAway(document, store: store) }
    }
}

/// Keeps a tap beside a leaving sheet from becoming a second dismiss, which UIKit holds until the sheet has gone and then spends on the cover.
private struct OutgoingSheetGuard: UIViewRepresentable {
    func makeUIView(context: Context) -> OutgoingSheetWatch { OutgoingSheetWatch() }
    func updateUIView(_ view: OutgoingSheetWatch, context: Context) {}
}

/// Taps on the presentations' own views, such as a sheet's dimming or grabber, wait for its look, which swallows them while something presented is leaving.
final class OutgoingSheetWatch: UIView, UIGestureRecognizerDelegate {
    let look = LiftLook()
    private weak var lookingAt: UIWindow?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        look.delegate = self
        look.cancelsTouchesInView = false
        look.delaysTouchesEnded = false
        look.swallows = { [weak self] in self?.somethingLeaving ?? false }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        lookingAt?.removeGestureRecognizer(look)
        lookingAt = window
        window?.addGestureRecognizer(look)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool { isChrome(touch.view) }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        other is UITapGestureRecognizer && isChrome(other.view)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    private var shown: [UIViewController] {
        var shown: [UIViewController] = []
        var next = window?.rootViewController
        while let controller = next {
            shown.append(controller)
            next = controller.presentedViewController
        }
        return shown
    }

    /// Something presented in this window, the cover or anything over it, is on its way out.
    var somethingLeaving: Bool { shown.contains { $0.isBeingDismissed } }

    /// Not inside anything presented: the dimming round a sheet, its grabber.
    func isChrome(_ view: UIView?) -> Bool {
        guard let view, let window, view.window === window else { return false }
        return !shown.contains { $0.viewIfLoaded.map(view.isDescendant(of:)) ?? false }
    }
}

/// Follows a touch on the presentations' own views and, as it lifts, swallows it or gives way. It takes nothing from anyone else.
final class LiftLook: UIGestureRecognizer {
    var swallows: () -> Bool = { false }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        state = swallows() ? .ended : .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}
