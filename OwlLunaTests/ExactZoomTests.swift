import XCTest
import PencilKit
import UIKit.UIGestureRecognizerSubclass
@testable import OwlLuna

/// A zoom picked by its number is that number exactly, about the middle of what can be read, and holds below what a pinch reaches.
@MainActor
final class ExactZoomTests: XCTestCase {
    override func setUp() async throws { PagesOnScreen.keepSettings(self) }

    private let sheet = PageSize.letter.points
    private let margin = PageStackLayout.margin
    /// Wider than a Letter page, and shorter.
    private var slide: NotebookPage { .template(.blank, color: .white, size: .widescreen) }

    /// The pages in view and one either side are live, whatever their size.
    private func assertOnlyPagesNearbyAreLive(_ controller: PageStackController, of count: Int, _ message: String, line: UInt = #line) {
        let inView = (0..<count).filter { controller.isOnScreen(page: $0) }.count
        XCTAssertGreaterThan(inView, 0, message, line: line)
        XCTAssertLessThanOrEqual(controller.liveCanvasCount, inView + 2, message, line: line)
    }

    // MARK: Picking

    func testEveryLevelIsExactAndKeepsTheMiddleOfWhatCanBeRead() async throws {
        let document = try await PagesOnScreen.document(self, (0..<40).map { _ in PagesOnScreen.letter })
        for edge in TrayEdge.allCases {
            let shown = try await PagesOnScreen.show(self, document, edge: edge, at: 20), controller = shown.controller
            shown.scroll.contentOffset.y += 300
            let page = controller.currentPage, middle = try shown.point(ofPage: page, at: shown.readable.center)
            for level in ZoomLevels.all + ZoomLevels.all.reversed() {
                controller.zoom(to: CGFloat(level) / 100)
                let place = "\(edge.rawValue), \(level)%", now = try shown.point(ofPage: page, at: shown.readable.center)
                XCTAssertEqual(controller.zoom, CGFloat(level) / 100, place)
                XCTAssertEqual(shown.session.zoomPercent, level, place)
                XCTAssertEqual(shown.scroll.zoomScale, 1, "\(place): laid out, not magnified")
                XCTAssertEqual(try shown.frame(ofPage: page).width, CGFloat(level) / 100 * shown.readable.width * sheet.width / (sheet.width + margin * 2),
                               accuracy: 0.5, "\(place): 100% fills the width there is")
                XCTAssertEqual(now.x, middle.x, accuracy: 1, place)
                XCTAssertEqual(now.y, middle.y, accuracy: 1, "\(place): the same point is in the middle")
                XCTAssertEqual(shown.session.currentPage, page, "\(place): the page being read stays current")
                assertOnlyPagesNearbyAreLive(controller, of: 40, place)
            }
        }
    }

    func testEveryLevelIsExactForAPageOnItsOwn() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for edge in [TrayEdge.bottom, .leading] {
            let shown = try await PagesOnScreen.show(self, document, flow: .single, edge: edge, at: 1), controller = shown.controller
            for level in ZoomLevels.all {
                controller.zoom(to: CGFloat(level) / 100)
                let place = "\(edge.rawValue), \(level)%", page = try shown.frame(ofPage: 1)
                XCTAssertEqual(controller.zoom, CGFloat(level) / 100, place)
                XCTAssertEqual(shown.session.zoomPercent, level, place)
                XCTAssertEqual(page.midX, shown.readable.midX, accuracy: 0.5, place)
                XCTAssertEqual(shown.session.currentPage, 1, place)
                XCTAssertEqual(controller.liveCanvasCount, 1, place)
            }
        }
    }

    func testEveryLevelIsExactOnAnOpenWhiteboardAndLeavesThePagesAsTheyWere() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, board])
        let shown = try await PagesOnScreen.show(self, document, edge: .leading), controller = shown.controller
        controller.zoom(to: 0.75)
        shown.session.go(to: 1, animated: false)
        XCTAssertEqual(shown.session.zoomPercent, 100, "the board's own zoom")
        shown.scroll.contentOffset.x += 170
        let middle = try shown.point(ofPage: 1, at: shown.readable.center)
        for level in ZoomLevels.all {
            controller.zoom(to: CGFloat(level) / 100)
            let now = try shown.point(ofPage: 1, at: shown.readable.center)
            XCTAssertEqual(controller.zoom, CGFloat(level) / 100, "\(level)%")
            XCTAssertEqual(shown.session.zoomPercent, level)
            XCTAssertEqual(now.x, middle.x, accuracy: 1, "\(level)%")
            XCTAssertEqual(now.y, middle.y, accuracy: 1, "\(level)%")
        }
        XCTAssertEqual(controller.minimumZoom, Whiteboard.minimumZoom, "a board's limits are its own")
        shown.session.leaveBoard()
        XCTAssertEqual(controller.zoom, 0.75, "the pages behind it keep theirs")
        XCTAssertEqual(shown.session.zoomPercent, 75)
        shown.session.go(to: 1, animated: false)
        XCTAssertEqual(controller.zoom, 5, "and so does the board")
    }

    func testPickingBackWithoutHavingScrolledComesBack() async throws {
        let document = try await PagesOnScreen.document(self, (0..<4).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow), controller = shown.controller
            controller.zoom(to: 1.5)
            shown.scroll.contentOffset = CGPoint(x: 90, y: 70)
            let offset = shown.scroll.contentOffset
            for zoom: CGFloat in [0.25, 5, 0.5, 1.5] { controller.zoom(to: zoom) }
            XCTAssertEqual(shown.scroll.contentOffset.x, offset.x, accuracy: 0.5, "\(flow.rawValue): though all the pages fitted on the way")
            XCTAssertEqual(shown.scroll.contentOffset.y, offset.y, accuracy: 0.5, flow.rawValue)
            controller.zoom(to: 0.25)
            controller.zoom(to: 3)
            shown.scroll.contentOffset.y += 400
            let moved = try shown.point(ofPage: controller.currentPage, at: shown.readable.center), page = controller.currentPage
            controller.zoom(to: 4)
            XCTAssertEqual(try shown.point(ofPage: page, at: shown.readable.center).y, moved.y, accuracy: 1, "\(flow.rawValue): after a scroll, about where that went")
        }
    }

    func testAZoomPickedWhileThePagesAreStillSettling() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        let shown = try await PagesOnScreen.show(self, document, edge: .leading), controller = shown.controller
        // Two changes of width are one drag of a divider only within 0.3 s, which a slow machine needs a few tries for.
        for width in stride(from: CGFloat(820), through: 620, by: -10) where shown.scroll.zoomScale == 1 {
            shown.window.frame.size.width = width
            shown.window.layoutIfNeeded()
            controller.view.layoutIfNeeded()
        }
        try XCTSkipIf(shown.scroll.zoomScale == 1, "every change of width took this machine longer than 0.3 s")
        XCTAssertEqual(shown.session.zoomPercent, 100, "a divider is being dragged: the pages are magnified, at the same zoom")
        let width = controller.view.bounds.width, middle = try shown.point(ofPage: 0, at: shown.readable.center)
        controller.zoom(to: 2)
        func check(_ when: String) throws {
            XCTAssertEqual(controller.zoom, 2, when)
            XCTAssertEqual(shown.scroll.zoomScale, 1, when)
            XCTAssertEqual(try shown.frame(ofPage: 0).width, 2 * (width - ToolTray.lane) * sheet.width / (sheet.width + margin * 2), accuracy: 0.5, when)
            XCTAssertEqual(try shown.point(ofPage: 0, at: shown.readable.center).y, middle.y, accuracy: 1, when)
        }
        try check("at once")
        await PagesOnScreen.pass(0.3)
        try check("once the width has rested")
    }

    func testABoxBeingTypedInIsInSightAtTheZoomPicked() async throws {
        var page = PagesOnScreen.letter
        let box = TextBox(string: "Near the corner", fontSize: 18)
        page.items = [PageItem(content: .text(box), center: CGPoint(x: 110, y: 90), size: CGSize(width: 160, height: box.height(width: 160)))]
        let document = try await PagesOnScreen.document(self, [page, PagesOnScreen.letter])
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow), controller = shown.controller, scroll = shown.scroll
            controller.select(ItemSelection(pageID: page.id, itemID: page.items[0].id))
            controller.editText()
            let words = try XCTUnwrap(scroll.firstView(UITextView.self))
            // iOS ends the typing if the simulator's own keyboard stops, as it can on a slow machine.
            words.inputView = UIView()
            words.reloadInputViews()
            for zoom: CGFloat in [3, 0.5, 4] {
                controller.zoom(to: zoom)
                await waitUntil { !scroll.isScrollAnimating }
                let frame = words.convert(words.bounds, to: controller.view)
                XCTAssertTrue(shown.readable.insetBy(dx: -1, dy: -1).contains(frame), "\(flow.rawValue), \(zoom)×: \(frame) in \(shown.readable)")
                XCTAssertEqual(controller.zoom, zoom, flow.rawValue)
                XCTAssertTrue(words.isFirstResponder, "\(flow.rawValue): and it is still being typed in")
            }
            controller.select(nil)
        }
    }

    // MARK: Another widest page

    func testAWiderPageAddedOrDeletedKeepsTheFigureAndThePlace() async throws {
        for edge in [TrayEdge.bottom, .leading] {
            for zoom: CGFloat in [0.5, 1, 2] {
                let document = try await PagesOnScreen.document(self, (0..<10).map { _ in PagesOnScreen.letter }), wide = slide
                let shown = try await PagesOnScreen.show(self, document, edge: edge, at: 4), controller = shown.controller, scroll = shown.scroll
                controller.zoom(to: zoom)
                // Clear of every page's top: one at the top of the view would stay there, and not the middle.
                scroll.contentOffset.y -= 100
                if zoom > 1 { scroll.contentOffset.x += 80 }
                let read = document.pages[controller.currentPage].id, middle = try shown.point(ofPage: controller.currentPage, at: shown.readable.center)
                func check(_ widest: CGFloat, _ what: String) throws {
                    let place = "\(edge.rawValue), \(zoom)×, \(what)", index = try XCTUnwrap(document.index(of: read)), page = try shown.frame(ofPage: index)
                    XCTAssertEqual(controller.zoom, zoom, place)
                    XCTAssertEqual(shown.session.zoomPercent, Int(zoom * 100), place)
                    XCTAssertEqual(scroll.zoomScale, 1, "\(place): laid out, not magnified")
                    XCTAssertEqual(page.width, zoom * shown.readable.width * sheet.width / (widest + margin * 2), accuracy: 0.5, "\(place): 100% is the widest page filling the width")
                    XCTAssertEqual(shown.session.currentPage, index, "\(place): the same page is current")
                    let now = try shown.point(ofPage: index, at: shown.readable.center), onScreen = sheet.width / page.width
                    XCTAssertEqual(now.x, middle.x, accuracy: onScreen, "\(place): the same point is in the middle, to a point on the screen")
                    XCTAssertEqual(now.y, middle.y, accuracy: onScreen, place)
                    if zoom <= 1 {
                        XCTAssertEqual(page.midX, shown.readable.midX, accuracy: 1, "\(place): the pages stay in the middle")
                        XCTAssertEqual(scroll.contentInset.left + scroll.contentSize.width + scroll.contentInset.right, scroll.bounds.width, accuracy: 0.001,
                                       "\(place): nothing to scroll sideways")
                    }
                }
                document.insertPages([wide], at: 1)
                try check(wide.size.width, "a wider page added above")
                document.removePages([wide.id])
                try check(sheet.width, "the widest page deleted")
                document.insertPages([wide], at: 9)
                try check(wide.size.width, "a wider page added below")
                document.insertPages([slide], at: 0)
                try check(wide.size.width, "another as wide")
            }
        }
    }

    /// However the pages come to be laid out again, they are the size they are now.
    func testThePagesAreTheSameSizeOnceTheIPadIsTurnedOrTheNotebookOpenedAgain() async throws {
        let wide = slide
        for isAdded in [true, false] {
            let document = try await PagesOnScreen.document(self, (isAdded ? [] : [wide]) + (0..<4).map { _ in PagesOnScreen.letter })
            let shown = try await PagesOnScreen.show(self, document, at: isAdded ? 0 : 1), session = shown.session, controller = shown.controller
            if isAdded { document.insertPages([wide], at: 1) } else { document.removePages([wide.id]) }
            let page = try shown.frame(ofPage: 0), what = isAdded ? "a wider page added" : "the widest deleted"
            func check(_ now: CGRect, _ when: String) {
                XCTAssertEqual(now.minX, page.minX, accuracy: 0.5, "\(what), \(when)")
                XCTAssertEqual(now.minY, page.minY, accuracy: 0.5, "\(what), \(when)")
                XCTAssertEqual(now.width, page.width, accuracy: 0.5, "\(what), \(when)")
            }
            await shown.resize(to: PagesOnScreen.landscape)
            await shown.resize(to: PagesOnScreen.portrait)
            check(try shown.frame(ofPage: 0), "turned and back")
            shown.move(to: .top)
            XCTAssertEqual(try shown.frame(ofPage: 0).width, page.width, accuracy: 0.5, "\(what): a tray at the top takes no width")
            shown.move(to: .bottom)
            check(try shown.frame(ofPage: 0), "the tray moved and back")

            session.setZoomLocked(true)
            if isAdded {
                session.go(to: 1, animated: false)
                controller.fit(.width)
                XCTAssertEqual(session.zoomPercent, 100, "the widest page fills the width at 100%")
                session.go(to: 0, animated: false)
            }
            shown.window.isHidden = true
            check(try await PagesOnScreen.show(self, document).frame(ofPage: 0), "opened again, locked")
            session.setZoomLocked(false)
            check(try await PagesOnScreen.show(self, document).frame(ofPage: 0), "and unlocked")
        }
    }

    func testAWiderPageWaitsForAStrokeOrAPinchToEnd() async throws {
        let document = try await PagesOnScreen.document(self, (0..<6).map { _ in PagesOnScreen.letter }), wide = [slide, slide]
        let shown = try await PagesOnScreen.show(self, document, at: 2), controller = shown.controller, session = shown.session, scale = sheet.width / (960 + margin * 2)
        shown.scroll.contentOffset.y += 240
        await waitUntil { controller.canvas(forPage: 2)?.isLoaded == true }
        var bakes = controller.bakeCount, before = try shown.frame(ofPage: 2)
        let middle = try shown.point(ofPage: 2, at: shown.readable.center), lift = try shown.touch(page: 2)
        document.insertPages([wide[0]], at: 0)
        for _ in 0..<3 { await PagesOnScreen.pass(CanvasRest.liftPause) }
        XCTAssertEqual(controller.bakeCount, bakes, "not under a pen that is drawing")
        XCTAssertEqual(try shown.frame(ofPage: 3).minX, before.minX, accuracy: 1, "nothing moves under it")
        XCTAssertEqual(try shown.frame(ofPage: 3).minY, before.minY, accuracy: 1)
        XCTAssertEqual(try shown.frame(ofPage: 3).width, before.width, accuracy: 0.001)
        lift()
        await waitUntil { controller.bakeCount != bakes }
        XCTAssertEqual(try shown.frame(ofPage: 3).width, shown.readable.width * scale, accuracy: 0.5, "once it has lifted")
        XCTAssertEqual(try shown.point(ofPage: 3, at: shown.readable.center).y, middle.y, accuracy: 1)
        XCTAssertEqual(session.zoomPercent, 100)

        document.removePages([wide[0].id])
        bakes = controller.bakeCount
        before = try shown.frame(ofPage: 2)
        var held = CGRect.zero
        try shown.pinch(by: 1.5) {
            before = try shown.frame(ofPage: 2)
            document.insertPages([wide[1]], at: 0)
            held = try shown.frame(ofPage: 3)
            XCTAssertEqual(controller.bakeCount, bakes, "nor in the middle of a pinch")
            XCTAssertEqual(held.minX, before.minX, accuracy: 1)
            XCTAssertEqual(held.minY, before.minY, accuracy: 1)
            XCTAssertEqual(held.width, before.width, accuracy: 0.001)
        }
        let after = try shown.frame(ofPage: 3)
        XCTAssertEqual(after.width, held.width, accuracy: 0.5, "the pages stay at the size they were pinched to")
        XCTAssertEqual(after.minX, held.minX, accuracy: 1)
        XCTAssertEqual(after.minY, held.minY, accuracy: 1)
        XCTAssertEqual(controller.zoom * shown.readable.width * scale, after.width, accuracy: 0.5, "and the zoom is what that is now")
        XCTAssertEqual(session.zoomPercent, Int((controller.zoom * 100).rounded()))
    }

    func testAWiderPageAddedBehindAnOpenWhiteboardOrWhilePresenting() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white), wide = slide
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, board, PagesOnScreen.letter])
        let shown = try await PagesOnScreen.show(self, document, edge: .leading, at: 1), controller = shown.controller, session = shown.session
        XCTAssertEqual(controller.openBoardID, board.id)
        controller.zoom(to: 1.5)
        shown.scroll.contentOffset.x += 170
        let before = try shown.frame(ofPage: 1), middle = CGPoint(x: (shown.pageArea.midX - before.minX) / before.width, y: (shown.pageArea.midY - before.minY) / before.height)
        document.insertPages([wide], at: 3)
        let after = try shown.frame(ofPage: 1)
        XCTAssertEqual(controller.zoom, 1.5)
        XCTAssertEqual(session.zoomPercent, 150)
        XCTAssertEqual(after.width, before.width * (sheet.width + margin * 2) / (wide.size.width + margin * 2), accuracy: 1, "the board's 100% follows the pages' too")
        XCTAssertEqual((shown.pageArea.midX - after.minX) / after.width, middle.x, accuracy: 1e-4, "about the same middle")
        XCTAssertEqual((shown.pageArea.midY - after.minY) / after.height, middle.y, accuracy: 1e-4)
        document.removePages([wide.id])
        XCTAssertEqual(try shown.frame(ofPage: 1).width, before.width, accuracy: 1)

        session.go(to: 0, animated: false)
        session.enter(.presenting)
        document.insertPages([wide], at: 0)
        XCTAssertEqual(session.currentPage, 1, "the page being presented")
        let page = try shown.frame(ofPage: 1), safe = controller.view.safeAreaInsets
        let bounds = controller.view.bounds.inset(by: UIEdgeInsets(top: safe.top, left: 0, bottom: safe.bottom, right: 0))
        XCTAssertTrue(bounds.insetBy(dx: -1, dy: -1).contains(page), "still shows whole: \(page) in \(bounds)")
        XCTAssertEqual(page.midX, bounds.midX, accuracy: 1)
        session.enter(.writing)
        controller.toolTrayDidChange()
        XCTAssertEqual(session.zoomPercent, 100)
        XCTAssertEqual(try shown.frame(ofPage: 1).width, shown.readable.width * sheet.width / (wide.size.width + margin * 2), accuracy: 0.5)
    }

    // MARK: Below what a pinch reaches

    func testALevelBelowTheSmallestZoomHolds() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow), controller = shown.controller
            XCTAssertEqual(controller.minimumZoom, 1, "upright, a page fits the view at 100%")
            controller.zoom(to: 0.25)
            func check(_ when: String) {
                XCTAssertEqual(controller.zoom, 0.25, "\(flow.rawValue), \(when)")
                XCTAssertEqual(shown.session.zoomPercent, 25, "\(flow.rawValue), \(when)")
                XCTAssertEqual(shown.scroll.zoomScale, 1, "\(flow.rawValue), \(when)")
            }
            shown.session.go(to: 1, animated: false)
            check("another page")
            shown.session.step(1)
            check("the next page")
            await shown.resize(to: PagesOnScreen.landscape)
            check("turned")
            await shown.resize(to: PagesOnScreen.portrait)
            check("turned back")
            await shown.resize(to: CGSize(width: 834, height: 1100))
            check("another height")
            for edge in [TrayEdge.trailing, .top, .bottom] {
                shown.move(to: edge)
                check("the tray at \(edge.rawValue)")
            }
            shown.session.enter(.presenting)
            shown.session.enter(.writing)
            check("after presenting")

            // Another tab and back.
            let place = try XCTUnwrap(controller.place())
            XCTAssertEqual(place.zoom, 0.25, accuracy: 1e-9)
            shown.window.isHidden = true
            let back = try await PagesOnScreen.show(self, document, flow: flow, place: place)
            XCTAssertEqual(back.controller.zoom, 0.25, accuracy: 1e-9, flow.rawValue)
            await back.resize(to: PagesOnScreen.landscape)
            await back.resize(to: PagesOnScreen.portrait)
            XCTAssertEqual(back.controller.zoom, 0.25, accuracy: 1e-9, "\(flow.rawValue): it still holds")
        }
    }

    func testAPinchFromBelowTheSmallestZoomGoesUpWithoutAJump() async throws {
        let document = try await PagesOnScreen.document(self, (0..<8).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow, at: 3), controller = shown.controller
            controller.zoom(to: 0.25)
            /// Where the current page is, which must be the same before and after the pages are laid out for a new zoom.
            func check(by scale: CGFloat, to zoom: CGFloat, _ message: String) throws {
                let start = try shown.frame(ofPage: 3)
                var held = CGRect.zero
                try shown.pinch(by: scale) { held = try shown.frame(ofPage: 3) }
                let end = try shown.frame(ofPage: 3)
                XCTAssertEqual(held.width, start.width * scale, accuracy: 0.5, "\(flow.rawValue), \(message)")
                XCTAssertEqual(end.width, held.width, accuracy: 0.5, "\(flow.rawValue), \(message): no jump at the end")
                XCTAssertEqual(end.minX, held.minX, accuracy: 0.5, "\(flow.rawValue), \(message)")
                XCTAssertEqual(end.minY, held.minY, accuracy: 0.5, "\(flow.rawValue), \(message)")
                XCTAssertEqual(controller.zoom, zoom, accuracy: 0.001, "\(flow.rawValue), \(message)")
            }
            try check(by: 2, to: 0.5, "still below it")
            XCTAssertEqual(controller.minimumZoom, 0.25, "it can go back down to what was picked")
            shown.session.go(to: 3, animated: false)
            XCTAssertEqual(controller.zoom, 0.5, accuracy: 0.001, "and stays where the pinch left it")
            try check(by: 0.6, to: 0.3, "back down")
            try check(by: 5, to: 1.5, "to where a pinch reaches")
            XCTAssertEqual(controller.minimumZoom, 1, "the limits are as before")
            XCTAssertEqual(shown.scroll.minimumZoomScale, 1 / controller.zoom, accuracy: 0.001)
            controller.zoom(to: 0.25)
            controller.fit(.width)
            XCTAssertEqual(controller.minimumZoom, 1, "after a fit too")
        }
    }

    // MARK: The page being read

    func testAPageGoneToAtTheSmallestLevelIsTheCurrentPage() async throws {
        let document = try await PagesOnScreen.document(self, (0..<12).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document), session = shown.session, controller = shown.controller
        controller.zoom(to: 0.25)
        XCTAssertEqual(session.currentPage, 0)
        for page in 1..<12 {
            session.step(1)
            await waitUntil { !shown.scroll.isScrollAnimating }
            XCTAssertEqual(session.currentPage, page, "each step is one page")
        }
        session.go(to: 0, animated: false)
        let match = FindMatch(pageID: document.pages[8].id, page: 8, rect: CGRect(x: 100, y: 300, width: 80, height: 20))
        controller.setFinding(true)
        controller.showFind([match], current: match)
        await waitUntil { !shown.scroll.isScrollAnimating }
        XCTAssertEqual(session.currentPage, 8, "and so is the page Find goes to")
        controller.setFinding(false)
        session.go(to: 4, animated: false)
        XCTAssertEqual(session.currentPage, 4)
        XCTAssertNotEqual(controller.currentPage, 4, "though the line that picks the current page is on a later one")
        controller.toolTrayDidChange()
        await shown.resize(to: CGSize(width: 834, height: 1100))
        XCTAssertEqual(session.currentPage, 4)
        controller.fit(.page)
        XCTAssertEqual(session.currentPage, 4, "Fit Page takes the page that was gone to")
        XCTAssertTrue(shown.readable.contains(try shown.frame(ofPage: 4).center))

        controller.zoom(to: 0.25)
        session.go(to: 2, animated: false)
        controller.scrollViewWillBeginDragging(shown.scroll)
        shown.scroll.contentOffset.y += 5
        XCTAssertEqual(session.currentPage, controller.currentPage, "a scroll lets go of it")
        session.go(to: 2, animated: false)
        controller.scrollBy(viewportFraction: 0.1)
        XCTAssertEqual(session.currentPage, controller.currentPage, "and so does one with the keys")
    }

    func testThePageAfterADeletedOneIsCurrentAndAnotherDeletedChangesNothing() async throws {
        // Of 14 pages the scroll can come to its end, or every one can show; of 40, the page can stay where it is.
        for (kind, page, count) in [("Letter", PagesOnScreen.letter, 14), ("slides", slide, 14), ("Letter", PagesOnScreen.letter, 40), ("slides", slide, 40)] {
            for size in [PagesOnScreen.portrait, PagesOnScreen.landscape, CGSize(width: 402, height: 874)] {
                for level in [50, 25] {
                    let document = try await PagesOnScreen.document(self, (0..<count).map { _ in page.duplicated() }), ids = document.pages.map(\.id)
                    let shown = try await PagesOnScreen.show(self, document, size: size), session = shown.session
                    let place = "\(count) \(kind) pages, \(Int(size.width)) wide, \(level)%"
                    shown.controller.zoom(to: CGFloat(level) / 100)
                    session.go(to: 4, animated: false)
                    XCTAssertEqual(session.currentPage, 4, place)
                    document.removePages([ids[4]])
                    XCTAssertEqual(session.currentPage, 4, "\(place): the page after it takes its place")
                    shown.controller.toolTrayDidChange()
                    XCTAssertEqual(session.currentPage, 4, place)

                    // Others, below it and above.
                    let before = try shown.frame(ofPage: 4)
                    for other in [[shown.controller.currentPage == 4 ? 5 : shown.controller.currentPage], [5, 6], [1]] {
                        document.removePages(other.map { document.pages[$0].id })
                        XCTAssertEqual(document.pages[session.currentPage].id, ids[5], "\(place): without \(other), the page being read is still current")
                        if count == 40 { XCTAssertEqual(try shown.frame(ofPage: session.currentPage).minY, before.minY, accuracy: 1, "\(place): and where it was") }
                    }
                    document.insertPages([page.duplicated()], at: 0)
                    XCTAssertEqual(document.pages[session.currentPage].id, ids[5], "\(place): nor does one added")
                    shown.window.isHidden = true
                }
            }
        }
    }

    /// Nothing holds a page that is current because the line is on it, or because it is the last and the scroll at its end.
    func testThePageBeingReadStaysCurrentThoughAnotherMovesItOffTheLine() async throws {
        for zoom: CGFloat in [0.25, 1] {
            let document = try await PagesOnScreen.document(self, (0..<20).map { _ in slide })
            let shown = try await PagesOnScreen.show(self, document, size: CGSize(width: 402, height: 874)), controller = shown.controller, session = shown.session
            controller.zoom(to: zoom)
            if zoom < 1 {
                controller.scrollViewWillBeginDragging(shown.scroll)
                shown.scroll.contentOffset.y += 16
            } else {
                session.go(to: 19, animated: false)
            }
            let read = document.pages[session.currentPage].id, what = zoom < 1 ? "one deleted above, near the top" : "one added after the last"
            XCTAssertEqual(session.currentPage, controller.currentPage, "\(what): nothing holds it")
            if zoom < 1 { document.removePages([document.pages[1].id]) } else { document.insertPages([slide], at: 20) }
            XCTAssertEqual(document.pages[session.currentPage].id, read, "\(what): the page being read is still current")
            XCTAssertNotEqual(session.currentPage, controller.currentPage, "\(what): though the line is on another now")
        }
    }

    /// The scroll goes on while the pages change, and ends at the page it was for.
    func testAPageBeingGoneToIsReachedThoughOthersComeAndGoOnTheWay() async throws {
        let document = try await PagesOnScreen.document(self, (0..<12).map { _ in PagesOnScreen.letter }), goal = document.pages[8].id
        let shown = try await PagesOnScreen.show(self, document), session = shown.session, scroll = shown.scroll
        let changes: [(String, () -> Void)] = [("a page added above", { document.insertPages([PagesOnScreen.letter], at: 5) }),
                                               ("one added below", { document.insertPages([PagesOnScreen.letter], at: 11) }),
                                               ("one deleted above", { document.removePages([document.pages[5].id]) })]
        for (what, change) in changes {
            session.go(to: 0, animated: false)
            session.go(to: try XCTUnwrap(document.index(of: goal)))
            await waitUntil(every: 0.005) { scroll.contentOffset.y > 1500 }
            change()
            await waitUntil { !scroll.isScrollAnimating }
            let index = try XCTUnwrap(document.index(of: goal)), page = try shown.frame(ofPage: index)
            XCTAssertEqual(session.currentPage, index, what)
            XCTAssertEqual(page.minY, shown.readable.minY + margin / 2 * page.width / sheet.width, accuracy: 1, what)
        }
    }

    func testInkCarriedToAnEdgeLetsGoOfThePageGoneTo() async throws {
        let document = try await PagesOnScreen.document(self, (0..<30).map { _ in PagesOnScreen.letter }), page = document.pages[6].id
        _ = await document.ink(page)
        document.replaceInk(page, with: PKDrawing(strokes: [stroke(from: CGPoint(x: 100, y: 400), to: CGPoint(x: 500, y: 400))]))
        let shown = try await PagesOnScreen.show(self, document), controller = shown.controller, session = shown.session, scroll = shown.scroll
        shown.toolbox.take(.lasso)
        controller.zoom(to: 0.25)
        let everything = [CGPoint(x: -5000, y: -50000), CGPoint(x: 5000, y: -50000), CGPoint(x: 5000, y: 50000), CGPoint(x: -5000, y: 50000)]
        let lasso = try XCTUnwrap(scroll.firstView(InkLassoOverlay.self)?.gestureRecognizers?.lazy.compactMap { $0 as? GripPan }.first)
        for scrolls in ["held at an edge", "two fingers"] {
            await waitUntil { lasso.state == .possible }
            session.go(to: 6, animated: false)
            await waitUntil { controller.canvas(forPage: 6)?.isLoaded == true }
            controller.catchInk(inside: everything)
            XCTAssertEqual(session.inkSelectionCount, 1)
            XCTAssertEqual(session.currentPage, 6)
            XCTAssertEqual(controller.currentPage, 7, "it is held, with the line on the next")
            let frame = try shown.frame(ofPage: 6), scale = frame.width / sheet.width
            let finger = Finger(at: controller.view.convert(CGPoint(x: frame.midX, y: frame.minY + 400 * scale), to: nil))
            lasso.touchesBegan([finger], with: UIEvent())
            lasso.state = .began
            controller.perform(NSSelectorFromString("lassoPanned:"), with: lasso)
            if scrolls == "two fingers" {
                controller.perform(NSSelectorFromString("scrolledUnderHeldInk:"), with: TwoFingers())
                XCTAssertGreaterThan(controller.currentPage, 7, scrolls)
            } else {
                // A recogniser with no real touch is in the top corner of the view, where held ink scrolls the pages.
                lasso.setTranslation(CGPoint(x: 0, y: 100), in: controller.view)
                await waitUntil { controller.currentPage < 6 }
                XCTAssertLessThan(controller.currentPage, 6, scrolls)
            }
            XCTAssertEqual(session.currentPage, controller.currentPage, "\(scrolls): the page under the line is the current one")
            withExtendedLifetime(finger) { controller.clearInkSelection() }
        }
    }

    func testTheFirstAndTheLastPageHaveTheirTurnAtTheEndsOfTheScroll() async throws {
        let document = try await PagesOnScreen.document(self, (0..<12).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document, at: 5), scroll = shown.scroll
        shown.controller.zoom(to: 0.25)
        shown.controller.scrollViewWillBeginDragging(scroll)
        scroll.contentOffset.y = -scroll.contentInset.top
        XCTAssertEqual(shown.session.currentPage, 0, "though the line that picks the current page is on the next one")
        scroll.contentOffset.y = scroll.contentSize.height + scroll.contentInset.bottom - scroll.bounds.height
        XCTAssertEqual(shown.session.currentPage, 11)
    }

    func testATouchDoesNotChangeTheCurrentPageWhileEveryPageShows() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document), session = shown.session, controller = shown.controller, scroll = shown.scroll
        controller.zoom(to: 0.25)
        for page in 0..<3 {
            session.go(to: page, animated: false)
            let offset = scroll.contentOffset
            controller.scrollViewWillBeginDragging(scroll)
            scroll.contentOffset.y += 20
            scroll.contentOffset = offset
            controller.scrollViewDidEndDragging(scroll, willDecelerate: false)
            XCTAssertEqual(session.currentPage, page, "there is nowhere to scroll to")
            shown.pinch(by: 1)
            XCTAssertEqual(session.currentPage, page, "nor did a pinch change anything")
        }
        session.go(to: 0, animated: false)
        shown.pinch(by: 8)
        XCTAssertNotEqual(session.currentPage, 0, "zoomed in on another page, that one is current")
        XCTAssertEqual(session.currentPage, controller.currentPage)
    }

    func testThePlaceIsKeptAtTheSmallestLevelWithAPageHeldCurrent() async throws {
        let document = try await PagesOnScreen.document(self, (0..<20).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document, at: 9), session = shown.session, controller = shown.controller
        // The page's upper part in the middle of the view, so that zoomed out the page is well below the line.
        shown.scroll.contentOffset.y -= 250
        XCTAssertEqual(controller.currentPage, 9)
        controller.zoom(to: 0.25)
        XCTAssertEqual(session.currentPage, 9)
        XCTAssertNotEqual(controller.currentPage, 9, "it is held")
        let bounds = controller.view.bounds, middle = try shown.point(ofPage: 9, at: bounds.center)
        await shown.resize(to: PagesOnScreen.landscape)
        XCTAssertEqual(try shown.point(ofPage: 9, at: controller.view.bounds.center).y, middle.y, accuracy: 4, "what was in the middle stays there as the iPad turns")
        XCTAssertEqual(session.currentPage, 9)
        await shown.resize(to: PagesOnScreen.portrait)
        XCTAssertEqual(try shown.point(ofPage: 9, at: bounds.center).y, middle.y, accuracy: 4)

        let before = try shown.frame(ofPage: 9), place = try XCTUnwrap(controller.place())
        shown.window.isHidden = true
        let back = try await PagesOnScreen.show(self, document, place: place), after = try back.frame(ofPage: 9)
        XCTAssertEqual(after.minY, before.minY, accuracy: 1, "a tab comes back as it was left")
        XCTAssertEqual(back.session.currentPage, 9, "on the same page")
    }

    // MARK: The percent

    func testThePercentFollowsAPinchWithinTheLimits() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document), session = shown.session, scroll = shown.scroll
        XCTAssertEqual(session.zoomPercent, 100)
        shown.pinch(by: 1.236) {
            XCTAssertEqual(session.zoomPercent, 124, "live, and rounded")
            let same = expectation(description: "told of a change that rounds to the same number")
            same.isInverted = true
            withObservationTracking { _ = session.zoomPercent } onChange: { same.fulfill() }
            scroll.zoomScale = 1.2361
            scroll.zoomScale = 1.2358
            wait(for: [same], timeout: 0.05)
            scroll.zoomScale = 2.004
            XCTAssertEqual(session.zoomPercent, 200)
        }
        XCTAssertEqual(session.zoomPercent, 200)

        shown.controller.zoom(to: 1)
        shown.controller.scrollViewWillBeginZooming(scroll, with: nil)
        scroll.minimumZoomScale = 0.5
        scroll.zoomScale = 0.7
        XCTAssertEqual(session.zoomPercent, 100, "pinched past the smallest zoom, which it springs back to")
        scroll.zoomScale = 1
        shown.controller.scrollViewDidEndZooming(scroll, with: nil, atScale: 1)
        shown.controller.zoom(to: 5)
        shown.controller.scrollViewWillBeginZooming(scroll, with: nil)
        scroll.maximumZoomScale = 2
        scroll.zoomScale = 1.2
        XCTAssertEqual(session.zoomPercent, 500, "and past the largest")
        scroll.zoomScale = 1
        shown.controller.scrollViewDidEndZooming(scroll, with: nil, atScale: 1)

        shown.controller.fit(.width)
        XCTAssertEqual(session.zoomPercent, 100)
        await shown.resize(to: PagesOnScreen.landscape)
        XCTAssertEqual(session.zoomPercent, 100, "100% is the page filling the width, however wide")
        shown.controller.fit(.page)
        XCTAssertEqual(session.zoomPercent, Int((shown.controller.zoom * 100).rounded()))
        XCTAssertLessThan(session.zoomPercent, 60)
    }

    // MARK: Many pages at once

    func testEveryPageInViewIsDrawnAtTheSmallestLevel() async throws {
        let pages = (0..<30).map { index in NotebookPage.template(.grid, color: index.isMultiple(of: 2) ? .white : .sage, size: .widescreen) }
        let document = try await PagesOnScreen.document(self, pages)
        for page in pages {
            _ = await document.ink(page.id)
            document.replaceInk(page.id, with: PKDrawing(strokes: [stroke(from: CGPoint(x: 100, y: 270), to: CGPoint(x: 860, y: 270), width: 40)]))
        }
        let shown = try await PagesOnScreen.show(self, document, edge: .top, at: 12), controller = shown.controller
        controller.zoom(to: 0.25)
        let inView = pages.indices.filter { controller.isOnScreen(page: $0) }
        XCTAssertGreaterThan(inView.count, 8)
        assertOnlyPagesNearbyAreLive(controller, of: pages.count, "25%")
        await waitUntil { controller.isPaperDrawn && inView.allSatisfy { controller.canvas(forPage: $0)?.isLoaded == true } }
        XCTAssertTrue(controller.isPaperDrawn)

        /// How dark the screen is at a spot of a page.
        func darkness(_ point: CGPoint, ofPage index: Int, in image: CGImage) throws -> CGFloat {
            let frame = try shown.frame(ofPage: index), scale = frame.width / 960
            let spot = CGPoint(x: frame.minX + point.x * scale, y: frame.minY + point.y * scale)
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: -spot.x.rounded(), y: spot.y.rounded() + 1 - CGFloat(image.height),
                                           width: CGFloat(image.width), height: CGFloat(image.height)))
            return 1 - (CGFloat(pixel[0]) + CGFloat(pixel[1]) + CGFloat(pixel[2])) / 765
        }
        func picture() throws -> CGImage {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            // As the screen has it: asked for its updates too, PencilKit would draw for the picture.
            let image = UIGraphicsImageRenderer(bounds: controller.view.bounds, format: format).image { _ in
                controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: false)
            }
            return try XCTUnwrap(image.cgImage)
        }
        let area = shown.readable
        let whole = try inView.filter { area.contains(try shown.frame(ofPage: $0)) }
        XCTAssertGreaterThan(whole.count, 6)
        var pale: [Int] = []
        await waitUntil(20, every: 0.2) {
            guard let image = try? picture() else { return false }
            pale = whole.filter { ((try? darkness(CGPoint(x: 480, y: 270), ofPage: $0, in: image)) ?? 0) < 0.6 }
            return pale.isEmpty
        }
        XCTAssertEqual(pale, [], "the ink of every page in view shows")
    }
}

/// Two fingers that have just pushed the pages up.
private final class TwoFingers: UIPanGestureRecognizer {
    override var state: UIGestureRecognizer.State {
        get { .changed }
        set {}
    }

    override func translation(in view: UIView?) -> CGPoint { CGPoint(x: 0, y: -300) }
}

/// A touch at a place of the window.
private final class Finger: UITouch {
    private let place: CGPoint

    init(at place: CGPoint) {
        self.place = place
        super.init()
    }

    override func location(in view: UIView?) -> CGPoint { view?.convert(place, from: nil) ?? place }
}

private extension UIView {
    func firstView<View: UIView>(_ kind: View.Type) -> View? {
        subviews.lazy.compactMap { $0 as? View ?? $0.firstView(kind) }.first
    }
}
