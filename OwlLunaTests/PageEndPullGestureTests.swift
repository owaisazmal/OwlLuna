import XCTest
@testable import OwlLuna

/// A pull past the last page adds a page like it: only a drag begun at the end, only while the finger is down, and
/// only once it has gone far enough.
@MainActor
final class PageEndPullGestureTests: XCTestCase {
    private let portrait = CGSize(width: 834, height: 1194)
    private let reach = PageEndPull.reach

    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.pageFlow) }
    }

    // MARK: The rules

    func testOnlyADragBegunAtTheEndPulls() {
        var pull = PageEndPullGesture(reach: 100)
        pull.begin(at: 400, end: 500, allowed: true)
        XCTAssertFalse(pull.isPulling, "a drag begun short of the end scrolls")
        XCTAssertFalse(pull.move(to: 700))
        XCTAssertFalse(pull.end())

        pull.begin(at: 500 - PageEndPullGesture.slack, end: 500, allowed: true)
        XCTAssertTrue(pull.isPulling, "a few points short of the end counts as at it")
        pull.move(to: 550)
        XCTAssertEqual(pull.progress, 0.5, accuracy: 0.001, "and the pull counts from the end")
        pull.begin(at: 500, end: 500, allowed: false)
        XCTAssertFalse(pull.isPulling, "nothing pulls while adding is off")
    }

    func testItArmsOnceAtTheReachAndAddsOnlyWhenLetGoArmed() {
        var pull = PageEndPullGesture(reach: 100)
        pull.begin(at: 500, end: 500, allowed: true)
        XCTAssertFalse(pull.move(to: 550))
        XCTAssertEqual(pull.progress, 0.5, accuracy: 0.001)
        XCTAssertFalse(pull.isArmed)
        XCTAssertTrue(pull.move(to: 600), "the moment it arms")
        XCTAssertFalse(pull.move(to: 650), "and not again while it stays armed")
        XCTAssertEqual(pull.progress, 1.5, accuracy: 0.001)
        XCTAssertFalse(pull.move(to: 560))
        XCTAssertFalse(pull.isArmed, "pulled back short of the reach")
        XCTAssertFalse(pull.end(), "so letting go adds nothing")
        XCTAssertFalse(pull.isPulling)

        pull.begin(at: 500, end: 500, allowed: true)
        pull.move(to: 620)
        XCTAssertTrue(pull.end())
        XCTAssertFalse(pull.isPulling, "the pull is over once let go")
        XCTAssertFalse(pull.move(to: 700), "the bounce back after it moves nothing")
    }

    func testALiftStillFlyingAlongThePullAddsNothing() {
        var pull = PageEndPullGesture(reach: 100)
        let fling = PageEndPullGesture.flingSpeed
        pull.begin(at: 500, end: 500, allowed: true)
        pull.move(to: 700)
        XCTAssertFalse(pull.end(velocity: fling + 1), "a second flick to reach the end is a fling")
        XCTAssertFalse(pull.isPulling)

        pull.begin(at: 500, end: 500, allowed: true)
        pull.move(to: 700)
        XCTAssertTrue(pull.end(velocity: fling - 1), "a pull let go while still moving a little adds")

        pull.begin(at: 500, end: 500, allowed: true)
        pull.move(to: 700)
        XCTAssertTrue(pull.end(velocity: -fling * 2), "only speed along the pull counts")
    }

    func testABounceCaughtPastTheEndCountsFromWhereItWasCaught() {
        var pull = PageEndPullGesture(reach: 100)
        pull.begin(at: 580, end: 500, allowed: true)
        XCTAssertTrue(pull.isPulling)
        pull.move(to: 620)
        XCTAssertEqual(pull.progress, 0.4, accuracy: 0.001, "a fling's own overscroll never counts")
        XCTAssertFalse(pull.end())
    }

    func testTheViewTakesTheRoomUnderOrBesideThePage() {
        let page = CGRect(x: 20, y: 30, width: 600, height: 800)
        XCTAssertEqual(PageEndPullGesture.frame(.below, page: page, edge: 850, room: 40), CGRect(x: 20, y: 850, width: 600, height: 40))
        XCTAssertEqual(PageEndPullGesture.frame(.trailing, page: page, edge: 640, room: 40), CGRect(x: 640, y: 30, width: 40, height: 800))
        XCTAssertEqual(PageEndPullGesture.frame(.below, page: page, edge: 850, room: -10).height, 0)
    }

    // MARK: In the page stack

    private func open(_ pages: [NotebookPage], flow: PageFlow = .continuous, at page: Int? = nil, readOnly: Bool = false) async throws -> (EditorSession, PageStackController, UIWindow) {
        UserDefaults.standard.set(flow.rawValue, forKey: SettingsKey.pageFlow)
        let root = temporaryRoot(self)
        var manifest = NotebookManifest(title: "Pull", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter), pages: pages)
        let package = NotebookPackage(root: root, id: manifest.id)
        if readOnly {
            manifest.schemaVersion = 99
            try FileManager.default.createDirectory(at: package.url, withIntermediateDirectories: true)
            try ManifestCodec.encode(manifest).write(to: package.manifestURL)
        } else {
            try await package.create(manifest)
        }
        let document = try await NotebookDocument.open(manifest.id, root: root)
        XCTAssertEqual(document.isReadOnly, readOnly)
        let index = page ?? pages.count - 1
        let session = EditorSession(document: document, initialPageID: pages[index].id)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: portrait)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        await waitUntil { controller.canvas(forPage: index)?.isLoaded == true }
        return (session, controller, window)
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private func scrollView(of controller: PageStackController) throws -> UIScrollView {
        try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first)
    }

    /// The pull's view while it shows.
    private func pullView(in scroll: UIScrollView) -> PageEndPull? {
        scroll.subviews.lazy.compactMap { $0 as? PageEndPull }.first { !$0.isHidden }
    }

    private func bottom(_ scroll: UIScrollView) -> CGFloat {
        max(-scroll.contentInset.top, scroll.contentSize.height + scroll.contentInset.bottom - scroll.bounds.height)
    }

    private func trailing(_ scroll: UIScrollView) -> CGFloat {
        max(-scroll.contentInset.left, scroll.contentSize.width + scroll.contentInset.right - scroll.bounds.width)
    }

    /// A finger drag down the stack from `start` (the foot of it by default) to `distance` past its foot.
    private func pull(_ controller: PageStackController, past distance: CGFloat, from start: CGFloat? = nil, lettingGo: Bool = true) throws {
        let scroll = try scrollView(of: controller)
        let end = bottom(scroll)
        scroll.contentOffset.y = start ?? end
        controller.scrollViewWillBeginDragging(scroll)
        for step in 1...4 { scroll.contentOffset.y = end + distance * CGFloat(step) / 4 }
        if lettingGo { controller.scrollViewDidEndDragging(scroll, willDecelerate: true) }
    }

    private func letter(_ template: PaperTemplate = .narrowRuled, _ color: PaperColor = .white, _ size: PageSize = .letter) -> NotebookPage {
        .template(template, color: color, size: size)
    }

    func testAFullPullUnderTheLastPageAddsOneLikeItAndShowsIt() async throws {
        let (session, controller, _) = try await open([letter(), letter(.grid, .kraft, .a5)])
        let scroll = try scrollView(of: controller)
        XCTAssertTrue(scroll.alwaysBounceVertical, "the foot gives even when every page fits")

        try pull(controller, past: reach * 0.5, lettingGo: false)
        let view = try XCTUnwrap(pullView(in: scroll), "the pull shows under the last page")
        XCTAssertEqual(view.side, .below)
        XCTAssertEqual(view.progress, 0.5, accuracy: 0.01)
        XCTAssertEqual(view.page?.template, .grid, "with the paper the page will have")
        let card = scroll.subviews.lazy.compactMap { $0 as? AddPageCard }.first { !$0.isHidden }
        XCTAssertEqual(view.frame.minY, card.map { $0.frame.maxY + Space.x3 } ?? scroll.contentSize.height, accuracy: 0.5,
                       "under the last page, and under the Add Page card on an iPhone")
        XCTAssertEqual(view.frame.height, reach * 0.5, accuracy: 0.5)
        let scale = scroll.contentSize.width / (PageSize.letter.points.width + PageStackLayout.margin * 2)
        XCTAssertEqual(view.frame.width, PageSize.a5.points.width * scale, accuracy: 1, "as wide as the page")
        XCTAssertEqual(view.scale, scale, accuracy: 0.001)
        let bakes = controller.bakeCount

        scroll.contentOffset.y = bottom(scroll) + reach * 1.2
        XCTAssertTrue(view.isArmed)
        XCTAssertEqual(controller.bakeCount, bakes, "nothing is laid out while pulling")
        controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
        await waitUntil(after: 0.6) { pullView(in: scroll) == nil }
        XCTAssertNil(pullView(in: scroll), "the view goes once it has settled")
        XCTAssertEqual(session.document.pages.count, 3)
        let added = try XCTUnwrap(session.document.pages.last)
        XCTAssertEqual(added.template, .grid)
        XCTAssertEqual(added.paperColor, .kraft)
        XCTAssertEqual(added.size, PageSize.a5.points)
        XCTAssertEqual(session.currentPage, 2)
        XCTAssertEqual(session.document.undoManager.undoActionName, "Add Page")
    }

    /// Lets go of a drag whose finger was moving `speed` points a second along the pull.
    private func letGo(_ controller: PageStackController, at speed: CGFloat, sideways: Bool = false) throws {
        let scroll = try scrollView(of: controller)
        var target = scroll.contentOffset
        let velocity = sideways ? CGPoint(x: speed / 1000, y: 0) : CGPoint(x: 0, y: speed / 1000)
        controller.scrollViewWillEndDragging(scroll, withVelocity: velocity, targetContentOffset: &target)
        controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
    }

    func testAFlingFromTheFootFallsBackAndAddsNothing() async throws {
        let (session, controller, _) = try await open([letter(), letter()])
        let scroll = try scrollView(of: controller)
        try pull(controller, past: reach * 2, lettingGo: false)
        XCTAssertTrue(pullView(in: scroll)?.isArmed ?? false)
        try letGo(controller, at: PageEndPullGesture.flingSpeed + 200)
        await waitUntil(after: 0.6) { pullView(in: scroll) == nil }
        XCTAssertEqual(session.document.pages.count, 2, "a fling at the foot only bounces")
        XCTAssertNil(pullView(in: scroll), "and the view falls back as for a short pull")

        try pull(controller, past: reach * 2, lettingGo: false)
        try letGo(controller, at: PageEndPullGesture.flingSpeed - 200)
        await pause(0.6)
        XCTAssertEqual(session.document.pages.count, 3, "a pull let go while still moving gently adds")
    }

    func testAShortPullFallsBackAndAddsNothing() async throws {
        let (session, controller, _) = try await open([letter(), letter()])
        let scroll = try scrollView(of: controller)
        try pull(controller, past: reach * 0.8)
        await waitUntil(after: 0.6) { pullView(in: scroll) == nil }
        XCTAssertEqual(session.document.pages.count, 2)
        XCTAssertNil(pullView(in: scroll))
    }

    func testMomentumOrADragBegunAboveTheEndNeverArmsIt() async throws {
        let (session, controller, _) = try await open((0..<3).map { _ in letter() })
        let scroll = try scrollView(of: controller)
        XCTAssertGreaterThan(bottom(scroll) - 300, -scroll.contentInset.top)
        try pull(controller, past: reach * 2, from: bottom(scroll) - 300)
        XCTAssertNil(pullView(in: scroll), "a drag begun up the page only bounces")

        scroll.contentOffset.y = bottom(scroll) + reach * 2
        controller.scrollViewDidScroll(scroll)
        XCTAssertNil(pullView(in: scroll), "nor does a fling's momentum carrying past the end")
        await pause(0.6)
        XCTAssertEqual(session.document.pages.count, 3)
    }

    func testAZoomTakesThePullAway() async throws {
        let (session, controller, _) = try await open([letter()])
        let scroll = try scrollView(of: controller)
        try pull(controller, past: reach * 1.5, lettingGo: false)
        XCTAssertNotNil(pullView(in: scroll))
        controller.scrollViewWillBeginZooming(scroll, with: nil)
        controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
        await waitUntil(after: 0.6) { pullView(in: scroll) == nil }
        XCTAssertNil(pullView(in: scroll))
        XCTAssertEqual(session.document.pages.count, 1)
    }

    func testNothingIsAddedWhilePresentingInAReadOnlyNotebookOrOnAnOpenWhiteboard() async throws {
        let (presented, presenting, _) = try await open([letter(), letter()])
        presented.enter(.presenting)
        try pull(presenting, past: reach * 2)
        presented.enter(.writing)
        presented.enter(.selecting)
        try pull(presenting, past: reach * 2)
        await pause(0.6)
        XCTAssertEqual(presented.document.pages.count, 2)

        let (locked, lockedController, _) = try await open([letter(), letter()], readOnly: true)
        try pull(lockedController, past: reach * 2)
        await pause(0.6)
        XCTAssertEqual(locked.document.pages.count, 2)
        XCTAssertFalse(lockedController.canvas(forPage: 1)?.accessibilityCustomActions?.contains { $0.name == "Add Page" } ?? false)

        let (boarded, boardController, _) = try await open([letter(), .board(template: .grid, color: .white)])
        XCTAssertNotNil(boardController.openBoardID)
        let scroll = try scrollView(of: boardController)
        scroll.contentOffset.y = bottom(scroll)
        boardController.scrollViewWillBeginDragging(scroll)
        scroll.contentOffset.y += reach * 2
        boardController.scrollViewDidEndDragging(scroll, willDecelerate: true)
        await pause(0.6)
        XCTAssertEqual(boarded.document.pages.count, 2)
    }

    func testVoiceOverAddsAPageFromTheLastPage() async throws {
        let (session, controller, _) = try await open([letter(), letter(.dotted, .sage)])
        XCTAssertFalse(controller.canvas(forPage: 0)?.accessibilityCustomActions?.contains { $0.name == "Add Page" } ?? false)
        let action = try XCTUnwrap(controller.canvas(forPage: 1)?.accessibilityCustomActions?.first { $0.name == "Add Page" })
        XCTAssertTrue(action.actionHandler?(action) ?? false)
        XCTAssertEqual(session.document.pages.count, 3)
        XCTAssertEqual(session.document.pages[2].template, .dotted)
        XCTAssertEqual(session.currentPage, 2)
        await waitUntil(after: 0.5) { controller.canvas(forPage: 2)?.accessibilityCustomActions?.contains { $0.name == "Add Page" } == true }
        XCTAssertFalse(controller.canvas(forPage: 1)?.accessibilityCustomActions?.contains { $0.name == "Add Page" } ?? false, "the old last page gives it up")
        XCTAssertTrue(controller.canvas(forPage: 2)?.accessibilityCustomActions?.contains { $0.name == "Add Page" } ?? false)
    }

    // MARK: One page at a time

    /// A finger swipe sideways from the trailing side of the page to `distance` past it.
    private func swipe(_ controller: PageStackController, past distance: CGFloat) throws {
        let scroll = try scrollView(of: controller)
        let end = trailing(scroll)
        scroll.contentOffset.x = end
        controller.scrollViewWillBeginDragging(scroll)
        for step in 1...4 { scroll.contentOffset.x = end + distance * CGFloat(step) / 4 }
        controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
    }

    func testOnePageAtATimeASwipePastTheLastPageAddsOneAndTurnsToIt() async throws {
        let (session, controller, _) = try await open([letter(), letter(.grid, .white, .a4)], flow: .single)
        let scroll = try scrollView(of: controller)
        let end = trailing(scroll)
        scroll.contentOffset.x = end
        controller.scrollViewWillBeginDragging(scroll)
        scroll.contentOffset.x = end + reach * 0.5
        let view = try XCTUnwrap(pullView(in: scroll))
        XCTAssertEqual(view.side, .trailing)
        XCTAssertEqual(view.frame.minX, scroll.contentSize.width, accuracy: 0.5, "beside the page")
        XCTAssertEqual(view.frame.width, reach * 0.5, accuracy: 0.5)
        XCTAssertGreaterThan(view.frame.height, view.frame.width, "as tall as the page")
        controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
        await pause(0.6)
        XCTAssertEqual(session.document.pages.count, 2, "short of the reach it falls back, with no flick to shortcut it")

        try swipe(controller, past: reach * 1.2)
        await waitUntil(after: 0.5) { controller.currentPage == 2 && controller.canvas(forPage: 1) == nil }
        XCTAssertEqual(session.document.pages.count, 3)
        XCTAssertEqual(session.document.pages[2].template, .grid)
        XCTAssertEqual(session.currentPage, 2)
        XCTAssertEqual(controller.currentPage, 2, "and the new page is the one shown")
        XCTAssertNotNil(controller.canvas(forPage: 2))
        XCTAssertNil(controller.canvas(forPage: 1))
    }

    func testOnePageAtATimeAFastSwipePastTheLastPageAddsNothing() async throws {
        let (session, controller, _) = try await open([letter(), letter()], flow: .single)
        let scroll = try scrollView(of: controller)
        let end = trailing(scroll)
        scroll.contentOffset.x = end
        controller.scrollViewWillBeginDragging(scroll)
        scroll.contentOffset.x = end + reach * 2
        try letGo(controller, at: PageEndPullGesture.flingSpeed + 200, sideways: true)
        await pause(0.6)
        XCTAssertEqual(session.document.pages.count, 2)
        XCTAssertEqual(session.currentPage, 1)
    }

    func testOnePageAtATimeOnlyTheLastPageAdds() async throws {
        let (session, controller, _) = try await open((0..<3).map { _ in letter() }, flow: .single, at: 0)
        try swipe(controller, past: reach * 1.2)
        await waitUntil(after: 0.5) { session.currentPage == 1 }
        XCTAssertEqual(session.document.pages.count, 3, "a swipe past any other page turns it")
        XCTAssertEqual(session.currentPage, 1)
        XCTAssertTrue(controller.canvas(forPage: 1)?.accessibilityCustomActions?.contains { $0.name == "Next Page" } ?? false)
        XCTAssertFalse(controller.canvas(forPage: 1)?.accessibilityCustomActions?.contains { $0.name == "Add Page" } ?? false)
    }
}
