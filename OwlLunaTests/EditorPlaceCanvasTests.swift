import XCTest
@testable import OwlLuna

/// A notebook tab comes back to its pages where they were left: the same zoom, and the same part of the page in view.
@MainActor
final class EditorPlaceCanvasTests: XCTestCase {
    private let portrait = CGSize(width: 834, height: 1194)

    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.pageFlow) }
    }

    private func letter() -> NotebookPage { .template(.narrowRuled, color: .white, size: .letter) }

    private func document(_ pages: [NotebookPage]) async throws -> NotebookDocument {
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Place", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter), pages: pages)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        return try await NotebookDocument.open(manifest.id, root: root)
    }

    private func open(_ document: NotebookDocument, flow: PageFlow = .continuous, at page: UUID? = nil, place: EditorPlace? = nil,
                      size: CGSize? = nil) throws -> (EditorSession, PageStackController, UIWindow) {
        UserDefaults.standard.set(flow.rawValue, forKey: SettingsKey.pageFlow)
        let session = EditorSession(document: document, initialPageID: page, initialPlace: place)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size ?? portrait)
        window.rootViewController = controller
        XCTAssertNil(controller.place(), "there is no place before the pages are on screen")
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        return (session, controller, window)
    }

    private func scrollView(of controller: PageStackController) throws -> UIScrollView {
        try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first)
    }

    /// Leaves the tab: its place is taken and its window put away.
    private func leave(_ controller: PageStackController, _ window: UIWindow) throws -> EditorPlace {
        let place = try XCTUnwrap(controller.place())
        window.isHidden = true
        return place
    }

    private func assertSamePlace(_ a: EditorPlace?, _ b: EditorPlace?, file: StaticString = #filePath, line: UInt = #line) throws {
        let a = try XCTUnwrap(a, file: file, line: line), b = try XCTUnwrap(b, file: file, line: line)
        XCTAssertEqual(a.pageID, b.pageID, file: file, line: line)
        XCTAssertEqual(a.zoom, b.zoom, accuracy: 0.001, file: file, line: line)
        XCTAssertEqual(a.point.x, b.point.x, accuracy: 0.5, file: file, line: line)
        XCTAssertEqual(a.point.y, b.point.y, accuracy: 0.5, file: file, line: line)
        XCTAssertEqual(a.isBoardOpen, b.isBoardOpen, file: file, line: line)
    }

    func testZoomedAndScrolledPagesComeBackWhereTheyWereLeft() async throws {
        let document = try await document((0..<6).map { _ in letter() })
        let (_, first, window) = try open(document)
        let scroll = try scrollView(of: first)
        first.setZoom(2)
        scroll.contentOffset = CGPoint(x: 300, y: 6000)
        let offset = scroll.contentOffset, size = scroll.contentSize, page = first.currentPage
        XCTAssertGreaterThan(page, 1)
        let place = try leave(first, window)
        XCTAssertEqual(place.zoom, 2, accuracy: 0.001)
        XCTAssertEqual(place.pageID, document.pages[page].id)
        XCTAssertFalse(place.isAtPageTop)

        let (session, second, _) = try open(document, place: place)
        let back = try scrollView(of: second)
        XCTAssertEqual(second.zoom, 2, accuracy: 0.001)
        XCTAssertEqual(back.zoomScale, 1, "the zoom is laid out, not magnified")
        XCTAssertEqual(back.contentSize.width, size.width, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.x, offset.x, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.y, offset.y, accuracy: 0.5)
        XCTAssertEqual(second.currentPage, page)
        XCTAssertEqual(session.currentPage, page)
        XCTAssertNotNil(second.canvas(forPage: page), "the live pages are the ones in view")
        XCTAssertNil(second.canvas(forPage: 0), "not the first page's")
        try assertSamePlace(second.place(), place)
    }

    func testAPinchUnderWayIsKeptAtTheZoomItHasReached() async throws {
        let document = try await document((0..<4).map { _ in letter() })
        let (_, first, window) = try open(document)
        let scroll = try scrollView(of: first)
        first.setZoom(1.5)
        scroll.contentOffset = CGPoint(x: 200, y: 1400)
        scroll.zoomScale = 1.2
        let offset = scroll.contentOffset
        let place = try leave(first, window)
        XCTAssertEqual(place.zoom, 1.8, accuracy: 0.001)

        let (_, second, _) = try open(document, place: place)
        let back = try scrollView(of: second)
        XCTAssertEqual(second.zoom, 1.8, accuracy: 0.001)
        XCTAssertEqual(back.contentOffset.x, offset.x, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.y, offset.y, accuracy: 0.5)
    }

    func testAPageLeftAtItsTopComesBackAtItsTop() async throws {
        let document = try await document((0..<5).map { _ in letter() })
        let (session, first, window) = try open(document)
        session.go(to: 2, animated: false)
        let place = try leave(first, window)
        XCTAssertTrue(place.isAtPageTop)
        XCTAssertEqual(place.pageID, document.pages[2].id)

        let taller = CGSize(width: portrait.width, height: portrait.height + 60)
        let (_, second, _) = try open(document, place: place, size: taller)
        let (_, plain, _) = try open(document, at: document.pages[2].id, size: taller)
        let back = try scrollView(of: second), fresh = try scrollView(of: plain)
        XCTAssertEqual(back.contentOffset.y, fresh.contentOffset.y, accuracy: 0.5, "the page top stays under the bar however tall the view")
        XCTAssertEqual(second.currentPage, 2)
    }

    func testPagesLeftAsFarUpAsTheyGoComeBackThere() async throws {
        let document = try await document((0..<5).map { _ in letter() })
        for (flow, page) in [(PageFlow.continuous, document.pages[0].id), (.single, document.pages[2].id)] {
            let (_, first, window) = try open(document, flow: flow, at: page)
            let scroll = try scrollView(of: first)
            scroll.contentOffset.y = -scroll.contentInset.top
            let place = try leave(first, window)
            XCTAssertEqual(place.pageID, page)
            for size in [portrait, CGSize(width: portrait.height, height: portrait.width)] {
                let (_, second, other) = try open(document, flow: flow, place: place, size: size)
                let back = try scrollView(of: second)
                XCTAssertEqual(back.contentOffset.y, -back.contentInset.top, accuracy: 0.5, "\(flow), \(size.width) points wide")
                other.isHidden = true
            }
        }
    }

    func testAPlaceComesBackInAViewOfAnotherSize() async throws {
        let document = try await document((0..<6).map { _ in letter() })
        let sizes = [CGSize(width: portrait.width, height: portrait.height + 60), CGSize(width: 1194, height: 834),
                     CGSize(width: 402, height: 874), CGSize(width: 1100, height: 760)]
        for size in sizes {
            let (_, first, window) = try open(document)
            let scroll = try scrollView(of: first)
            first.setZoom(1.6)
            scroll.contentOffset = CGPoint(x: 250, y: 2600)
            let place = try leave(first, window)

            let (_, second, other) = try open(document, place: place, size: size)
            let back = try scrollView(of: second)
            XCTAssertEqual(second.zoom, 1.6, accuracy: 0.001, "\(size)")
            try assertSamePlace(second.place(), place)
            let shown = try XCTUnwrap(second.place())
            XCTAssertEqual(shown.share.x, place.share.x, accuracy: 0.001, "the point stands at the same share of the view")
            XCTAssertEqual(shown.share.y, place.share.y, accuracy: 0.001)
            XCTAssertGreaterThan(back.contentOffset.y, 0)
            other.isHidden = true
        }
    }

    func testASizeChangeBeforeThePagesAppearStillLandsOnThePlace() async throws {
        let document = try await document((0..<6).map { _ in letter() })
        let (_, first, window) = try open(document)
        first.setZoom(1.6)
        try scrollView(of: first).contentOffset = CGPoint(x: 250, y: 2600)
        let place = try leave(first, window)

        let session = EditorSession(document: document, initialPlace: place)
        let controller = PageStackController(session: session)
        session.canvas = controller
        controller.view.frame = CGRect(origin: .zero, size: CGSize(width: 600, height: 500))
        controller.view.layoutIfNeeded()
        controller.view.frame = CGRect(origin: .zero, size: CGSize(width: portrait.width, height: portrait.height + 60))
        controller.view.layoutIfNeeded()
        XCTAssertEqual(controller.zoom, 1.6, accuracy: 0.001)
        try assertSamePlace(controller.place(), place)
    }

    func testThePageShownAloneComesBackWithItsZoomAndOffset() async throws {
        let document = try await document((0..<5).map { _ in letter() })
        let (session, first, window) = try open(document, flow: .single)
        session.go(to: 3, animated: false)
        let scroll = try scrollView(of: first)
        first.setZoom(2.5)
        scroll.contentOffset = CGPoint(x: 600, y: 900)
        let offset = scroll.contentOffset
        let place = try leave(first, window)
        XCTAssertEqual(place.pageID, document.pages[3].id)

        let (_, second, _) = try open(document, flow: .single, place: place)
        let back = try scrollView(of: second)
        XCTAssertEqual(second.currentPage, 3)
        XCTAssertEqual(second.liveCanvasCount, 1)
        XCTAssertNotNil(second.canvas(forPage: 3))
        XCTAssertEqual(second.zoom, 2.5, accuracy: 0.001)
        XCTAssertEqual(back.contentOffset.x, offset.x, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.y, offset.y, accuracy: 0.5)
    }

    func testAnOpenWhiteboardComesBackAtItsMiddleAndTheStackAtItsZoom() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await document([letter(), letter(), board, letter()])
        let (session, first, window) = try open(document)
        first.setZoom(1.5)
        session.go(to: 2)
        XCTAssertEqual(first.openBoardID, board.id)
        let scroll = try scrollView(of: first)
        first.setZoom(2)
        scroll.contentOffset = CGPoint(x: scroll.contentOffset.x + 400, y: scroll.contentOffset.y - 300)
        let offset = scroll.contentOffset
        let place = try leave(first, window)
        XCTAssertTrue(place.isBoardOpen)
        XCTAssertEqual(place.pageID, board.id)
        XCTAssertEqual(place.stackZoom, 1.5, accuracy: 0.001)

        let (again, second, _) = try open(document, place: place)
        let back = try scrollView(of: second)
        XCTAssertEqual(second.openBoardID, board.id)
        XCTAssertEqual(second.zoom, 2, accuracy: 0.001)
        XCTAssertEqual(back.contentOffset.x, offset.x, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.y, offset.y, accuracy: 0.5)
        again.leaveBoard()
        XCTAssertNil(second.openBoardID)
        XCTAssertEqual(second.zoom, 1.5, accuracy: 0.001, "the stack comes back at the zoom it was left at")
    }

    func testAWhiteboardLeftEarlierOpensWhereItWasLeft() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await document([letter(), board, letter()])
        let (session, first, window) = try open(document)
        session.go(to: 1)
        first.setZoom(2)
        let scroll = try scrollView(of: first)
        scroll.contentOffset = CGPoint(x: scroll.contentOffset.x - 500, y: scroll.contentOffset.y + 200)
        let offset = scroll.contentOffset
        session.leaveBoard()
        XCTAssertNil(first.openBoardID)
        let place = try leave(first, window)
        XCTAssertFalse(place.isBoardOpen)
        XCTAssertNotNil(place.boards[board.id])

        let (again, second, _) = try open(document, place: place)
        XCTAssertNil(second.openBoardID)
        again.go(to: 1)
        let back = try scrollView(of: second)
        XCTAssertEqual(second.openBoardID, board.id)
        XCTAssertEqual(second.zoom, 2, accuracy: 0.001)
        XCTAssertEqual(back.contentOffset.x, offset.x, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.y, offset.y, accuracy: 0.5)
    }

    func testAPlaceOnAWhiteboardCardInTheStackDoesNotOpenIt() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await document([letter(), board, letter()])
        let place = EditorPlace(pageID: board.id, point: CGPoint(x: 100, y: 100), share: CGPoint(x: 0.5, y: 0.5), zoom: 1)
        let (_, controller, _) = try open(document, place: place)
        XCTAssertNil(controller.openBoardID)
        let shown = try XCTUnwrap(controller.place())
        XCTAssertEqual(shown.pageID, board.id, "the card comes back in view")
        XCTAssertEqual(shown.point.y, place.point.y, accuracy: 0.5)
    }

    func testAZoomOutOfReachIsHeldToTheZoomsThereAre() async throws {
        let document = try await document((0..<3).map { _ in letter() })
        let near = EditorPlace(pageID: document.pages[1].id, point: CGPoint(x: 300, y: 400), share: CGPoint(x: 0.5, y: 0.5), zoom: 50)
        let landscape = CGSize(width: 1194, height: 834)
        let (_, close, window) = try open(document, place: near, size: landscape)
        XCTAssertEqual(close.zoom, close.maximumZoom, accuracy: 0.001)
        let scroll = try scrollView(of: close)
        XCTAssertLessThanOrEqual(scroll.contentOffset.y, scroll.contentSize.height + scroll.contentInset.bottom - scroll.bounds.height + 0.5)
        window.isHidden = true

        var far = near
        far.zoom = 0.01
        far.point = CGPoint(x: 5000, y: -9000)
        let (_, distant, _) = try open(document, place: far, size: landscape)
        let back = try scrollView(of: distant)
        XCTAssertEqual(distant.zoom, distant.fitZoom(.page, page: 1), accuracy: 0.001, "no further out than Fit Page")
        XCTAssertEqual(distant.minimumZoom, distant.zoom, accuracy: 0.001)
        XCTAssertLessThan(distant.zoom, 0.5, "below the zoom the tallest page fits the view's height at")
        XCTAssertGreaterThanOrEqual(back.contentOffset.y, -back.contentInset.top - 0.5, "the offset is held inside the pages")
        XCTAssertGreaterThanOrEqual(back.contentOffset.x, -back.contentInset.left - 0.5)
    }

    func testAPageLeftAtFitPageComesBackTheSameSize() async throws {
        let document = try await document((0..<4).map { _ in letter() })
        let landscape = CGSize(width: 1194, height: 834)
        let (session, first, window) = try open(document, size: landscape)
        session.go(to: 2, animated: false)
        first.fit(.page)
        let scroll = try scrollView(of: first)
        let zoom = first.zoom, offset = scroll.contentOffset
        XCTAssertLessThan(zoom, 1)
        let place = try leave(first, window)
        XCTAssertEqual(place.zoom, zoom, accuracy: 0.001)

        let (_, second, _) = try open(document, place: place, size: landscape)
        let back = try scrollView(of: second)
        XCTAssertEqual(second.zoom, zoom, accuracy: 0.001, "not the bigger smallest zoom")
        XCTAssertEqual(back.contentOffset.x, offset.x, accuracy: 0.5)
        XCTAssertEqual(back.contentOffset.y, offset.y, accuracy: 0.5)
        XCTAssertEqual(second.currentPage, 2)
    }

    func testAPlaceOnADeletedPageOpensAsBefore() async throws {
        let document = try await document((0..<5).map { _ in letter() })
        let (_, first, window) = try open(document)
        first.setZoom(2)
        try scrollView(of: first).contentOffset = CGPoint(x: 300, y: 3100)
        let place = try leave(first, window)
        document.removePages([place.pageID])

        let (session, second, other) = try open(document, place: place)
        XCTAssertNil(session.initialPlace)
        XCTAssertEqual(second.zoom, 1, accuracy: 0.001)
        let offset = try scrollView(of: second).contentOffset
        other.isHidden = true
        let (_, plain, _) = try open(document)
        XCTAssertEqual(offset.y, try scrollView(of: plain).contentOffset.y, accuracy: 0.5, "the same as opening with no place")
    }

    func testNoPlaceIsGivenWhilePresenting() async throws {
        let document = try await document((0..<3).map { _ in letter() })
        let (session, controller, _) = try open(document)
        XCTAssertNotNil(controller.place())
        session.enter(.presenting)
        XCTAssertNil(controller.place())
        session.enter(.writing)
        XCTAssertNotNil(controller.place())
    }
}
