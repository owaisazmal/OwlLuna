import SwiftUI
import SwiftData

/// Opens a notebook's document and hosts the editor. One per notebook across windows: a second gives way.
struct EditorScreen: View {
    let notebookID: UUID
    var initialPageID: UUID?
    var initialPlace: EditorPlace?
    let sceneID: String?
    /// Asked before closing; returning false leaves the editor open.
    var beforeClose: (() async -> Bool)?
    let onClose: () -> Void

    @Environment(LibraryStore.self) private var store
    @Environment(WritingActivity.self) private var activity
    @Environment(AppModel.self) private var app: AppModel?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.editorPane) private var pane
    @Environment(EditorWindow.self) private var window: EditorWindow?
    @State private var document: NotebookDocument?
    @State private var failure: String?
    @State private var isClosing = false
    @State private var unsavedReason: String?
    @State private var lock = NotebookLock.shared
    @State private var askedToUnlock = false
    /// The page on show when a sync set the document aside, which the newer version opens at.
    @State private var reopenAt: UUID?
    /// Where the pages were when a sync set the document aside, for the newer version to open at if that page is still there.
    @State private var reopenPlace: EditorPlace?
    @State private var reopening = false
    /// Asks the editor on show where its pages are.
    @State private var placeOfEditor: (() -> EditorPlace?)?

    /// A locked notebook is covered until it is unlocked, and whenever the app isn't in front, so it never shows in the app switcher.
    private func isCovered(_ document: NotebookDocument) -> Bool {
        document.manifest.library.isLocked && (!lock.isUnlocked(notebookID) || scenePhase != .active)
    }

    var body: some View {
        ZStack {
            Color.desk.ignoresSafeArea()
            if let document {
                let covered = isCovered(document), place = placeToOpenAt(in: document)
                EditorView(document: document, initialPageID: place == nil ? reopenAt ?? initialPageID : nil, initialPlace: place, isCovered: covered,
                           shown: { session in
                               let ask = { [weak session] in session?.place }
                               placeOfEditor = ask
                               if pane != .secondary { window?.placeOfShown = (notebookID, ask) }
                           }, close: close)
                    .id(ObjectIdentifier(document))
                    .disabled(covered)
                    .accessibilityHidden(covered)
                if covered {
                    LockedNotebookView(title: document.title, closeTitle: pane == .secondary ? "Close" : "Back to Library", unlock: { unlock(document) }) {
                        if pane != .secondary { window?.closing = .library }
                        close()
                    }
                        .task(id: scenePhase) {
                            guard scenePhase == .active, !askedToUnlock, !lock.isUnlocked(notebookID) else { return }
                            askedToUnlock = true
                            unlock(document)
                        }
                }
            } else if let failure {
                EmptyShelf(title: String(localized: "This notebook couldn't be opened"), message: failure) {
                    Button("Back to Library") { leave() }.buttonStyle(.owlLuna(.primary))
                }
            } else {
                ProgressView().controlSize(.large)
            }
        }
        .task(id: notebookID) { await open() }
        .onChange(of: scenePhase) { _, phase in
            document?.recorder?.noteWindow(inBackground: phase == .background)
            guard phase == .background else { return }
            lock.lock(notebookID)
            askedToUnlock = false
        }
        .onDisappear {
            lock.lock(notebookID)
            window?.unsaved.remove(notebookID)
            #if DEBUG
            SaveInterruption.editorGone()
            #endif
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScene.didDisconnectNotification)) { note in
            guard (note.object as? UIScene)?.session.persistentIdentifier == sceneID else { return }
            closeWithWindow()
        }
        .onReceive(NotificationCenter.default.publisher(for: .owlLunaCloseEditor)) { note in
            guard (note.object as? UUID) == notebookID else { return }
            guard let document else { return leave() }
            document.recorder?.shutdown()
            close()
        }
        .onReceive(NotificationCenter.default.publisher(for: .owlLunaReopenNotebook)) { note in
            guard (note.object as? UUID) == notebookID, !isClosing else { return }
            reopenIfSetAside()
        }
        .onReceive(NotificationCenter.default.publisher(for: .owlLunaKeepOpen)) { note in
            // In a window that has left the screen already, nothing would lock it again.
            guard (note.object as? UUID) == notebookID, scenePhase != .background else { return }
            lock.keepOpen(notebookID)
        }
        .notice("Your latest changes aren't saved yet", isPresented: Binding(isPresent: $unsavedReason),
                message: Text("OwlLuna couldn't write to this device: \(unsavedReason ?? ""). If you close now, it keeps trying in the background, but changes that haven't been saved are lost if the app quits first.")) {
            Button("Keep Editing", role: .cancel) {}
            Button("Close Anyway", role: .destructive) { closeWhileSaving() }
            Button("Try Again") { close() }
        }
        .onChange(of: unsavedReason != nil) { _, isOut in if isOut { window?.unsaved.insert(notebookID) } else { window?.unsaved.remove(notebookID) } }
    }

    /// The place the editor opens at: the tab's own, or after a sync the one the pages were at, if that page is still there.
    private func placeToOpenAt(in document: NotebookDocument) -> EditorPlace? {
        guard reopening else { return initialPlace }
        return reopenPlace.flatMap { place in document.pages.contains { $0.id == place.pageID } ? place : nil }
    }

    private func unlock(_ document: NotebookDocument) {
        Task { await lock.unlock(notebookID, title: document.title) }
    }

    private func open() async {
        // One editor writes each notebook: a pane that would be a second gives way, and the window that has the notebook comes forward.
        if let window, window.isOpenElsewhere(notebookID) {
            // A pane the window has already turned from closes nothing.
            guard (pane == .secondary ? window.beside?.id : window.selected) == notebookID else { return }
            _ = window.goesToItsWindow(notebookID, page: initialPageID)
            if pane != .secondary { window.closing = .tab }
            return leave()
        }
        BenchProbes.phase("documentOpening")
        do {
            let sync = app?.sync
            let opened = try await DocumentRegistry.shared.open(notebookID, root: store.root, scene: sceneID) { [weak store, weak activity, weak sync] document in
                let id = document.id
                document.onSaved = { manifest in store?.index(manifest) }
                document.onWritten = { sync?.sendSoon(id) }
                document.onInkSaved = { pages, date in activity?.record(notebook: id, pages: pages, at: date) }
            }
            opened.noteOpened()
            document = opened
            BenchProbes.phase("documentOpened")
            // A tab's document stays open behind the bar; one that came with a tab moved beside is this pane's to hold from here.
            if pane == .secondary { window?.release(notebookID) } else { window?.keep(opened) }
        } catch {
            failure = error.localizedDescription
        }
    }

    /// Opens the newer version a sync has put in the document's place.
    private func reopenIfSetAside() {
        guard let document, document.isSetAside else { return }
        let page = document.manifest.library.currentPage
        reopenAt = document.pages.indices.contains(page) ? document.pages[page].id : nil
        reopenPlace = placeOfEditor?()
        reopening = true
        self.document = nil
        Task { await open() }
    }

    /// Waits for imports, then saves. The editor only goes away once everything is on disk, or the user
    /// chooses to close while saving keeps failing.
    private func close() {
        guard let document, !isClosing else { return }
        isClosing = true
        #if DEBUG
        SaveInterruption.closeBegan()
        #endif
        let registry = DocumentRegistry.shared, turn = registry.turn(of: notebookID)
        Task {
            if let beforeClose, !(await beforeClose()) {
                isClosing = false
                // The editor stays, and a sync may have set its document aside while it was closing.
                return reopenIfSetAside()
            }
            await document.finishPendingWork()
            let saved = await document.flush()
            // Opened again meanwhile, it is for that editor to close: in another window, or in this one, whose tab then stays.
            guard registry.turn(of: notebookID) == turn else {
                if let sceneID, registry.sceneIdentifier(for: notebookID) == sceneID { return isClosing = false }
                return leave()
            }
            guard saved else {
                isClosing = false
                if pane != .secondary { window?.isLeaving = false }
                unsavedReason = document.saveFailureReason ?? String(localized: "the save didn't finish")
                return
            }
            store.index(document.manifest)
            registry.unregister(notebookID, document: document)
            // Clearing out the files of pages gone for good needn't hold up the editor's going.
            registry.tidy(notebookID) { [store] in
                await document.collectGarbage()
                store.indexHandwriting(package: document.package, pages: document.pages)
            }
            leave(saved: !isCovered(document))
        }
    }

    /// Hands the pane back, saying whether the notebook was on show and is written to the device.
    private func leave(saved: Bool = false) {
        if pane != .secondary { window?.closedSaved = saved }
        onClose()
    }

    /// The window went away with the editor still open: no UI to ask with, so save, and keep retrying if that fails.
    private func closeWithWindow() {
        guard let document, !isClosing else { return }
        isClosing = true
        Task { await Self.putAway(document, store: store, because: .windowClosed) }
    }

    /// Saves and closes a document without an editor to ask with: a tab behind the bar, or a window that went away.
    /// One that can't be saved is kept, and retried, until it can. One opened again meanwhile is left to its new editor.
    static func putAway(_ document: NotebookDocument, store: LibraryStore, because reason: RecordingStop? = nil) async {
        // One a sync set aside, or already closed, has nothing to save, and the files can be a newer document's now.
        let registry = DocumentRegistry.shared
        guard !document.isSetAside, registry.document(for: document.id) === document else { return }
        document.recorder?.shutdown(because: reason)
        if reason != nil, let notice = document.notices.last(where: { $0.kind == .recordingStopped }) {
            registry.noteRecordingStopped(notice.message, in: document.id)
        }
        let turn = registry.startClosing(document)
        await document.finishPendingWork()
        let saved = await document.flush()
        guard registry.endClosing(document.id, turn) else { return }
        guard saved else { return keepUntilSaved(document, store: store) }
        store.index(document.manifest)
        await registry.tidy(document.id) {
            await document.collectGarbage()
            store.indexHandwriting(package: document.package, pages: document.pages)
        }.value
    }

    /// Puts several away side by side: one left waiting for another could be opened again before its turn came.
    static func putAway(_ documents: [NotebookDocument], store: LibraryStore) async {
        let closings = documents.map { document in Task { await putAway(document, store: store) } }
        for closing in closings { await closing.value }
    }

    private func closeWhileSaving() {
        guard let document else { return leave() }
        Self.keepUntilSaved(document, store: store)
        leave()
    }

    /// Keeps trying to save a document no editor holds, and indexes it once it is saved.
    private static func keepUntilSaved(_ document: NotebookDocument, store: LibraryStore) {
        DocumentRegistry.shared.keepUntilSaved(document) { [weak store] in
            store?.index(document.manifest)
            store?.indexHandwriting(package: document.package, pages: document.pages)
            DocumentRegistry.shared.tidy(document.id) { await document.collectGarbage() }
        }
    }
}
