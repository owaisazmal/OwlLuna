import XCTest
@testable import OwlLuna

/// A pinch let go past the smallest or largest zoom springs back to it, with the page being read on show all the way.
@MainActor
final class ZoomLimitTests: XCTestCase {
    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.pageFlow) }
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
            await waitUntil { controller.bakeCount != bakes }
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
        await waitUntil { controller.isPaperDrawn }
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

    /// The smallest zoom shows the whole of the tallest page, from when one is added until it is deleted. The pages stay as they are.
    func testAPageTallerThanTheOthersCanBeSeenWholeAsSoonAsItIsAdded() async throws {
        let (session, controller, scroll) = try await open(pages: 3, at: 0), document = session.document
        let least = controller.minimumZoom, bakes = controller.bakeCount, offset = scroll.contentOffset
        let tall = NotebookPage(background: .template(.blank), paperColor: .white, size: CGSize(width: document.pages[0].size.width, height: 2400))
        document.insertPages([tall], at: 3)
        XCTAssertLessThan(controller.minimumZoom, least)
        XCTAssertEqual(controller.bakeCount, bakes, "nothing is laid out again")
        XCTAssertEqual(scroll.contentOffset, offset, "and nothing moves")

        session.go(to: 3, animated: false)
        controller.pinch(scroll, by: 0.01)
        let page = try XCTUnwrap(controller.canvas(forPage: 3)?.superview)
        XCTAssertLessThanOrEqual(page.convert(page.bounds, to: controller.view).height, controller.view.bounds.height, "a pinch shows all of it")

        // Deleted while all of it shows, it leaves the pages as small until they are fitted or pinched.
        for isFitted in [true, false] {
            document.removePages([tall.id])
            XCTAssertLessThan(controller.zoom, least)
            if isFitted { controller.fit(.width) } else { controller.pinch(scroll, by: 1.2 / controller.zoom) }
            XCTAssertEqual(controller.minimumZoom, least, accuracy: 0.001, "deleted, it no longer counts, \(isFitted ? "fitted" : "pinched")")
            XCTAssertEqual(scroll.minimumZoomScale, controller.minimumZoom / controller.zoom, accuracy: 0.001)
            document.insertPages([tall], at: 3)
            controller.pinch(scroll, by: 0.01)
        }
        document.removePages([tall.id])

        // A zoom picked below the smallest is kept through both.
        controller.zoom(to: 0.25)
        document.insertPages([tall], at: 3)
        XCTAssertEqual(controller.minimumZoom, 0.25, accuracy: 0.001)
        document.removePages([tall.id])
        XCTAssertEqual(controller.minimumZoom, 0.25, accuracy: 0.001)
        XCTAssertEqual(controller.zoom, 0.25, accuracy: 0.001)
    }

    /// In a wide window Fit Page goes further out than a pinch does. From then on a pinch goes that far too.
    func testAPinchGoesBackAsFarOutAsFitPageWent() async throws {
        let (_, controller, scroll) = try await open(pages: 3, at: 0)
        controller.view.window?.frame.size = CGSize(width: 1194, height: 834)
        controller.view.layoutIfNeeded()
        await PagesOnScreen.pass(0.4)
        let least = controller.minimumZoom
        controller.fit(.page)
        let whole = controller.zoom
        XCTAssertLessThan(whole, least)
        for scale in [2.5, 0.01] { controller.pinch(scroll, by: scale) }
        XCTAssertEqual(controller.zoom, whole, accuracy: 0.001)
    }
}

private extension PageStackController {
    func pinch(_ scroll: UIScrollView, by scale: CGFloat) {
        scrollViewWillBeginZooming(scroll, with: nil)
        scroll.zoomScale = scale
        scrollViewDidEndZooming(scroll, with: nil, atScale: scroll.zoomScale)
    }
}
