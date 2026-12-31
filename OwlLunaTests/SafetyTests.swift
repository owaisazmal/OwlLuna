import XCTest
import PencilKit
import SwiftData
import SwiftUI
@testable import OwlLuna

/// Regression tests for the data-safety findings from the Phase 2 review.
@MainActor
final class DocumentSafetyTests: XCTestCase {
    private func makeDocument(pages: Int = 3, root: StorageRoot? = nil) async throws -> (NotebookDocument, StorageRoot) {
        let root = root ?? temporaryRoot(self)
        var manifest = NotebookManifest(title: "Safety", defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: (0..<pages).map { _ in .template(.grid, color: .white, size: .letter) })
        manifest.modifiedAt = Date(timeIntervalSince1970: 1_700_000_000)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        document.saveDelay = .milliseconds(20)
        document.retryBase = .milliseconds(50)
        return (document, root)
    }

    private func ink(_ count: Int) -> PKDrawing {
        PKDrawing(strokes: (0..<count).map { dot(at: CGPoint(x: 60 + CGFloat($0) * 25, y: 90)) })
    }

    private func blockWrites(_ document: NotebookDocument) throws {
        try FileManager.default.removeItem(at: document.package.inkDirectory)
        try Data("blocker".utf8).write(to: document.package.inkDirectory)
    }

    private func unblockWrites(_ document: NotebookDocument) throws {
        try FileManager.default.removeItem(at: document.package.inkDirectory)
    }

    private func savedManifest(_ root: StorageRoot, _ id: UUID) async throws -> NotebookManifest {
        try await NotebookPackage(root: root, id: id).readManifest().manifest
    }

    func testClosingWhileSavesFailKeepsTheDocumentUntilItSaves() async throws {
        var (document, root): (NotebookDocument?, StorageRoot) = try await makeDocument()
        let id = try XCTUnwrap(document?.id)
        let page = try XCTUnwrap(document?.pages[0].id)
        _ = await document?.ink(page)
        try blockWrites(try XCTUnwrap(document))
        document?.canvasDidChangeInk(page, to: ink(4))
        let flushed = await document?.flush()
        XCTAssertEqual(flushed, false, "closing must be able to tell that the save failed")

        var released = false
        DocumentRegistry.shared.keepUntilSaved(try XCTUnwrap(document), retryEvery: .milliseconds(50)) { released = true }
        let blocked = try XCTUnwrap(document)
        document = nil
        XCTAssertTrue(DocumentRegistry.shared.document(for: id) === blocked, "the registry keeps it alive and findable")

        try unblockWrites(blocked)
        await waitUntil { released }
        XCTAssertTrue(released)
        XCTAssertNil(DocumentRegistry.shared.document(for: id))
        let reopened = try await NotebookDocument.open(id, root: root)
        let reloaded = await reopened.ink(page)
        XCTAssertEqual(reloaded.strokes.count, 4)
    }

    func testReopeningANotebookStillSavingReusesItsDocument() async throws {
        let (document, root) = try await makeDocument()
        try blockWrites(document)
        document.rename("Unsaved title")
        _ = await document.flush(attempts: 1)
        DocumentRegistry.shared.keepUntilSaved(document, retryEvery: .milliseconds(50)) {}
        let reopened = try await DocumentRegistry.shared.open(document.id, root: root, scene: nil) { _ in }
        XCTAssertTrue(reopened === document, "a second document would race the first one's retries")
        XCTAssertEqual(reopened.title, "Unsaved title")
        try unblockWrites(document)
        let saved = await document.flush()
        XCTAssertTrue(saved)
        DocumentRegistry.shared.unregister(document.id, document: document)
    }

    /// A notebook with a page of ink taken out and saved, open in window "a", that waits until `letGo` as it is put away.
    private func openNotebookHeldAsItCloses() async throws -> (document: NotebookDocument, store: LibraryStore, removed: UUID, letGo: () -> Void) {
        let (document, root) = try await makeDocument(), registry = DocumentRegistry.shared, schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let store = LibraryStore(root: root, context: container.mainContext)
        registry.register(document, scene: "a")
        addTeardownBlock { @MainActor in
            registry.unregister(document.id, document: document)
            withExtendedLifetime(container) {}
        }
        document.undoManager.groupsByEvent = false
        let page = document.pages[1].id
        _ = await document.ink(page)
        document.undoManager.beginUndoGrouping()
        document.canvasDidChangeInk(page, to: ink(5))
        document.undoManager.endUndoGrouping()
        _ = await document.flush()
        document.undoManager.beginUndoGrouping()
        document.removePages([page])
        document.undoManager.endUndoGrouping()
        _ = await document.flush()
        document.releaseCleanInk()
        let (held, hold) = AsyncStream<Void>.makeStream()
        document.perform { for await _ in held {} }
        return (document, store, page, { hold.finish() })
    }

    /// Puts a notebook away as a tab behind the bar is, and returns once that is waiting.
    private func startPuttingAway(_ document: NotebookDocument, _ store: LibraryStore) async -> Task<Void, Never> {
        var started = false
        let task = Task {
            started = true
            await EditorScreen.putAway(document, store: store)
        }
        await waitUntil { started }
        return task
    }

    func testANotebookOpenedAgainWhileItIsPutAwayStaysOpen() async throws {
        let (document, store, removed, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared, id = document.id
        let closing = await startPuttingAway(document, store)
        let again = try await registry.open(id, root: store.root, scene: "b") { _ in }
        XCTAssertTrue(again === document)
        letGo()
        await closing.value

        XCTAssertTrue(registry.document(for: id) === document, "it is its new editor's now")
        XCTAssertEqual(registry.sceneIdentifier(for: id), "b")
        let taken = registry.take(id)
        if taken { registry.release(id) }
        XCTAssertFalse(taken, "so a sync leaves its files alone")
        document.undoManager.undo()
        let back = await document.ink(removed).strokes.count
        XCTAssertEqual(back, 5, "and a page taken out still comes back with its ink")

        await EditorScreen.putAway(document, store: store)
        XCTAssertNil(registry.document(for: id), "closed for good, it goes")
        let saved = try await registry.open(id, root: store.root, scene: nil) { _ in }
        defer { registry.unregister(id, document: saved) }
        XCTAssertFalse(saved === document)
        let kept = await saved.ink(removed).strokes.count
        XCTAssertEqual(kept, 5)
    }

    func testANotebookOpenedAndClosedAgainWhileItIsPutAwayCloses() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared, id = document.id
        let first = await startPuttingAway(document, store)
        _ = try await registry.open(id, root: store.root, scene: "b") { _ in }
        let second = await startPuttingAway(document, store)
        XCTAssertTrue(registry.document(for: id) === document, "found while it is still being saved")
        XCTAssertNil(registry.sceneIdentifier(for: id), "but no window has it open")
        letGo()
        await first.value
        await second.value
        XCTAssertNil(registry.document(for: id))
        let taken = registry.take(id)
        XCTAssertTrue(taken)
        if taken { registry.release(id) }
    }

    func testANotebookOpenedAgainAsItsLastSaveFailsStaysOpen() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared, id = document.id
        let page = document.pages[0].id
        _ = await document.ink(page)
        try blockWrites(document)
        document.undoManager.beginUndoGrouping()
        document.canvasDidChangeInk(page, to: ink(3))
        document.undoManager.endUndoGrouping()
        let closing = await startPuttingAway(document, store)
        _ = try await registry.open(id, root: store.root, scene: "b") { _ in }
        letGo()
        await closing.value
        XCTAssertTrue(document.hasUnsavedChanges)
        XCTAssertTrue(registry.openNotebooks.contains(id), "its editor has it, and goes on trying to save")
        try unblockWrites(document)
        let saved = await document.flush()
        XCTAssertTrue(saved)
        XCTAssertTrue(registry.openNotebooks.contains(id))
    }

    /// Opens the notebook afresh and gives it a page of ink, all saved.
    private func addPage(to id: UUID, in root: StorageRoot) async throws -> (document: NotebookDocument, page: UUID) {
        let document = try await DocumentRegistry.shared.open(id, root: root, scene: "b") { _ in }
        addTeardownBlock { @MainActor in DocumentRegistry.shared.unregister(id, document: document) }
        let page = NotebookPage.template(.grid, color: .white, size: .letter)
        document.insertPages([page], at: 0, ink: [page.id: ink(4)])
        let saved = await document.flush()
        XCTAssertTrue(saved)
        return (document, page.id)
    }

    func testATabIsPutAwayWithoutWaitingForTheOthers() async throws {
        let (slow, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared
        let (quick, _) = try await makeDocument(root: store.root)
        registry.register(quick, scene: "a")
        let closing = Task { await EditorScreen.putAway([slow, quick], store: store) }
        await waitUntil { registry.document(for: quick.id) == nil }
        XCTAssertNil(registry.document(for: quick.id), "it is closed while the first still waits")
        XCTAssertNotNil(registry.document(for: slow.id))

        let (again, page) = try await addPage(to: quick.id, in: store.root)
        letGo()
        await closing.value
        XCTAssertNil(registry.document(for: slow.id))
        XCTAssertTrue(registry.document(for: quick.id) === again, "and the close that has ended leaves its next editor alone")
        XCTAssertTrue(FileManager.default.fileExists(atPath: again.package.inkURL(page).path(percentEncoded: false)))
    }

    func testANotebookAlreadyClosedIsNotPutAwayAgain() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared
        letGo()
        await EditorScreen.putAway(document, store: store)
        let (again, page) = try await addPage(to: document.id, in: store.root)
        await EditorScreen.putAway(document, store: store)
        XCTAssertTrue(registry.document(for: document.id) === again)
        XCTAssertTrue(FileManager.default.fileExists(atPath: again.package.inkURL(page).path(percentEncoded: false)),
                      "the old document knows nothing of the page, so clearing up after it would take the page's ink")
    }

    private func show(_ editor: some View, in editors: EditorWindow = EditorWindow(), store: LibraryStore) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first), window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: editor
            .environment(store).environment(FlashcardLibrary(root: store.root)).environment(WritingActivity(root: store.root)).environment(editors))
        window.isHidden = false
        addTeardownBlock { @MainActor in
            window.rootViewController = nil
            window.isHidden = true
        }
    }

    func testAnEditorSlowToCloseLeavesANotebookOpenedAgainMeanwhile() async throws {
        let (document, store, removed, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared, id = document.id
        var closed = false
        try show(EditorScreen(notebookID: id, sceneID: "a") { closed = true }, store: store)
        await waitUntil { document.inkObserver != nil }
        XCTAssertNotNil(document.inkObserver, "the editor is up")
        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: id)
        _ = try await registry.open(id, root: store.root, scene: "b") { _ in }
        letGo()
        await waitUntil { closed }
        XCTAssertTrue(closed, "the first editor goes")

        XCTAssertTrue(registry.document(for: id) === document, "and the notebook stays open in the other window")
        XCTAssertEqual(registry.sceneIdentifier(for: id), "b")
        document.undoManager.undo()
        let back = await document.ink(removed).strokes.count
        XCTAssertEqual(back, 5)
    }

    func testATabOpenedAgainWhileItsEditorIsSlowToCloseStays() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared, id = document.id
        let (other, _) = try await makeDocument(root: store.root)
        registry.register(other, scene: "a")
        addTeardownBlock { @MainActor in registry.unregister(other.id, document: other) }
        let editors = EditorWindow()
        editors.show(OpenNotebook(id: other.id))
        editors.show(OpenNotebook(id: id))
        var closed = false
        try show(EditorPanes(primary: OpenNotebook(id: id), sceneID: "a") { closed = true }, in: editors, store: store)
        await waitUntil { document.inkObserver != nil }
        XCTAssertNotNil(document.inkObserver, "the editor is up")

        editors.closing = .tab
        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: id)
        editors.select(other.id)
        await waitUntil { other.inkObserver != nil }
        let turn = registry.turn(of: id)
        editors.select(id)
        await waitUntil { registry.turn(of: id) != turn }
        XCTAssertNotEqual(registry.turn(of: id), turn, "the tab is on show again")
        letGo()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(editors.tabs.map(\.id), [other.id, id])
        XCTAssertTrue(registry.document(for: id) === document)
        XCTAssertFalse(closed)
    }

    func testANotebookThatWasBesideAndIsNowInAnotherWindowIsNotPutAway() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared
        let (beside, _) = try await makeDocument(root: store.root)
        registry.register(beside, scene: "a")
        addTeardownBlock { @MainActor in registry.unregister(beside.id, document: beside) }
        let editors = EditorWindow()
        editors.scene = "a"
        editors.show(OpenNotebook(id: document.id))
        editors.beside = OpenNotebook(id: beside.id)
        var closed = false
        try show(EditorPanes(primary: OpenNotebook(id: document.id), sceneID: "a") { closed = true }, in: editors, store: store)
        await waitUntil { document.inkObserver != nil && beside.inkObserver != nil }
        XCTAssertNotNil(beside.inkObserver, "both editors are up")

        editors.closing = .tab
        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: document.id)
        let other = try XCTUnwrap(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene }).session.persistentIdentifier
        registry.register(beside, scene: other)
        letGo()
        await waitUntil { closed }
        XCTAssertTrue(closed)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertTrue(registry.document(for: beside.id) === beside)
        XCTAssertEqual(registry.sceneIdentifier(for: beside.id), other)
    }

    func testAnEditorThatStaysOpensTheVersionASyncBroughtWhileItWasClosing() async throws {
        let (document, root) = try await makeDocument(), registry = DocumentRegistry.shared, id = document.id, schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let store = LibraryStore(root: root, context: container.mainContext)
        registry.register(document, scene: "a")
        addTeardownBlock { @MainActor in
            registry.document(for: id).map { registry.unregister(id, document: $0) }
            withExtendedLifetime(container) {}
        }
        var taken = false
        try show(EditorScreen(notebookID: id, sceneID: "a", beforeClose: {
            _ = await document.flush()
            taken = registry.takeOpen(id)
            return false
        }) {}, store: store)
        await waitUntil { document.inkObserver != nil }
        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: id)
        await waitUntil { taken }
        XCTAssertTrue(taken, "a sync set the document aside")
        registry.release(id)
        await waitUntil { registry.document(for: id)?.inkObserver != nil }
        let now = try XCTUnwrap(registry.document(for: id), "the editor has the notebook open again")
        XCTAssertFalse(now === document, "as the newer version, since nothing written in the old one is saved")
    }

    /// Locks notebooks as the library does, with Face ID passed that once.
    private func lockInLibrary(_ documents: [NotebookDocument], _ store: LibraryStore) async throws -> NotebookLock {
        let lock = NotebookLock.shared, usual = lock.authenticator, ids = documents.map(\.id)
        lock.authenticator = ScriptedAuthenticator(passes: 1)
        addTeardownBlock { @MainActor in
            lock.authenticator = usual
            ids.forEach(lock.lock)
        }
        documents.forEach { store.index($0.manifest) }
        let records = try ids.map { try XCTUnwrap(store.record($0)) }
        let failure = records.count == 1 ? await store.toggleLock(records[0]) : await store.lock(records)
        XCTAssertNil(failure)
        XCTAssertTrue(documents.allSatisfy(\.manifest.library.isLocked))
        return lock
    }

    func testANotebookLockedWhileItIsStillClosingIsLocked() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses()
        let closing = await startPuttingAway(document, store)
        let lock = try await lockInLibrary([document], store)
        letGo()
        await closing.value
        XCTAssertFalse(lock.isUnlocked(document.id), "no editor is left to lock it again")
    }

    func testOnlyTheNotebookOnShowStaysOpenAsItIsLocked() async throws {
        let (shown, store, _, letGo) = try await openNotebookHeldAsItCloses(), registry = DocumentRegistry.shared
        letGo()
        let (behind, _) = try await makeDocument(root: store.root)
        registry.register(behind, scene: "a")
        addTeardownBlock { @MainActor in registry.unregister(behind.id, document: behind) }
        let editors = EditorWindow()
        editors.show(OpenNotebook(id: behind.id))
        editors.keep(behind)
        editors.show(OpenNotebook(id: shown.id))
        try show(EditorPanes(primary: OpenNotebook(id: shown.id), sceneID: "a") {}.environment(\.scenePhase, .active), in: editors, store: store)
        await waitUntil { shown.inkObserver != nil }
        XCTAssertNotNil(shown.inkObserver, "the editor is up")

        let lock = try await lockInLibrary([shown, behind], store)
        XCTAssertTrue(lock.isUnlocked(shown.id), "what is being written in stays open")
        XCTAssertFalse(lock.isUnlocked(behind.id), "a tab behind the bar has no editor to lock it again")
        editors.select(behind.id)
        await waitUntil { !lock.isUnlocked(shown.id) }
        XCTAssertFalse(lock.isUnlocked(shown.id), "and is locked again once it goes behind the bar")
    }

    func testANotebookInAWindowOffTheScreenDoesNotStayOpenAsItIsLocked() async throws {
        let (document, store, _, letGo) = try await openNotebookHeldAsItCloses()
        letGo()
        try show(EditorScreen(notebookID: document.id, sceneID: "a") {}.environment(\.scenePhase, .background), store: store)
        await waitUntil { document.inkObserver != nil }
        XCTAssertNotNil(document.inkObserver, "the editor is up")
        let lock = try await lockInLibrary([document], store)
        XCTAssertFalse(lock.isUnlocked(document.id), "its window has left the screen already, which is when it would be locked again")
    }

    func testAPendingSaveKeepsAnUnreferencedDocumentAlive() async throws {
        var (document, root): (NotebookDocument?, StorageRoot) = try await makeDocument()
        let id = try XCTUnwrap(document?.id)
        document?.saveDelay = .milliseconds(80)
        document?.addRecording(RecordingEntry(id: UUID(), file: "lecture.m4a", createdAt: .now, duration: 12))
        document = nil
        try await waitUntil { try await !savedManifest(root, id).recordings.isEmpty }
        let manifest = try await savedManifest(root, id)
        XCTAssertEqual(manifest.recordings.map(\.file), ["lecture.m4a"], "a recording added as the editor closes must still be saved")
    }

    func testInkOfARemovedPageDoesNotKeepTheDocumentDirty() async throws {
        let (document, _) = try await makeDocument()
        document.saveDelay = .seconds(60)
        document.undoManager.groupsByEvent = false
        let page = NotebookPage.template(.dotted, color: .white, size: .letter)
        document.undoManager.beginUndoGrouping()
        document.insertPages([page], at: 1, ink: [page.id: ink(2)])
        document.undoManager.endUndoGrouping()
        document.undoManager.undo()
        let first = await document.flush()
        XCTAssertTrue(first, "ink left behind by the undone insert must not block saving forever")
        XCTAssertFalse(document.hasUnsavedChanges)

        document.undoManager.redo()
        XCTAssertTrue(document.hasUnsavedChanges, "the page came back, so its ink needs saving again")
        let second = await document.flush()
        XCTAssertTrue(second)
        let saved = try NotebookPackage.decodeInk(Data(contentsOf: document.package.inkURL(page.id)))
        XCTAssertEqual(saved.strokes.count, 2)
    }

    func testPagesWithALiveCanvasAreNeverEvicted() async throws {
        let (document, _) = try await makeDocument(pages: 8)
        document.inkCacheLimit = 2
        let visible = document.pages[0].id
        document.pinInk([visible])
        for page in document.pages { _ = await document.ink(page.id) }
        XCTAssertNotNil(document.loadedInk(visible))
        XCTAssertNil(document.loadedInk(document.pages[1].id))
    }

    func testAStrokeOnAPageWhoseInkIsNotLoadedNeverUndoesToBlank() async throws {
        let (document, _) = try await makeDocument()
        let page = document.pages[0].id
        _ = try await document.package.write(SaveSnapshot(manifest: document.manifest, ink: [page: ink(3)]))
        document.undoManager.groupsByEvent = false
        document.undoManager.beginUndoGrouping()
        document.canvasDidChangeInk(page, to: ink(4))
        document.undoManager.endUndoGrouping()
        if document.undoManager.canUndo { document.undoManager.undo() }
        XCTAssertEqual(document.loadedInk(page)?.strokes.count, 4, "without the previous drawing, undo must not blank the page")
        let saved = await document.flush()
        XCTAssertTrue(saved)
        XCTAssertEqual(try NotebookPackage.decodeInk(Data(contentsOf: document.package.inkURL(page))).strokes.count, 4)
    }

    func testRedoAfterDeletingTheOnlyPageKeepsLaterSteps() async throws {
        let (document, _) = try await makeDocument(pages: 1)
        document.undoManager.groupsByEvent = false
        func step(_ action: () -> Void) {
            document.undoManager.beginUndoGrouping()
            action()
            document.undoManager.endUndoGrouping()
        }
        let original = document.pages[0]
        step { document.removePages([original.id]) }
        let placeholder = document.pages[0]
        _ = await document.ink(placeholder.id)
        step { document.canvasDidChangeInk(placeholder.id, to: ink(2)) }
        step { document.setPaper(template: .dotted, color: placeholder.paperColor, forPage: placeholder.id) }

        document.undoManager.undo()
        document.undoManager.undo()
        document.undoManager.undo()
        XCTAssertEqual(document.pages.map(\.id), [original.id])

        document.undoManager.redo()
        XCTAssertEqual(document.pages.map(\.id), [placeholder.id], "redo brings back the same blank page")
        document.undoManager.redo()
        XCTAssertEqual(document.loadedInk(placeholder.id)?.strokes.count, 2)
        document.undoManager.redo()
        XCTAssertEqual(document.pages.first?.template, .dotted)
    }

    func testUndoingAPageChangeKeepsTheInkHashTheLastSaveGaveIt() async throws {
        let (document, root) = try await makeDocument()
        document.saveDelay = .seconds(60)
        document.undoManager.groupsByEvent = false
        func step(_ action: () -> Void) {
            document.undoManager.beginUndoGrouping()
            action()
            document.undoManager.endUndoGrouping()
        }
        func addBox(_ page: UUID) {
            document.updateItems(onPage: page, actionName: "Add Text Box") {
                $0.append(PageItem(content: .text(TextBox(string: "Lab")), center: CGPoint(x: 200, y: 200), size: CGSize(width: 200, height: 40)))
            }
        }
        func fileHash(_ page: UUID) -> String? { (try? Data(contentsOf: document.package.inkURL(page))).map(NotebookPackage.hash) }
        let early = document.pages[0].id, late = document.pages[1].id
        _ = await document.ink(early)
        _ = await document.ink(late)

        step { document.canvasDidChangeInk(early, to: ink(2)) }
        step { addBox(early) }
        document.undoManager.undo()
        let first = await document.flush()
        XCTAssertTrue(first)
        XCTAssertNotNil(fileHash(early))
        XCTAssertEqual(document.pages[0].inkHash, fileHash(early), "an undo between a stroke and its save leaves the save to hash the ink")

        step { document.canvasDidChangeInk(late, to: ink(3)) }
        step { addBox(late) }
        let second = await document.flush()
        XCTAssertTrue(second)
        document.undoManager.undo()
        XCTAssertEqual(document.pages[1].items, [])
        XCTAssertEqual(document.pages[1].inkHash, fileHash(late), "the box goes, the saved stroke stays hashed as saved")
        let third = await document.flush()
        XCTAssertTrue(third)
        let onDisk = try await savedManifest(root, document.id)
        XCTAssertNotNil(onDisk.pages[1].inkHash, "the manifest still names the page's ink")
        XCTAssertEqual(onDisk.pages[1].inkHash, fileHash(late), "and hashes it as written: sync and search trust that hash")
        document.undoManager.redo()
        XCTAssertEqual(document.pages[1].inkHash, fileHash(late), "nor does redo bring an old hash back")
        XCTAssertEqual(document.loadedInk(late)?.strokes.count, 3)
    }

    func testInkEditsDateTheNotebook() async throws {
        let (document, root) = try await makeDocument()
        let before = document.manifest.modifiedAt
        let page = document.pages[1].id
        _ = await document.ink(page)
        document.canvasDidChangeInk(page, to: ink(1))
        let saved = await document.flush()
        XCTAssertTrue(saved)
        XCTAssertGreaterThan(document.manifest.modifiedAt, before)
        let onDisk = try await savedManifest(root, document.id)
        XCTAssertGreaterThan(onDisk.modifiedAt, before)
    }

    func testOpeningIsRecordedInTheManifest() async throws {
        let (document, root) = try await makeDocument()
        XCTAssertNil(document.manifest.library.lastOpenedAt)
        document.noteOpened()
        let saved = await document.flush()
        XCTAssertTrue(saved)
        let onDisk = try await savedManifest(root, document.id)
        XCTAssertNotNil(onDisk.library.lastOpenedAt)
    }

    func testTurningPagesDoesNotPostponeAnInkSave() async throws {
        let (document, _) = try await makeDocument(pages: 6)
        document.saveDelay = .milliseconds(150)
        document.maxSaveLatency = .seconds(600)
        let page = document.pages[0].id
        _ = await document.ink(page)
        document.canvasDidChangeInk(page, to: ink(2))
        var turns = 0
        await waitUntil(every: 0.06) {
            turns += 1
            document.noteCurrentPage(turns % 6)
            return !document.hasUnsavedInk(page)
        }
        XCTAssertFalse(document.hasUnsavedInk(page), "the ink save was due before the page turns were")
    }

    func testContinuousWritingStillSavesWithinTheLatencyCap() async throws {
        let (document, _) = try await makeDocument()
        document.saveDelay = .seconds(600)
        document.maxSaveLatency = .milliseconds(300)
        let page = document.pages[0].id
        _ = await document.ink(page)
        var count = 0, savedWhileWriting = false
        await waitUntil(every: 0.05) {
            count += 1
            document.canvasDidChangeInk(page, to: ink(count % 16 + 1))
            savedWhileWriting = FileManager.default.fileExists(atPath: document.package.inkURL(page).path(percentEncoded: false))
            return savedWhileWriting
        }
        XCTAssertTrue(savedWhileWriting, "a stroke every 50 ms must not hold the save back indefinitely")
    }

    func testOnlyLibraryVisibleChangesReindexWhileEditing() async throws {
        let (document, _) = try await makeDocument()
        var indexed = 0
        document.onSaved = { _ in indexed += 1 }
        let page = document.pages[2].id
        _ = await document.ink(page)
        document.canvasDidChangeInk(page, to: ink(3))
        document.noteCurrentPage(2)
        _ = await document.flush()
        XCTAssertEqual(indexed, 0, "ink and page turns don't change what the library shows until close")
        document.rename("Renamed")
        _ = await document.flush()
        XCTAssertEqual(indexed, 1)
    }

    func testImportsInFlightFinishBeforeClosing() async throws {
        let (document, _) = try await makeDocument()
        document.perform {
            try? await Task.sleep(for: .milliseconds(150))
            document.insertPages([.template(.blank, color: .white, size: .letter)], at: 3)
        }
        await document.finishPendingWork()
        XCTAssertEqual(document.pages.count, 4)
    }
}

@MainActor
private final class Counter {
    var value = 0
}

@MainActor
final class RegistrySafetyTests: XCTestCase {
    func testConcurrentOpensShareOneDocument() async throws {
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Twice", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.blank, color: .white, size: .letter)])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let configured = Counter()
        let first = Task { try await DocumentRegistry.shared.open(manifest.id, root: root, scene: "a") { _ in configured.value += 1 } }
        let second = Task { try await DocumentRegistry.shared.open(manifest.id, root: root, scene: "b") { _ in configured.value += 1 } }
        let (a, b) = try await (first.value, second.value)
        XCTAssertTrue(a === b)
        XCTAssertEqual(configured.value, 1)
        DocumentRegistry.shared.unregister(manifest.id, document: a)
    }

    func testAClosedNotebookOpensAndSyncsOnlyOnceItsOldFilesAreCleared() async throws {
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Tidied", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.blank, color: .white, size: .letter)])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let registry = DocumentRegistry.shared
        let (cleared, clear) = AsyncStream<Void>.makeStream()
        let tidied = Counter()
        registry.tidy(manifest.id) {
            for await _ in cleared {}
            tidied.value += 1
        }
        let taken = registry.take(manifest.id)
        if taken { registry.release(manifest.id) }
        XCTAssertFalse(taken, "a sync waits while the old files go")

        let opening = Task { try await registry.open(manifest.id, root: root, scene: nil) { _ in } }
        await waitUntil(after: 0.1) { registry.isOpening(manifest.id) }
        XCTAssertTrue(registry.isOpening(manifest.id))
        XCTAssertNil(registry.document(for: manifest.id), "and so does opening the notebook")

        clear.finish()
        let document = try await opening.value
        defer { registry.unregister(manifest.id, document: document) }
        XCTAssertEqual(tidied.value, 1, "which opens once they have gone")
    }
}

final class StorageSafetyTests: XCTestCase {
    private func makePackage() async throws -> (NotebookPackage, NotebookManifest) {
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Assets", defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.grid, color: .white, size: .letter)])
        let package = NotebookPackage(root: root, id: manifest.id)
        try await package.create(manifest)
        return (package, manifest)
    }

    private func makeAsset(_ package: NotebookPackage, _ name: String) throws {
        try Data(repeating: 0xAB, count: 64).write(to: package.assetURL(name))
    }

    func testGarbageCollectionKeepsAssetsNamedAnywhereInTheManifest() async throws {
        let (package, base) = try await makePackage()
        for name in ["scan.heic", "sticker.png", "orphan.pdf"] { try makeAsset(package, name) }
        var manifest = base
        manifest.pages.append(NotebookPage(background: .unknown(.object(["kind": .string("scan"), "file": .string("scan.heic")])),
                                           paperColor: .white, size: PageSize.letter.points))
        manifest.pages[0].extra["stickers"] = .array([.string("assets/sticker.png")])
        try await Task.sleep(for: .milliseconds(20))
        try await package.writeManifest(manifest)
        await package.collectGarbage(keeping: manifest)
        let names = try FileManager.default.contentsOfDirectory(atPath: package.assetsDirectory.path(percentEncoded: false))
        XCTAssertEqual(Set(names), ["scan.heic", "sticker.png"])
    }

    func testNothingIsCollectedWhileAManifestIsQuarantined() async throws {
        let (package, manifest) = try await makePackage()
        try makeAsset(package, "recording.m4a")
        try Data("{ damaged".utf8).write(to: package.url.appending(path: "manifest.json.corrupt"))
        let unlisted = UUID()
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [unlisted: PKDrawing(strokes: [dot(at: CGPoint(x: 50, y: 50))])]))
        try await Task.sleep(for: .milliseconds(20))
        try await package.writeManifest(manifest)
        await package.collectGarbage(keeping: manifest)
        XCTAssertTrue(FileManager.default.fileExists(atPath: package.assetURL("recording.m4a").path(percentEncoded: false)))
        XCTAssertTrue(FileManager.default.fileExists(atPath: package.inkURL(unlisted).path(percentEncoded: false)))
    }

    func testARebuiltManifestNeverCollectsAssets() async throws {
        let (package, manifest) = try await makePackage()
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [manifest.pages[0].id: PKDrawing(strokes: [dot(at: CGPoint(x: 50, y: 50))])]))
        try makeAsset(package, "lecture.pdf")
        for file in [package.manifestURL, package.previousManifestURL] { try? FileManager.default.removeItem(at: file) }
        let load = try await package.readManifest()
        XCTAssertTrue(load.needsSave)
        try await Task.sleep(for: .milliseconds(20))
        try await package.writeManifest(load.manifest)
        let reread = try await package.readManifest().manifest
        await package.collectGarbage(keeping: reread)
        XCTAssertTrue(FileManager.default.fileExists(atPath: package.assetURL("lecture.pdf").path(percentEncoded: false)))
    }

    func testAFolderWithOnlyAssetsIsNotRebuiltIntoANotebook() async throws {
        let root = temporaryRoot(self)
        let package = NotebookPackage(root: root, id: UUID())
        _ = try await package.writeAsset(Data("pdf".utf8), ext: "pdf")
        do {
            _ = try await package.readManifest()
            XCTFail("an interrupted import must not appear as a Recovered Notebook")
        } catch {
            XCTAssertEqual(error as? PackageError, .missing)
        }
    }

    func testBackgroundWritesNeverRecreateADeletedPackage() async throws {
        let (package, manifest) = try await makePackage()
        try FileManager.default.removeItem(at: package.url)
        do {
            try await package.writeText("#ink:none\nhello", pageID: manifest.pages[0].id)
            XCTFail("OCR for a deleted notebook must fail")
        } catch {}
        do {
            try await package.writeThumbnail(Data([1, 2, 3]), pageID: manifest.pages[0].id, key: "k")
            XCTFail("a thumbnail for a deleted notebook must fail")
        } catch {}
        XCTAssertFalse(FileManager.default.fileExists(atPath: package.url.path(percentEncoded: false)))
    }

    func testBackgroundWritesWorkOnALivePackage() async throws {
        let (package, manifest) = try await makePackage()
        let page = manifest.pages[0].id
        try await package.writeText("#ink:none\nfirst", pageID: page)
        try await package.writeText("#ink:none\nsecond", pageID: page)
        let text = await package.readText(page)
        XCTAssertEqual(text, "#ink:none\nsecond")
        try FileManager.default.removeItem(at: package.thumbsDirectory)
        try await package.writeThumbnail(Data([1, 2, 3]), pageID: page, key: "k")
        try await package.writeThumbnail(Data([4, 5, 6]), pageID: page, key: "k")
        XCTAssertEqual(try Data(contentsOf: package.thumbURL(page, key: "k")), Data([4, 5, 6]))
    }

    func testThumbnailKeysFollowAppearanceAndInk() {
        var page = NotebookPage.template(.narrowRuled, color: .white, size: .letter)
        let plain = page.thumbnailKey
        XCTAssertEqual(page.thumbnailKey, plain, "stable")
        page.background = .template(.grid)
        XCTAssertNotEqual(page.thumbnailKey, plain)
        let grid = page.thumbnailKey
        page.paperColor = .charcoal
        XCTAssertNotEqual(page.thumbnailKey, grid)
        let charcoal = page.thumbnailKey
        page.inkHash = "0123456789abcdef"
        XCTAssertNotEqual(page.thumbnailKey, charcoal)
    }

    func testPDFThumbnailsReplaceThoseCachedBeforeMarksWereDrawn() {
        var page = NotebookPage(background: .pdf(file: "sheet.pdf", index: 0), paperColor: .white, size: PageSize.letter.points)
        let oldAppearance = "p:sheet.pdf#0|\(page.paperColorRaw)|\(Int(page.size.width))x\(Int(page.size.height))"
        let oldKey = String(String(fnv1a(oldAppearance), radix: 16).prefix(8))
        XCTAssertNotEqual(page.appearanceKey, oldKey)
        XCTAssertTrue(page.thumbnailKey.hasPrefix(NotebookPage.pdfThumbnailPrefix))
        page.paperID = "custom-paper"
        XCTAssertNotEqual(page.appearanceKey, oldKey)
    }

    /// Up to 1.0 a thumbnail could be saved with another page's colours in it.
    func testThumbnailsSavedUpTo1_0AreDrawnAgain() async throws {
        let (package, manifest) = try await makePackage()
        let page = manifest.pages[0], name = PageThumbnailer.key(for: page, night: false)
        try FileManager.default.createDirectory(at: package.thumbsDirectory, withIntermediateDirectories: true)
        let old = package.thumbsDirectory.appending(path: "\(page.id.uuidString)-\(name).png"), new = package.thumbURL(page.id, key: name)
        let dot = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { UIColor.red.setFill(); $0.fill($0.format.bounds) }
        try XCTUnwrap(dot.pngData()).write(to: old)

        let drawn = await PageThumbnailer.thumbnail(package: package, page: page)
        XCTAssertEqual(drawn?.size.width, PageThumbnailer.pixelWidth, "the page, not what was saved of it")
        await package.collectGarbage(keeping: manifest)
        XCTAssertFalse(FileManager.default.fileExists(atPath: old.path(percentEncoded: false)))
        XCTAssertTrue(FileManager.default.fileExists(atPath: new.path(percentEncoded: false)))
    }
}

final class ManifestSafetyTests: XCTestCase {
    func testAManifestReadBeforeALibraryChangeNeverWritesItOver() async throws {
        let manifest = NotebookManifest(title: "Physics", defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.grid, color: .white, size: .letter)])
        let package = NotebookPackage(root: temporaryRoot(self), id: manifest.id)
        try await package.create(manifest)
        var stale = try await package.readManifest().manifest
        let folder = UUID()
        let filed = try await package.updateLibraryState { state in
            let before = state
            state.isFavorite = true
            state.isLocked = true
            state.tags = ["Exam"]
            state.folderID = folder
            state.deletedAt = .now
            state.isJournal = true
            state.stamp(changesSince: before, at: .now)
        }
        stale.title = "Physics II"
        stale.library.currentPage = 1
        let written = try await package.writeManifest(stale)
        let onDisk = try await package.readManifest().manifest
        XCTAssertEqual(onDisk.title, "Physics II")
        XCTAssertEqual(onDisk.library.currentPage, 1, "where it was left off reading is the writer's")
        XCTAssertTrue(onDisk.library.agrees(with: filed.library), "every library change it hadn't read is kept")
        XCTAssertTrue(written.library.agrees(with: filed.library))

        var later = onDisk
        let before = later.library
        later.library.isLocked = false
        later.library.stamp(changesSince: before, at: .now)
        try await package.writeManifest(later)
        let unlocked = try await package.readManifest().manifest.library
        XCTAssertFalse(unlocked.isLocked, "a change made after the file's still lands")
        XCTAssertTrue(unlocked.isFavorite)
    }

    func testNewerSchemaWithRestructuredPagesOpensReadOnly() throws {
        let raw = #"{"schemaVersion": 3, "title": "From the future", "pages": {"order": ["a", "b"]}}"#
        let (manifest, _) = try ManifestCodec.decode(Data(raw.utf8), fallbackID: UUID())
        XCTAssertTrue(manifest.isNewerThanSupported)
        XCTAssertTrue(manifest.pages.isEmpty)
        XCTAssertEqual(manifest.title, "From the future")
        let rewritten = try JSONValue.parse(ManifestCodec.encode(manifest))
        XCTAssertEqual(rewritten["pages"], .object(["order": .array([.string("a"), .string("b")])]))
    }

    func testUnreadableNestedFieldsAreWrittenBackUnchanged() throws {
        let id = UUID()
        let raw = """
        {"schemaVersion": 2, "id": "\(id.uuidString)", "title": "Nested", "pages": [],
         "cover": {"style": "cloth", "cloth": "oxblood", "seed": "lucky", "inks": ["teal", 7]},
         "library": {"favorite": "yes", "deletedAt": 1727600000, "folderID": ["A", "B"], "currentPage": -2},
         "recordings": [{"id": "\(UUID().uuidString)", "file": "a.m4a", "duration": "long"}]}
        """
        var (manifest, _) = try ManifestCodec.decode(Data(raw.utf8), fallbackID: id)
        manifest.library.lastOpenedAt = Date(timeIntervalSince1970: 1_790_000_000)
        let rewritten = try JSONValue.parse(ManifestCodec.encode(manifest))
        XCTAssertEqual(rewritten["library"]?["deletedAt"], .number(1_727_600_000), "a trashed notebook must stay trashed")
        XCTAssertEqual(rewritten["library"]?["folderID"], .array([.string("A"), .string("B")]))
        XCTAssertEqual(rewritten["library"]?["favorite"], .string("yes"))
        XCTAssertEqual(rewritten["library"]?["currentPage"], .number(-2))
        XCTAssertNotEqual(rewritten["library"]?["lastOpenedAt"], .null, "fields the app changed are still written")
        XCTAssertEqual(rewritten["cover"]?["seed"], .string("lucky"))
        XCTAssertEqual(rewritten["cover"]?["inks"], .array([.string("teal"), .number(7)]))
        XCTAssertEqual(rewritten["recordings"]?.arrayValue?.first?["duration"], .string("long"))

        manifest.library.isFavorite = true
        let changed = try JSONValue.parse(ManifestCodec.encode(manifest))
        XCTAssertEqual(changed["library"]?["favorite"], .bool(true), "a value the user changed replaces the unreadable one")
        XCTAssertEqual(changed["library"]?["deletedAt"], .number(1_727_600_000))
    }
}

@MainActor
final class LibraryStoreSafetyTests: XCTestCase {
    private var container: ModelContainer?

    private func makeStore() throws -> (LibraryStore, StorageRoot, ModelContext) {
        let root = temporaryRoot(self)
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        self.container = container
        return (LibraryStore(root: root, context: container.mainContext), root, container.mainContext)
    }

    private func makeNotebook(_ store: LibraryStore, title: String = "Physics", schemaVersion: Int = 2) async throws -> NotebookManifest {
        var manifest = NotebookManifest(title: title, defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.grid, color: .white, size: .letter)])
        manifest.schemaVersion = schemaVersion
        let package = NotebookPackage(root: store.root, id: manifest.id)
        try FileManager.default.createDirectory(at: package.url, withIntermediateDirectories: true)
        try ManifestCodec.encode(manifest).write(to: package.manifestURL)
        store.index(manifest)
        return manifest
    }

    func testIndexingAnUnchangedManifestLeavesTheRecordAlone() async throws {
        let (store, _, _) = try makeStore()
        let manifest = try await makeNotebook(store)
        let record = try XCTUnwrap(store.record(manifest.id))
        let stamp = record.indexedAt
        try await Task.sleep(for: .milliseconds(20))
        store.index(manifest)
        XCTAssertEqual(record.indexedAt, stamp)
        var renamed = manifest
        renamed.title = "Physics II"
        store.index(renamed)
        XCTAssertGreaterThan(record.indexedAt, stamp)
        XCTAssertEqual(record.title, "Physics II")
    }

    func testDuplicateKeepsHandwritingSearchable() async throws {
        let (store, _, _) = try makeStore()
        let manifest = try await makeNotebook(store)
        store.updateSearchText("momentum and inertia", for: manifest.id)
        let copyID = try await store.duplicate(try XCTUnwrap(store.record(manifest.id)))
        XCTAssertEqual(store.searchText(for: copyID), "momentum and inertia")
    }

    func testADuplicatesCardsAreCardsOfItsOwn() async throws {
        let (store, root, _) = try makeStore()
        let manifest = try await makeNotebook(store)
        let cards = [Flashcard(front: CardSide(text: "Momentum?"), back: CardSide(text: "mv"))]
        try CardFiles.write(CardFiles.Deck(cards: cards, removed: [UUID(): .now]), to: root.package(manifest.id))
        let copyID = try await store.duplicate(try XCTUnwrap(store.record(manifest.id)))
        let copied = CardFiles.read(root.package(copyID))
        XCTAssertEqual(copied.cards.map(\.front.text), ["Momentum?"])
        XCTAssertNotEqual(copied.cards.map(\.id), cards.map(\.id), "so a sitting over the whole library doesn't take them for the original's")
        XCTAssertEqual(copied.removed, [:])
        XCTAssertEqual(CardFiles.read(root.package(manifest.id)).cards.map(\.id), cards.map(\.id), "the original's are untouched")
    }

    func testReadOnlyNotebooksIgnoreLibraryChanges() async throws {
        let (store, root, _) = try makeStore()
        let manifest = try await makeNotebook(store, schemaVersion: 9)
        let record = try XCTUnwrap(store.record(manifest.id))
        XCTAssertTrue(record.isReadOnly)
        let bytes = try Data(contentsOf: NotebookPackage(root: root, id: manifest.id).manifestURL)
        store.setFavorite(true, for: [record])
        store.rename(record, to: "Changed")
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(record.isFavorite)
        XCTAssertEqual(record.title, "Physics")
        XCTAssertEqual(try Data(contentsOf: NotebookPackage(root: root, id: manifest.id).manifestURL), bytes)
        XCTAssertNil(store.lastError)
    }

    func testALibraryChangeSurvivesADocumentOpeningAtTheSameTime() async throws {
        let (store, root, _) = try makeStore()
        let manifest = try await makeNotebook(store)
        let record = try XCTUnwrap(store.record(manifest.id))
        let folder = try XCTUnwrap(store.createFolder(name: "Term 1", cloth: .jade))
        // The race a step at a time: the open reads the manifest, the changes are written and done with, and only then
        // is the document handed out.
        let document = try await NotebookDocument.open(manifest.id, root: root)
        store.setFavorite(true, for: [record])
        store.setLocked(true, for: [record])
        store.setTags(["Exam"], for: [record])
        store.move([record], to: folder)
        store.moveToTrash([record])
        await store.finishWritingNotebooks()
        document.onSaved = { store.index($0) }
        DocumentRegistry.shared.register(document, scene: nil)
        defer { DocumentRegistry.shared.unregister(manifest.id, document: document) }
        document.rename("Opened")
        let saved = await document.flush()
        XCTAssertTrue(saved)
        let onDisk = try await NotebookPackage(root: root, id: manifest.id).readManifest().manifest
        XCTAssertEqual(onDisk.title, "Opened")
        XCTAssertTrue(onDisk.library.isFavorite, "the document's save must not revert the favourite")
        XCTAssertTrue(onDisk.library.isLocked, "or the lock")
        XCTAssertEqual(onDisk.library.tags, ["Exam"])
        XCTAssertEqual(onDisk.library.folderID, folder.id)
        XCTAssertNotNil(onDisk.library.deletedAt)
        XCTAssertTrue(document.manifest.library.agrees(with: onDisk.library), "the document takes them too")
        XCTAssertTrue(record.isFavorite && record.isLocked && record.isTrashed, "and so does the library")
    }

    func testALibraryChangeMadeAsANotebookOpensReachesItsDocument() async throws {
        let (store, root, _) = try makeStore()
        let manifest = try await makeNotebook(store)
        let record = try XCTUnwrap(store.record(manifest.id))
        let registry = DocumentRegistry.shared
        guard registry.startWriting(manifest.id) else { return XCTFail("Could not hold the notebook open") }
        var writeHeld = true
        defer { if writeHeld { registry.doneWriting(manifest.id) } }
        store.setFavorite(true, for: [record])
        await Task.yield()
        let opening = Task { try await registry.open(manifest.id, root: root, scene: nil) { _ in } }
        defer { opening.cancel() }
        await waitUntil { registry.isOpening(manifest.id) }
        guard registry.isOpening(manifest.id) else {
            return XCTFail("The notebook did not begin opening")
        }
        store.setLocked(true, for: [record])
        registry.doneWriting(manifest.id)
        writeHeld = false
        let document = try await opening.value
        defer { registry.unregister(manifest.id, document: document) }
        XCTAssertTrue(document.manifest.library.isFavorite, "the open waits for a write under way")
        await store.finishWritingNotebooks()
        XCTAssertTrue(document.manifest.library.isLocked, "and a change made while it opens goes to the document")
        document.rename("Opened")
        let saved = await document.flush()
        XCTAssertTrue(saved)
        let onDisk = try await NotebookPackage(root: root, id: manifest.id).readManifest().manifest
        XCTAssertTrue(onDisk.library.isFavorite)
        XCTAssertTrue(onDisk.library.isLocked)
    }

    func testDeletingPermanentlyMovesThePackageAsideAtOnce() async throws {
        let (store, root, _) = try makeStore()
        let manifest = try await makeNotebook(store)
        let record = try XCTUnwrap(store.record(manifest.id))
        store.moveToTrash([record])
        store.deletePermanently([record])
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.package(manifest.id).path(percentEncoded: false)))
        XCTAssertNil(store.record(manifest.id))
        LibraryStore.sweepDeleted(root: root)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.deleting.path(percentEncoded: false)))
    }

    private func makePDF() throws -> URL {
        let url = temporaryRoot(self).url.appending(path: "Lecture.pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792)).writePDF(to: url) { $0.beginPage() }
        return url
    }

    private func arriving(_ root: StorageRoot) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: root.arriving.path(percentEncoded: false))) ?? []
    }

    func testAnImportIsPutTogetherAsideAndMovedInWithItsManifest() async throws {
        let (store, root, _) = try makeStore()
        let id = try await store.importPDF(from: try makePDF(), folder: nil)
        let package = NotebookPackage(root: root, id: id)
        let manifest = try await package.readManifest().manifest
        XCTAssertEqual(manifest.title, "Lecture")
        let file = try XCTUnwrap(manifest.pages.first?.background.assetFile)
        XCTAssertTrue(FileManager.default.fileExists(atPath: package.assetURL(file).path(percentEncoded: false)))
        XCTAssertNotNil(store.record(id))
        XCTAssertEqual(arriving(root), [], "nothing is left where it was put together")

        let notAPDF = temporaryRoot(self).url.appending(path: "Notes.pdf")
        try Data("not a pdf".utf8).write(to: notAPDF)
        do {
            _ = try await store.importPDF(from: notAPDF, folder: nil)
            XCTFail("a file that isn't a PDF makes no notebook")
        } catch {
            XCTAssertEqual(root.packageIDs(), [id])
            XCTAssertEqual(arriving(root), [])
        }
    }

    func testAnImportCutShortBeforeItsManifestLeavesNothingTheLibraryFinds() async throws {
        let (store, root, _) = try makeStore()
        let pdf = try makePDF()
        let afterQuit = StorageRoot(url: temporaryRoot(self).url.appending(path: "after-quit", directoryHint: .isDirectory))
        struct Ended: Error {}
        do {
            try await store.assemble(UUID()) { package in
                _ = try await package.importAsset(from: pdf, ext: "pdf")
                // The app is ended here, with the PDF copied in and no manifest yet: this is what the next launch finds.
                try FileManager.default.copyItem(at: root.url, to: afterQuit.url)
                throw Ended()
            }
            XCTFail("the import was ended part-way")
        } catch is Ended {}
        XCTAssertEqual(afterQuit.packageIDs(), [], "nothing is where the index looks")
        XCTAssertEqual(LibraryIndex.manifestStamps(root: afterQuit), [:])
        XCTAssertEqual(arriving(afterQuit).count, 1, "the half-made notebook waits in Arriving")
        XCTAssertEqual(arriving(root), [], "an import that fails clears up after itself")

        LibraryStore.sweepDeleted(root: afterQuit)
        LibrarySync.sweepArriving(root: afterQuit, untouchedSince: .now)
        LibraryStore.sweepUnfinished(root: afterQuit, untouchedSince: .now)
        XCTAssertEqual(arriving(afterQuit), [], "the next launch clears it away")
        XCTAssertEqual(afterQuit.packageIDs(), [])
    }

    func testAPackageAnOlderBuildLeftWithoutAManifestIsClearedAtLaunch() async throws {
        let (store, root, _) = try makeStore()
        let notebook = try await makeNotebook(store)
        func package(holding files: [String]) throws -> UUID {
            let id = UUID()
            for directory in ["ink", "assets", "thumbs", "text"] {
                try FileManager.default.createDirectory(at: root.package(id).appending(path: directory), withIntermediateDirectories: true)
            }
            for file in files { try Data("x".utf8).write(to: root.package(id).appending(path: file)) }
            return id
        }
        let importCutShort = try package(holding: ["assets/\(UUID().uuidString).pdf"])
        let createCutShort = try package(holding: [])
        let inkOnly = try package(holding: ["ink/\(UUID().uuidString).pkdrawing"])
        let damaged = try package(holding: ["manifest.json.corrupt"])
        let previous = try package(holding: ["manifest.prev.json"])
        let cloud = CloudFolder(url: temporaryRoot(self).url)
        let before = try await LibrarySync.run(root: root, cloud: cloud)
        XCTAssertTrue(Set(before.waiting).isSuperset(of: [importCutShort, createCutShort]), "sync waits on them for ever")

        LibraryStore.sweepUnfinished(root: root, untouchedSince: .now)
        XCTAssertEqual(Set(root.packageIDs()), [notebook.id, inkOnly, damaged, previous], "ink or any manifest keeps a package")
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: root.deleting.path(percentEncoded: false))) ?? [], [])
        let after = try await LibrarySync.run(root: root, cloud: cloud)
        XCTAssertTrue(Set(after.waiting).isDisjoint(with: [importCutShort, createCutShort]))
    }

    func testTheLaunchSweepLeavesWhatIsStillOnItsWay() async throws {
        let root = temporaryRoot(self)
        let fileManager = FileManager.default
        func emptyPackage() throws -> UUID {
            let id = UUID()
            try fileManager.createDirectory(at: root.package(id).appending(path: "assets"), withIntermediateDirectories: true)
            return id
        }
        let leftOver = try emptyPackage(), downloading = try emptyPackage()
        try Data().write(to: root.package(downloading).appending(path: ".manifest.json.icloud"))
        try fileManager.createDirectory(at: root.arriving.appending(path: "\(leftOver.uuidString)-\(UUID().uuidString)"), withIntermediateDirectories: true)
        try await Task.sleep(for: .milliseconds(50))
        let launched = Date.now
        try await Task.sleep(for: .milliseconds(50))
        let begunSinceLaunch = try emptyPackage()
        let arrivingNow = "\(UUID().uuidString)-\(UUID().uuidString)"
        try fileManager.createDirectory(at: root.arriving.appending(path: arrivingNow), withIntermediateDirectories: true)

        LibrarySync.sweepArriving(root: root, untouchedSince: launched)
        LibraryStore.sweepUnfinished(root: root, untouchedSince: launched)
        XCTAssertEqual(Set(root.packageIDs()), [downloading, begunSinceLaunch], "a manifest iCloud is still bringing down, or work begun since launch, stays")
        XCTAssertEqual(arriving(root), [arrivingNow])
    }

    func testFolderWritesKeepKeysThisVersionDoesNotKnow() async throws {
        let (store, root, context) = try makeStore()
        let id = UUID()
        let raw = """
        {"folders": [{"id": "\(id.uuidString)", "name": "Bio", "cloth": "moss", "createdAt": "2026-01-01T00:00:00.000Z", "sortIndex": 0, "icon": "leaf"}]}
        """
        try FileManager.default.createDirectory(at: root.library, withIntermediateDirectories: true)
        try Data(raw.utf8).write(to: root.foldersFile)
        await LibraryIndex.refresh(root: root, context: context)
        let folder = try XCTUnwrap(try context.fetch(FetchDescriptor<FolderRecord>()).first)
        store.renameFolder(folder, to: "Biology")
        store.setCloth(.jade, for: folder)
        await store.finishWritingShelves()
        let file = FolderFile.read(root)
        XCTAssertEqual(file.folders.first?.clothRaw, ClothColor.jade.rawValue)
        XCTAssertEqual(file.folders.first?.name, "Biology")
        XCTAssertEqual(file.folders.first?.extra["icon"], .string("leaf"))
    }
}

@MainActor
final class ExportSafetyTests: XCTestCase {
    func testCancellingAnExportStaysCancelled() async throws {
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Long", defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: (0..<80).map { _ in .template(.grid, color: .white, size: .letter) })
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let job = ExportJob(document: document)
        try await Task.sleep(for: .milliseconds(30))
        job.cancel()
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(job.state, .cancelled)
    }
}
