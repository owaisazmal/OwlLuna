import XCTest
@testable import OwlLuna

/// A pinch let go past the smallest or largest zoom springs back to it, with the page being read on show all the way.
@MainActor
final class ZoomLimitTests: XCTestCase {
    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.pageFlow) }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private func open(pages count: Int, at page: Int) async throws -> (EditorSession, PageStackController, UIScrollView) {
        UserDefaults.standard.set(PageFlow.continuous.rawValue, forKey: SettingsKey.pageFlow)
        let root = temporaryRoot(self)
        let paper = PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter)
        let manifest = NotebookManifest(title: "Long", defaults: paper, pages: (0..<count).map { _ in paper.newPage() })
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let session = EditorSession(document: document, initialPageID: manifest.pages[page].id)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        return (session, controller, try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first))
    }

    /// Before UIKit moves the scroll to where a new zoom has it, it fits the old one to the pages' new size and reports that:
    /// far down a long notebook, a scroll to another page.
    func testThePageOnShowIsKeptAsTheZoomChanges() async throws {
        for (zoom, past) in [(1, 0.8), (5, 1.15)] as [(CGFloat, CGFloat)] {
            let (session, controller, scroll) = try await open(pages: 120, at: 116)
            controller.setZoom(zoom)
            let page = controller.currentPage, shown = try XCTUnwrap(controller.canvas(forPage: page)?.superview)
            XCTAssertEqual(page, 116)
            let turned = expectation(description: "another page became current")
            turned.isInverted = true
            withObservationTracking { _ = session.currentPage } onChange: { turned.fulfill() }

            controller.scrollViewWillBeginZooming(scroll, with: nil)
            scroll.minimumZoomScale = 0.5
            scroll.maximumZoomScale = 2
            scroll.zoomScale = past
            XCTAssertIdentical(controller.canvas(forPage: page)?.superview, shown, "\(zoom)×: pinched past it")
            let bakes = controller.bakeCount
            scroll.setZoomScale(1, animated: true)
            XCTAssertIdentical(controller.canvas(forPage: page)?.superview, shown, "\(zoom)×: let go")
            for _ in 0..<60 where controller.bakeCount == bakes { await pause(0.05) }
            XCTAssertGreaterThan(controller.bakeCount, bakes)
            XCTAssertEqual(controller.zoom, zoom, accuracy: 0.001)
            XCTAssertIdentical(controller.canvas(forPage: page)?.superview, shown, "\(zoom)×: at rest")
            await fulfillment(of: [turned], timeout: 0.1)

            scroll.contentOffset.y /= 2
            XCTAssertNil(controller.canvas(forPage: page), "\(zoom)×: a scroll brings other pages in as before")
            XCTAssertNotNil(controller.canvas(forPage: controller.currentPage))
        }
    }

    /// Springing back from below the smallest zoom, the pages at the edges slide off the screen. They go once they are off it, not as the fingers lift.
    func testPagesSlidingOffStayUntilTheSpringEnds() async throws {
        let (_, controller, scroll) = try await open(pages: 120, at: 60)
        controller.scrollViewWillBeginZooming(scroll, with: nil)
        scroll.minimumZoomScale = 0.3
        scroll.zoomScale = 0.3
        for _ in 0..<100 where !controller.isPaperDrawn { await pause(0.05) }
        let pages = controller.liveCanvasCount, paper = controller.paperPixelCount
        XCTAssertGreaterThan(pages, 4)

        // Only a pinch starts the spring, so the scroll view is made to say it is in one.
        let plain: AnyClass = try XCTUnwrap(object_getClass(scroll)), springing: AnyClass = try XCTUnwrap(objc_allocateClassPair(plain, "SpringingScrollView", 0))
        let yes: @convention(block) (UIScrollView) -> Bool = { _ in true }
        class_addMethod(springing, #selector(getter: UIScrollView.isZoomBouncing), imp_implementationWithBlock(yes), "B@:")
        objc_registerClassPair(springing)
        object_setClass(scroll, springing)
        scroll.zoomScale = 1
        XCTAssertEqual(controller.liveCanvasCount, pages, "let go: every page on the screen is still there")
        XCTAssertEqual(controller.paperPixelCount, paper, "with all of its paper")

        object_setClass(scroll, plain)
        controller.scrollViewDidEndZooming(scroll, with: nil, atScale: 1)
        XCTAssertLessThan(controller.liveCanvasCount, pages, "at rest, only the pages near the view are left")
    }
}
