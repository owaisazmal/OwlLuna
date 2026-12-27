import XCTest
import SwiftUI
import SwiftData
@testable import OwlLuna

@Observable
private final class Shown {
    var open: OpenNotebook?
    var sheet = false
}

/// An editor with one sheet, over a library of nothing.
private struct Harness: View {
    @Bindable var shown: Shown
    let window: EditorWindow

    var body: some View {
        Color.clear.editorCover($shown.open, enabled: true, window: window) { _ in
            Color.white.sheet(isPresented: $shown.sheet) { Text("Guide").presentationDetents([.medium]) }
        }
    }
}

/// The editor's cover goes only once the editor has saved, whatever tries to take it down.
@MainActor
final class EditorCoverTests: XCTestCase {
    private var container: ModelContainer?

    private func makeStore() throws -> LibraryStore {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        self.container = container
        return LibraryStore(root: temporaryRoot(self), context: container.mainContext)
    }

    private func host(_ shown: Shown, window editors: EditorWindow, store: LibraryStore) throws -> UIViewController {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: Harness(shown: shown, window: editors).environment(store))
        window.rootViewController = host
        window.isHidden = false
        addTeardownBlock { @MainActor in
            host.dismiss(animated: false)
            window.isHidden = true
        }
        return host
    }

    private func dimming(in view: UIView) -> UIView? {
        if String(describing: type(of: view)).contains("DimmingView") { return view }
        return view.subviews.lazy.compactMap { self.dimming(in: $0) }.first
    }

    func testATapBesideASheetAlreadyLeavingIsSwallowedBeforeUIKitTakesItForTheCover() async throws {
        let shown = Shown(), editors = EditorWindow()
        let host = try host(shown, window: editors, store: try makeStore())
        shown.open = OpenNotebook(id: UUID())
        await waitUntil { host.presentedViewController?.transitionCoordinator == nil && host.presentedViewController != nil }
        let cover = try XCTUnwrap(host.presentedViewController, "the editor is up")

        shown.sheet = true
        await waitUntil { cover.presentedViewController?.transitionCoordinator == nil && cover.presentedViewController != nil }
        let sheet = try XCTUnwrap(cover.presentedViewController, "a sheet over the editor")
        let window = try XCTUnwrap(host.view.window)
        let look = try XCTUnwrap(window.gestureRecognizers?.lazy.compactMap { $0 as? LiftLook }.first, "the editor looks at taps beside its sheets")
        let watch = try XCTUnwrap(look.delegate as? OutgoingSheetWatch)
        let dimming = try XCTUnwrap(dimming(in: window), "the dimming round the sheet")
        let tap = try XCTUnwrap(dimming.gestureRecognizers?.lazy.compactMap { $0 as? UITapGestureRecognizer }.first, "the tap that closes the sheet")

        XCTAssertTrue(watch.isChrome(dimming))
        XCTAssertFalse(watch.isChrome(sheet.view), "touches on the sheet itself are left alone")
        XCTAssertFalse(watch.isChrome(cover.view), "and so are those on the editor")
        XCTAssertTrue(watch.gestureRecognizer(look, shouldBeRequiredToFailBy: tap), "a tap on the dimming waits for the look")
        XCTAssertFalse(look.swallows(), "with the sheet up, a tap beside it closes it as always")

        // Done: a tap beside the sheet before it has gone would be one more dismiss, which UIKit spends on the cover.
        shown.sheet = false
        await waitUntil { sheet.isBeingDismissed }
        XCTAssertTrue(sheet.isBeingDismissed, "the sheet is on its way out")
        XCTAssertTrue(look.swallows(), "so the look keeps that tap from the dimming")

        await waitUntil { cover.presentedViewController == nil }
        XCTAssertFalse(look.swallows(), "and lets taps through again once the sheet has gone")
        XCTAssertNotNil(cover.presentingViewController, "the editor stays up")
    }

    func testAnEditorTheSystemTakesDownIsSavedBeforeTheLibraryIsBack() async throws {
        let store = try makeStore()
        let manifest = NotebookManifest(title: "Before", defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.grid, color: .white, size: .letter)])
        try await NotebookPackage(root: store.root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: store.root)
        document.saveDelay = .seconds(60)
        DocumentRegistry.shared.register(document, scene: nil)
        addTeardownBlock { @MainActor in DocumentRegistry.shared.unregister(document.id, document: document) }

        let shown = Shown(), editors = EditorWindow()
        editors.show(OpenNotebook(id: document.id))
        editors.keep(document)
        let host = try host(shown, window: editors, store: store)
        shown.open = OpenNotebook(id: document.id)
        await waitUntil { host.presentedViewController?.transitionCoordinator == nil && host.presentedViewController != nil }
        XCTAssertNotNil(host.presentedViewController, "the editor is up")

        document.rename("Written in the editor")
        host.dismiss(animated: false)
        XCTAssertNotNil(shown.open, "the library waits for the save")
        await waitUntil { shown.open == nil }
        XCTAssertNil(shown.open, "then the library is back")
        XCTAssertNil(host.presentedViewController, "and the editor didn't come back meanwhile")

        let saved = try await NotebookPackage(root: store.root, id: manifest.id).readManifest().manifest
        XCTAssertEqual(saved.title, "Written in the editor", "what the editor had open was saved")
        XCTAssertNil(DocumentRegistry.shared.document(for: manifest.id), "and closed")
        XCTAssertTrue(editors.tabs.isEmpty)
    }

    func testANotebookAnotherWindowHasOpenIsNotPutAwayWithThisOne() async throws {
        let store = try makeStore(), registry = DocumentRegistry.shared
        let manifest = NotebookManifest(title: "Elsewhere", defaults: PageDefaults(template: .grid, paperColor: .white, pageSize: .letter),
                                        pages: [.template(.grid, color: .white, size: .letter)])
        try await NotebookPackage(root: store.root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: store.root)
        let other = try XCTUnwrap(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene }).session.persistentIdentifier
        registry.register(document, scene: other)
        addTeardownBlock { @MainActor in registry.unregister(document.id, document: document) }
        let editors = EditorWindow()
        editors.scene = "this window"
        await editors.putAwayEverything(shown: document.id, store: store)
        XCTAssertTrue(registry.document(for: document.id) === document)
        XCTAssertEqual(registry.sceneIdentifier(for: document.id), other)
    }
}
