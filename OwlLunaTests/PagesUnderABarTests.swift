import XCTest
@testable import OwlLuna

/// The bar is away in every mode but writing. Pages hold still as it comes and goes, and one gone to meanwhile isn't left with its top under it.
@MainActor
final class PagesUnderABarTests: XCTestCase {
    override func setUp() async throws { PagesOnScreen.keepSettings(self) }

    private typealias Enter = @MainActor (EditorMode) async -> Void

    /// Shows the pages twice: under a bar that slides with the view's height, and under one that comes and goes in the app's own order.
    private func eachWay(_ count: Int, flow: PageFlow = .continuous, edge: TrayEdge = .bottom, size: CGSize = PagesOnScreen.portrait,
                         _ body: (PagesOnScreen, Enter, String) async throws -> Void) async throws {
        for isAppsOrder in [false, true] {
            let document = try await PagesOnScreen.document(self, (0..<count).map { _ in PagesOnScreen.letter })
            let shown = try await PagesOnScreen.show(self, document, flow: flow, edge: edge, size: size), slide = shown.putUnderABar()
            await slide(.writing)
            try await body(shown, isAppsOrder ? { await self.enterAsTheAppDoes($0, shown) } : slide, "\(flow.rawValue), \(edge.rawValue), \(isAppsOrder ? "the app's order" : "sliding")")
        }
    }

    /// The tray first, then the bar that comes back lies over the pages, then the view moves, and only then does its height change.
    private func enterAsTheAppDoes(_ mode: EditorMode, _ shown: PagesOnScreen) async {
        let pages = shown.controller, window = shown.window, end: CGFloat = mode == .writing ? 82 : 0
        shown.session.enter(mode)
        pages.toolTrayDidChange()
        guard pages.view.frame.minY != end else { return }
        if end > 0 {
            pages.additionalSafeAreaInsets.top = end
            await waitUntil { pages.view.safeAreaInsets.top >= end }
            pages.additionalSafeAreaInsets.top = 0
        }
        pages.view.frame.origin.y = end
        await waitUntil { abs(pages.view.safeAreaInsets.top - max(0, window.safeAreaInsets.top - end)) < 1 }
        pages.view.frame.size.height = window.bounds.height - end
        pages.view.layoutIfNeeded()
    }

    private func onScreen(_ page: Int, _ shown: PagesOnScreen) throws -> CGFloat {
        shown.controller.view.frame.minY + (try shown.frame(ofPage: page)).minY
    }

    /// How far a page starts below the bar and the tray, in page points. One gone to starts half a margin below them.
    private func clearance(_ page: Int, _ shown: PagesOnScreen) throws -> CGFloat {
        let frame = try shown.frame(ofPage: page)
        return (frame.minY - shown.readable.minY) * PageSize.letter.points.width / frame.width
    }

    /// Scrolls down by `depth`, or to the foot of the pages.
    private func scroll(_ shown: PagesOnScreen, by depth: CGFloat = .greatestFiniteMagnitude) {
        let scroll = shown.scroll, foot = max(-scroll.contentInset.top, scroll.contentSize.height + scroll.contentInset.bottom - scroll.bounds.height)
        scroll.contentOffset.y = min(scroll.contentOffset.y + depth, foot)
    }

    private let atTop = PageStackLayout.margin / 2

    func testAPageOnItsOwnHoldsStillUnlessItIsAtItsTop() async throws {
        for edge in [TrayEdge.bottom, .top] {
            try await eachWay(4, flow: .single, edge: edge) { shown, enter, way in
                shown.session.go(to: 1, animated: false)
                shown.controller.zoom(to: 2)
                let bakes = shown.controller.bakeCount
                for mode in [EditorMode.focus, .finding] {
                    for depth: CGFloat in [0, 30, 200] {
                        let what = "\(way), \(mode), \(depth) pt down"
                        shown.session.go(to: 1, animated: false)
                        scroll(shown, by: depth)
                        let before = try onScreen(1, shown)
                        for _ in 0..<2 {
                            await enter(mode)
                            if depth == 0 {
                                XCTAssertEqual(try clearance(1, shown), atTop, accuracy: 1, "\(what): at its top there too")
                            } else {
                                // With no status bar above, as on a folded iPhone Duo, the page can't be pulled down as far.
                                let lowest = try onScreen(1, shown) + shown.scroll.contentOffset.y + shown.scroll.contentInset.top
                                XCTAssertEqual(try onScreen(1, shown), min(before, lowest), accuracy: 1, "\(what): still where it was on the screen")
                            }
                            await enter(.writing)
                            XCTAssertEqual(try onScreen(1, shown), before, accuracy: 1, "\(what): and where it was with the bar back")
                        }
                    }
                }
                XCTAssertEqual(shown.controller.bakeCount, bakes, "\(way): nothing is laid out again")
                await shown.resize(to: PagesOnScreen.landscape)
                await enter(.writing)
                XCTAssertEqual(try clearance(1, shown), atTop, accuracy: 1, "\(way): turning the iPad goes to the page's top")
            }
        }
    }

    /// With the bar away the whole page fits the view, or nearly, so that there is little or nothing left to scroll.
    func testAPageThatFitsTheViewIsBackWhereItWas() async throws {
        for edge in [TrayEdge.bottom, .top] {
            try await eachWay(4, flow: .single, edge: edge) { shown, enter, way in
                for mode in [EditorMode.focus, .finding] {
                    for depth in [0, 5, 20, CGFloat.greatestFiniteMagnitude] {
                        shown.session.go(to: 2, animated: false)
                        scroll(shown, by: depth)
                        let before = try onScreen(2, shown)
                        for _ in 0..<2 {
                            await enter(mode)
                            await enter(.writing)
                            XCTAssertEqual(try onScreen(2, shown), before, accuracy: 1, "\(way), \(mode), \(depth) pt down")
                        }
                    }
                }
            }
        }
    }

    func testAPageScrolledToItsFootHoldsStill() async throws {
        for flow in [PageFlow.single, .continuous] {
            for zoom: CGFloat in [1, 2] {
                try await eachWay(4, flow: flow) { shown, enter, way in
                    shown.controller.zoom(to: zoom)
                    shown.session.go(to: 3, animated: false)
                    scroll(shown)
                    let before = try onScreen(3, shown)
                    for mode in [EditorMode.focus, .writing, .focus, .writing] {
                        await enter(mode)
                        XCTAssertEqual(try onScreen(3, shown), before, accuracy: 1, "\(way), \(zoom)×: \(mode)")
                    }
                    // The tray goes too, which leaves less to scroll until it is back.
                    await enter(.finding)
                    await enter(.writing)
                    XCTAssertEqual(try onScreen(3, shown), before, accuracy: 1, "\(way), \(zoom)×: after Find")
                }
            }
        }
    }

    func testAPageGoneToWithTheBarAwayIsAtItsTopOnceTheBarIsBack() async throws {
        for edge in [TrayEdge.bottom, .top] {
            try await eachWay(9, edge: edge) { shown, enter, way in
                for mode in [EditorMode.focus, .finding, .selecting] {
                    let what = "\(way), \(mode)"
                    await enter(.writing)
                    shown.session.go(to: 0, animated: false)
                    await enter(mode)
                    shown.session.go(to: 2, animated: false)
                    for next in [mode, .writing, mode, .writing] {
                        await enter(next)
                        XCTAssertEqual(try clearance(2, shown), atTop, accuracy: 1, "\(what), then \(next)")
                    }
                    XCTAssertEqual(shown.session.currentPage, 2, what)

                    await enter(mode)
                    shown.document.removePages([shown.document.pages[2].id])
                    await enter(.writing)
                    XCTAssertEqual(try clearance(2, shown), atTop, accuracy: 1, "\(what): the page that takes a deleted one's place")

                    await enter(mode)
                    shown.session.go(to: 1, animated: false)
                    shown.controller.scrollViewWillBeginDragging(shown.scroll)
                    shown.scroll.contentOffset.y += 30
                    let scrolled = try onScreen(1, shown)
                    await enter(.writing)
                    XCTAssertEqual(try onScreen(1, shown), scrolled, accuracy: 1, "\(what): scrolled since, it holds still")

                    shown.session.go(to: 1, animated: false)
                    let before = try onScreen(1, shown)
                    for next in [mode, .writing] {
                        await enter(next)
                        XCTAssertEqual(try onScreen(1, shown), before, accuracy: 1, "\(what): gone to with the bar there, it holds still in \(next)")
                    }
                }
            }
        }
    }

    /// Fit Page puts a page in the middle of the view, which has more height then. A little way down from its top a tray at the top once lost the place.
    func testAPageFittedWithTheBarAwayIsNotLeftUnderTheBar() async throws {
        for flow in PageFlow.allCases {
            try await eachWay(4, flow: flow, size: PagesOnScreen.landscape) { shown, enter, way in
                shown.session.go(to: 2, animated: false)
                await enter(.focus)
                shown.controller.fit(.page)
                for mode in [EditorMode.writing, .focus, .writing] { await enter(mode) }
                XCTAssertGreaterThanOrEqual(try clearance(2, shown), 0, way)
            }
        }
    }

    func testAPageStillBeingGoneToIsAtItsTopOnceTheBarIsBack() async throws {
        try await eachWay(5) { shown, enter, way in
            shown.session.go(to: 1, animated: false)
            await enter(.focus)
            shown.session.go(to: 3)
            XCTAssertTrue(shown.scroll.isScrollAnimating, way)
            await enter(.writing)
            await PagesOnScreen.pass(0.6)
            XCTAssertEqual(try clearance(3, shown), atTop, accuracy: 1, way)
            XCTAssertEqual(shown.session.currentPage, 3, way)
        }
    }

    /// In a view of this height the stack ends before its last page has come up as far as the others do.
    func testTheLastPageGoneToWithTheBarAwayIsNotLeftUnderTheBar() async throws {
        try await eachWay(4, size: CGSize(width: PagesOnScreen.portrait.width, height: 1160)) { shown, enter, way in
            await enter(.focus)
            shown.session.go(to: 3, animated: false)
            XCTAssertGreaterThanOrEqual(try clearance(3, shown), atTop - 1, way)
            await enter(.writing)
            XCTAssertGreaterThanOrEqual(try clearance(3, shown), atTop - 1, way)
        }
    }
}
