import SwiftData
import SwiftUI
import XCTest
@testable import OwlLuna

/// Two notebooks in an iPad's window. The pages of both hold still as the bars, the tabs and a keyboard come and go.
@MainActor
final class TwoNotebooksTests: XCTestCase {
    /// Views on their way out still read these.
    private static var kept: [Any] = []

    override func setUp() async throws {
        try XCTSkipIf(Device.isPhone, "only an iPad's window has room for two notebooks")
        PagesOnScreen.keepSettings(self)
    }

    // MARK: One above the other

    /// The divider once moved as the bars went, and the upper pages with it.
    func testBothHoldStillWithTheUpperInFocusOrFinding() async throws {
        for flow in PageFlow.allCases {
            for tabs in [false, true] {
                let panes = try await host(flow, tabs: tabs)
                for mode in [EditorMode.focus, .finding] {
                    let before = try halfwayDownTheSecondPage(panes)
                    // Only with no keyboard on the screen does the lower one keep its height.
                    for next in [mode, .writing] {
                        await enter(next, 0, of: panes)
                        XCTAssertEqual(try top(1, panes[0]), before[0], accuracy: 1, "\(flow.rawValue), tabs \(tabs), \(mode): the upper one in \(next)")
                        if next != .finding { XCTAssertEqual(try top(1, panes[1]), before[1], accuracy: 1, "\(flow.rawValue), tabs \(tabs), \(mode): the lower one in \(next)") }
                    }
                }
                panes[0].window.rootViewController = nil
            }
        }
    }

    /// The keyboard leaves less height than width, which once put them side by side until it went.
    func testBothComeBackAfterFindInTheLower() async throws {
        for flow in PageFlow.allCases {
            let panes = try await host(flow, tabs: true), before = try halfwayDownTheSecondPage(panes)
            await enter(.finding, 1, of: panes)
            XCTAssertGreaterThan(inWindow(panes[1]).minY, inWindow(panes[0]).midY, "\(flow.rawValue): one is still above the other")
            await enter(.writing, 1, of: panes)
            for (pane, name) in zip(panes.indices, ["upper", "lower"]) {
                XCTAssertEqual(try top(1, panes[pane]), before[pane], accuracy: 1, "\(flow.rawValue): the \(name) one")
            }
            panes[0].window.rootViewController = nil
        }
    }

    func testTurningTheIPadAndBackKeepsBothPlaces() async throws {
        let panes = try await host(.continuous, tabs: true), before = try halfwayDownTheSecondPage(panes), window = panes[0].window, tall = window.frame.size
        window.frame.size = CGSize(width: tall.height, height: tall.width)
        await settle(panes)
        XCTAssertEqual(inWindow(panes[0]).minY, inWindow(panes[1]).minY, accuracy: 1, "side by side in a wide window")
        window.frame.size = tall
        await settle(panes)
        for (pane, name) in zip(panes.indices, ["upper", "lower"]) { XCTAssertEqual(try top(1, panes[pane]), before[pane], accuracy: 2, "the \(name) one") }
    }

    // MARK: Side by side

    /// The first one's Focus Mode takes the tabs away, which come back over the second too.
    func testAPageGoneToBesideANotebookInFocusModeIsNotLeftUnderItsBar() async throws {
        let panes = try await host(.continuous, tabs: true, isWide: true)
        await enter(.focus, 0, of: panes)
        panes[1].session.go(to: 2, animated: false)
        await enter(.writing, 0, of: panes)
        XCTAssertGreaterThanOrEqual(try top(2, panes[1]), inWindow(panes[1]).minY)
    }

    // MARK: Helpers

    /// The window's whole editor with two notebooks of four pages, and a third in a tab.
    private func host(_ flow: PageFlow, tabs: Bool, isWide: Bool = false) async throws -> [PagesOnScreen] {
        UserDefaults.standard.set(flow.rawValue, forKey: SettingsKey.pageFlow)
        let root = temporaryRoot(self), schema = LibraryIndex.schema, editors = EditorWindow(), cards = FlashcardLibrary(root: root)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let store = LibraryStore(root: root, context: container.mainContext)
        Self.kept += [container, store, cards, editors] as [Any]
        var ids: [UUID] = [], documents: [NotebookDocument] = []
        for title in ["First", "Second", "Third"] {
            let manifest = NotebookManifest(title: title, defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter),
                                            pages: (0..<4).map { _ in PagesOnScreen.letter })
            try await NotebookPackage(root: root, id: manifest.id).create(manifest)
            ids.append(manifest.id)
        }
        for id in ids.prefix(2) {
            let document = try await NotebookDocument.open(id, root: root)
            DocumentRegistry.shared.register(document, scene: "a")
            addTeardownBlock { @MainActor in DocumentRegistry.shared.unregister(id, document: document) }
            documents.append(document)
        }
        editors.show(OpenNotebook(id: ids[0]))
        if tabs {
            editors.show(OpenNotebook(id: ids[2]))
            editors.select(ids[0])
        }
        editors.beside = OpenNotebook(id: ids[1])
        editors.active = ids[0]
        let editor = UIHostingController(rootView: EditorPanes(primary: OpenNotebook(id: ids[0]), sceneID: "a") {}
            .environment(store).environment(cards).environment(WritingActivity(root: root)).environment(editors).modelContainer(container))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first).coordinateSpace.bounds.size
        let sides = [scene.width, scene.height].sorted()
        let window = try PagesOnScreen.window(self, editor, size: isWide ? CGSize(width: sides[1], height: sides[0]) : CGSize(width: sides[0], height: sides[1]))
        addTeardownBlock { @MainActor in window.rootViewController = nil }
        await waitUntil { documents.allSatisfy { ($0.inkObserver as? PageStackController)?.view.window != nil } }
        var panes: [PagesOnScreen] = []
        for document in documents {
            let controller = try XCTUnwrap(document.inkObserver as? PageStackController)
            let session = try XCTUnwrap(Mirror(reflecting: controller).descendant("session") as? EditorSession)
            let scroll = try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first)
            await waitUntil { controller.canvas(forPage: controller.currentPage)?.isLoaded == true }
            panes.append(PagesOnScreen(session: session, controller: controller, toolbox: .shared, window: window, scroll: scroll))
        }
        await settle(panes)
        return panes
    }

    private func enter(_ mode: EditorMode, _ pane: Int, of panes: [PagesOnScreen]) async {
        withAnimation(Motion.standard) { panes[pane].session.enter(mode) }
        await settle(panes)
    }

    /// Until the views and what they show have stood still for a while.
    private func settle(_ panes: [PagesOnScreen]) async {
        await PagesOnScreen.pass(0.3)
        var last: [CGRect] = [], still = 0
        await waitUntil(8, every: 0.016) {
            let now = panes.map { pane in pane.controller.view.convert(pane.controller.view.bounds.offsetBy(dx: 0, dy: pane.scroll.contentOffset.y), to: nil) }
            still = now == last && !panes.contains { $0.scroll.isScrollAnimating } ? still + 1 : 0
            last = now
            return still >= 6
        }
    }

    /// Scrolls both there, and gives where their second pages start in the window.
    private func halfwayDownTheSecondPage(_ panes: [PagesOnScreen]) throws -> [CGFloat] {
        try panes.map { pane in
            pane.session.go(to: 1, animated: false)
            pane.controller.scrollViewWillBeginDragging(pane.scroll)
            pane.scroll.contentOffset.y = min(pane.scroll.contentOffset.y + 300, pane.scroll.contentSize.height + pane.scroll.contentInset.bottom - pane.scroll.bounds.height)
            return try top(1, pane)
        }
    }

    private func top(_ page: Int, _ pane: PagesOnScreen) throws -> CGFloat { inWindow(pane).minY + (try pane.frame(ofPage: page)).minY }
    private func inWindow(_ pane: PagesOnScreen) -> CGRect { pane.controller.view.convert(pane.controller.view.bounds, to: nil) }
}
