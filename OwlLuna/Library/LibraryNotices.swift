import SwiftUI

extension View {
    /// Tells what went wrong in the library over this screen while it is in front: a notice from underneath would take an open notebook away.
    func libraryNotices(_ window: EditorWindow, _ desk: IncomingPDFDesk, active: Bool) -> some View {
        modifier(LibraryNotices(window: window, desk: desk, active: active))
    }
}

private struct LibraryNotices: ViewModifier {
    @Bindable var window: EditorWindow
    let desk: IncomingPDFDesk
    let active: Bool
    @Environment(LibraryStore.self) private var store
    @Environment(FlashcardLibrary.self) private var flashcards
    @State private var front = FrontSpot()

    /// What is coming in on the shelf, into a notebook, and as files of notebooks.
    private var imports: [PDFImportRun] { [window.shelfImport, desk.run, desk.notebookRun].compactMap(\.self) }

    private var hasNews: Bool {
        window.quickNoteError != nil || window.journalError != nil || window.shelfError != nil || store.lastError != nil
            || flashcards.lastError != nil || imports.contains(where: \.isAsking)
    }

    private var isOut: Bool { active && window.toldOver == ObjectIdentifier(front) }

    func body(content: Content) -> some View {
        content
            .background { FrontProbe(spot: front) }
            .background { ForEach(imports) { imported($0) } }
            .notice("The note couldn't be created", message: told($window.quickNoteError))
            .notice("The journal couldn't be created", message: told($window.journalError))
            .notice("Something went wrong", message: told($window.shelfError),
                    told(Binding(get: { store.lastError }, set: { _ in store.clearError() })),
                    told(Binding(get: { flashcards.lastError }, set: { _ in flashcards.clearError() })))
            .task(id: active && hasNews) { await tellOnceInFront() }
            .onChange(of: active && hasNews) { if !$1 { leave() } }
            .onDisappear(perform: leave)
            .onReceive(NotificationCenter.default.publisher(for: UIScene.didDisconnectNotification)) { note in
                // With the window gone nobody can type the password.
                if (note.object as? UIScene)?.session.persistentIdentifier == window.scene { imports.forEach { $0.answer(nil) } }
            }
    }

    /// A notice that goes along with its screen hasn't been answered, and is told again on the next.
    private func told(_ message: Binding<String?>) -> Binding<String?> {
        Binding(get: { isOut ? message.wrappedValue : nil }, set: { if !front.isLeaving { message.wrappedValue = $0 } })
    }

    private func imported(_ run: PDFImportRun) -> some View {
        Color.clear.pdfImportNotices(run, isOut: isOut) {
            if front.isLeaving { return }
            if window.shelfImport === run { window.shelfImport = nil }
            desk.endRun(run)
        }
    }

    /// A sheet or a card that is up is finished with first.
    private func tellOnceInFront() async {
        guard active, hasNews else { return }
        while !front.isFront {
            try? await Task.sleep(for: .milliseconds(250))
            if Task.isCancelled { return }
        }
        window.toldOver = ObjectIdentifier(front)
    }

    private func leave() {
        if window.toldOver == ObjectIdentifier(front) { window.toldOver = nil }
    }
}
