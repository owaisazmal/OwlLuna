import SwiftUI

/// Holds first responder while the library is in front, so ⌘F reaches the search field and ⌘Z the library's undo.
struct SearchActivator: UIViewRepresentable {
    let isSearching: Bool
    let isCovered: Bool
    let onFind: () -> Void
    @Environment(\.libraryUndo) private var undoManager
    @Environment(AppModel.self) private var app: AppModel?

    func makeUIView(context: Context) -> ActivatorView { ActivatorView() }

    /// Acts only on changes, so ordinary library updates never move first responder.
    func updateUIView(_ view: ActivatorView, context: Context) {
        view.onFind = onFind
        view.libraryUndoManager = undoManager
        let starting = app?.phase == .starting
        let isCovered = isCovered || starting
        let justStarted = !starting && view.heldForLaunch
        view.heldForLaunch = starting
        if isCovered != view.wasCovered {
            view.wasCovered = isCovered
            view.isCovered = isCovered
            if !isCovered && justStarted {
                // Taking first responder brings up the text input system: a launch leaves it until the library has been on show
                // a moment, by when a notebook being reopened covers it.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { view.reclaimFirstResponder() }
            } else {
                DispatchQueue.main.async { if isCovered { view.resignFirstResponder() } else { view.reclaimFirstResponder() } }
            }
        }
        guard isSearching != view.wasSearching else { return }
        view.wasSearching = isSearching
        if !isSearching { DispatchQueue.main.async { view.reclaimFirstResponder() } }
    }

    final class ActivatorView: UIView {
        var onFind: (() -> Void)?
        var wasSearching = false
        var wasCovered = false
        var isCovered = false
        var heldForLaunch = false
        weak var libraryUndoManager: UndoManager?
        private lazy var front: FrontSpot = {
            let spot = FrontSpot()
            spot.view = self
            return spot
        }()

        override var canBecomeFirstResponder: Bool { !isCovered }
        override var undoManager: UndoManager? { isHeldBack ? nil : libraryUndoManager }

        /// Behind a sheet, a card or a notice nothing is looked for or undone.
        private var isHeldBack: Bool { isCovered || NoticeMark.isOut(in: window) || !front.isFront }

        override var keyCommands: [UIKeyCommand]? {
            guard !isHeldBack else { return [] }
            // Without names: the library's hidden buttons for the same keys have them, and the list of shortcuts would say each twice.
            let commands = [
                UIKeyCommand(input: "f", modifierFlags: .command, action: #selector(findRequested)),
                UIKeyCommand(input: "z", modifierFlags: .command, action: #selector(undoLibraryChange)),
                UIKeyCommand(input: "z", modifierFlags: [.command, .shift], action: #selector(redoLibraryChange)),
            ]
            for command in commands { command.wantsPriorityOverSystemBehavior = true }
            return commands
        }

        @objc private func findRequested() { if !isHeldBack { onFind?() } }

        @objc private func undoLibraryChange() { if !isHeldBack { libraryUndoManager?.undo() } }

        @objc private func redoLibraryChange() { if !isHeldBack { libraryUndoManager?.redo() } }

        override func find(_ sender: Any?) { findRequested() }

        override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
            switch action {
            case #selector(undoLibraryChange): !isHeldBack && libraryUndoManager?.canUndo == true
            case #selector(redoLibraryChange): !isHeldBack && libraryUndoManager?.canRedo == true
            default: (action == #selector(find(_:)) && !isHeldBack) || super.canPerformAction(action, withSender: sender)
            }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            NotificationCenter.default.removeObserver(self, name: UITextField.textDidEndEditingNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(textDidEndEditing(_:)), name: UITextField.textDidEndEditingNotification, object: nil)
            DispatchQueue.main.async { self.reclaimFirstResponder() }
        }

        @objc private func textDidEndEditing(_ note: Notification) {
            guard (note.object as? UIView)?.window === window else { return }
            DispatchQueue.main.async { self.reclaimFirstResponder() }
        }

        /// Takes ⌘F back once a field stops editing, unless the user has gone straight into another one.
        func reclaimFirstResponder() {
            guard !isCovered, let window else { return }
            if let field = UIResponder.current as? UIView, field is UITextInput, field.window === window { return }
            becomeFirstResponder()
        }
    }
}

/// ⌘F for when the list of places has the keys, as it has with a keyboard attached after an arrow key or a closed notebook.
struct FindKey: View {
    let onFind: () -> Void
    @State private var front = FrontSpot()

    var body: some View {
        Button("Search Library") { if front.isFront { onFind() } }
            .keyboardShortcut("f", modifiers: .command)
            .hidden()
            .accessibilityHidden(true)
            .background { FrontProbe(spot: front) }
    }
}

/// ⌘Z and ⇧⌘Z for the sheet with the list of places. Holding the keys there would take the arrows from the list.
struct LibraryUndoKeys: View {
    @Environment(\.libraryUndo) private var libraryUndo
    @State private var front = FrontSpot()

    var body: some View {
        Group {
            Button("Undo") { if front.isFront { libraryUndo?.undo() } }.keyboardShortcut("z", modifiers: .command)
            Button("Redo") { if front.isFront { libraryUndo?.redo() } }.keyboardShortcut("z", modifiers: [.command, .shift])
        }
        .hidden()
        .accessibilityHidden(true)
        .background { FrontProbe(spot: front) }
    }
}

private extension UIResponder {
    private static weak var found: UIResponder?

    /// Whatever holds first responder in the app right now.
    static var current: UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(owlLunaCaptureFirstResponder), to: nil, from: nil, for: nil)
        return found
    }

    @objc private func owlLunaCaptureFirstResponder() { UIResponder.found = self }
}
