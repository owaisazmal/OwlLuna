import XCTest
import SwiftUI
import SwiftData
@testable import OwlLuna

/// The editor's bar stays as it is while the pages scroll under it.
@MainActor
final class EditorBarTests: XCTestCase {
    private var container: ModelContainer?

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// A notebook open in the editor, in a window the size of the screen.
    private func showEditor() async throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.isHidden = false
        addTeardownBlock { @MainActor in
            window.rootViewController = nil
            window.isHidden = true
        }
        let root = temporaryRoot(self)
        let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
        let manifest = NotebookManifest(title: "Bar", defaults: paper, pages: [paper.newPage(), paper.newPage(), paper.newPage()])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        self.container = container
        let store = LibraryStore(root: root, context: container.mainContext), flashcards = FlashcardLibrary(root: root)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        window.rootViewController = UIHostingController(rootView: EditorView(document: document) {}
            .environment(store).environment(flashcards).environment(EditorWindow()))
        for _ in 0..<100 where document.inkObserver == nil { await pause(0.05) }
        XCTAssertNotNil(document.inkObserver, "the editor's pages are on screen")
        return window
    }

    private func navigationControllers(under controller: UIViewController?) -> [UINavigationController] {
        guard let controller else { return [] }
        return ((controller as? UINavigationController).map { [$0] } ?? []) + controller.children.flatMap { navigationControllers(under: $0) }
    }

    func testTheBarNeverShrinksAsThePagesScroll() async throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Bars shrink as what is under them scrolls from iOS 27") }
        let window = try await showEditor()
        var bar: UINavigationItem?
        for _ in 0..<100 where bar?.navigationBarMinimization.minimizationBehavior != .never {
            bar = navigationControllers(under: window.rootViewController).first?.navigationBar.topItem
            await pause(0.05)
        }
        let item = try XCTUnwrap(bar, "the editor has a bar")
        XCTAssertEqual(item.navigationBarMinimization.minimizationBehavior, .never,
                       "the pages answer a shrinking bar by scrolling back, which brings it back: on an iPhone Duo the two took turns until the app froze")
    }

    func testTheTitleGivesWayToTheTrafficLights() {
        let pane: CGFloat = 555, trailing: CGFloat = 200
        XCTAssertEqual(BarRoom.title(pane: pane, trailing: trailing), 265, "with no traffic lights, as on an iPad, the room is as before")
        XCTAssertEqual(BarRoom.title(pane: pane, trailing: trailing, lights: 79), 178,
                       "on a small Mac window the title ran under Undo: the traffic lights' gap and the space after it come off")
        XCTAssertNil(BarRoom.title(pane: pane, trailing: trailing, leading: 158, lights: 79), "with no room for even the chip, the title goes rather than run under the buttons")
        XCTAssertEqual(BarRoom.title(pane: 640, trailing: 440, leading: 138), 44, "on an iPad with a board open the chip keeps its 44 pt, as before")
    }
}
