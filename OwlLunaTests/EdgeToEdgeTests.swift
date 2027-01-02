import PencilKit
import XCTest
@testable import OwlLuna

/// Edge to Edge in More › View: at 100% the pages reach both sides of the view, with no margin there.
@MainActor
final class EdgeToEdgeTests: XCTestCase {
    override func setUp() async throws { PagesOnScreen.keepSettings(self) }

    private let margin = PageStackLayout.margin, letter = PageSize.letter.points.width

    private func setEdgeToEdge(_ isOn: Bool) { UserDefaults.standard.set(isOn, forKey: SettingsKey.edgeToEdge) }

    /// Switches it under open pages, which follow at once and are laid out only once.
    private func setEdgeToEdge(_ isOn: Bool, under shown: PagesOnScreen, _ place: String = "") async {
        let bakes = shown.controller.bakeCount
        setEdgeToEdge(isOn)
        await waitUntil(5) { shown.controller.bakeCount != bakes }
        await PagesOnScreen.pass(0.05)
        XCTAssertEqual(shown.controller.bakeCount, bakes + 1, place)
    }

    // MARK: Room

    func testThePagesReachBothSidesWithNothingToScrollSideways() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in .template(.blank, color: .white, size: .a4) })
        setEdgeToEdge(true)
        for flow in PageFlow.allCases {
            for edge in TrayEdge.allCases {
                let shown = try await PagesOnScreen.show(self, document, flow: flow, edge: edge), scroll = shown.scroll
                let place = "\(flow.rawValue), \(edge.rawValue)", room = shown.readable, page = try shown.frame(ofPage: 0)
                XCTAssertEqual(shown.controller.zoom, 1, place)
                XCTAssertEqual(shown.session.zoomPercent, 100, place)
                XCTAssertEqual(page.minX, room.minX, accuracy: 0.5, "\(place): from the edge of the view, or the tray")
                XCTAssertEqual(page.maxX, room.maxX, accuracy: 0.5, "\(place): to the other")
                if flow == .continuous { XCTAssertEqual(page.minY, room.minY + margin / 2 * page.width / PageSize.a4.points.width, accuracy: 1, "\(place): the gap above stays") }
                for zoom: CGFloat in [1, 0.75, 0.5, 0.25] {
                    shown.controller.zoom(to: zoom)
                    let inset = scroll.contentInset
                    XCTAssertEqual(inset.left + scroll.contentSize.width + inset.right, scroll.bounds.width, accuracy: 1e-6, "\(place), \(zoom)×: nothing to scroll sideways")
                    XCTAssertEqual(try shown.frame(ofPage: shown.controller.currentPage).midX, room.midX, accuracy: 0.5, "\(place), \(zoom)×")
                }
                shown.controller.zoom(to: 2)
                let index = shown.controller.currentPage, inset = scroll.contentInset
                scroll.contentOffset.x = -inset.left
                XCTAssertEqual(try shown.frame(ofPage: index).minX, room.minX, accuracy: 0.5, "\(place): zoomed in, it scrolls as far as its left edge")
                scroll.contentOffset.x = scroll.contentSize.width + inset.right - scroll.bounds.width
                XCTAssertEqual(try shown.frame(ofPage: index).maxX, room.maxX, accuracy: 0.5, "\(place): and its right")
            }
        }
    }

    func testASwipePastTheSideStillTurnsThePage() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        setEdgeToEdge(true)
        let shown = try await PagesOnScreen.show(self, document, flow: .single), scroll = shown.scroll
        for (distance, page) in [(80, 1), (80, 2), (-80, 1)] as [(CGFloat, Int)] {
            shown.controller.scrollViewWillBeginDragging(scroll)
            scroll.contentOffset.x += distance
            shown.controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
            XCTAssertEqual(shown.session.currentPage, page)
            XCTAssertEqual(try shown.frame(ofPage: page).minX, 0, accuracy: 0.5)
        }
    }

    /// Issue 92: a 4:3 page is the shape of a 13-inch iPad, 1032 by 1376 points held upright.
    func testAPresentedFourThreePageFillsA13InchIPad() async throws {
        let document = try await PagesOnScreen.document(self, [.template(.grid, color: .white, size: .fourThree)])
        setEdgeToEdge(true)
        let shown = try await PagesOnScreen.show(self, document, size: CGSize(width: 1032, height: 1376)), view = try XCTUnwrap(shown.controller.view)
        // The status bar is away while presenting, and nothing of the safe area is left at the top.
        shown.controller.additionalSafeAreaInsets.top = -view.safeAreaInsets.top
        view.layoutIfNeeded()
        XCTAssertEqual(view.safeAreaInsets.top, 0)
        shown.session.enter(.presenting)
        shown.controller.toolTrayDidChange()
        let page = try shown.frame(ofPage: 0)
        XCTAssertEqual(page.minX, 0, accuracy: 0.5)
        XCTAssertEqual(page.minY, 0, accuracy: 0.5)
        XCTAssertEqual(page.width, 1032, accuracy: 0.5)
        XCTAssertEqual(page.height, 1376, accuracy: 0.5)
    }

    func testFitPageLeavesNoMargin() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, .template(.blank, color: .white, size: .a5)])
        setEdgeToEdge(true)
        for size in [PagesOnScreen.portrait, PagesOnScreen.landscape] {
            let shown = try await PagesOnScreen.show(self, document, size: size), room = shown.readable
            for index in 0...1 {
                shown.session.go(to: index, animated: false)
                shown.controller.fit(.page)
                let page = try shown.frame(ofPage: index)
                XCTAssertEqual(max(page.width / room.width, page.height / room.height), 1, accuracy: 0.001, "it reaches the sides or the top and foot")
                XCTAssertTrue(room.insetBy(dx: -0.5, dy: -0.5).contains(page), "\(page) in \(room)")
                shown.controller.fit(.width)
                XCTAssertEqual(try shown.frame(ofPage: index).width, room.width, accuracy: 0.5, "a narrower page fills the width as well")
            }
        }
    }

    // MARK: Switching it

    func testThePlaceBeingReadAndTheZoomAreKeptAndComeBackExactly() async throws {
        let document = try await PagesOnScreen.document(self, (0..<6).map { _ in PagesOnScreen.letter })
        for (flow, zoom) in [(PageFlow.continuous, 1), (.continuous, 2.5), (.continuous, 0.5), (.single, 2.5)] as [(PageFlow, CGFloat)] {
            setEdgeToEdge(false)
            let shown = try await PagesOnScreen.show(self, document, flow: flow, at: 2), controller = shown.controller
            controller.zoom(to: zoom)
            shown.scroll.contentOffset.y += 240
            if zoom > 1 { shown.scroll.contentOffset.x += 100 }
            let page = controller.currentPage, start = shown.scroll.contentOffset
            let middle = try shown.point(ofPage: page, at: shown.readable.center)
            for side in [0, margin, 0, margin] {
                let place = "\(flow.rawValue), \(zoom)×, \(side) points beside the pages"
                await setEdgeToEdge(side == 0, under: shown, place)
                let now = try shown.point(ofPage: page, at: shown.readable.center)
                XCTAssertEqual(controller.zoom, zoom, place)
                XCTAssertEqual(shown.session.zoomPercent, Int(zoom * 100), place)
                XCTAssertEqual(try shown.frame(ofPage: page).width, zoom * shown.readable.width * letter / (letter + side * 2), accuracy: 0.5, place)
                XCTAssertEqual(now.x, middle.x, accuracy: 0.5, "\(place): the same point is in the middle of what can be read")
                XCTAssertEqual(now.y, middle.y, accuracy: 0.5, place)
                XCTAssertEqual(shown.session.currentPage, page, place)
                guard side == margin else { continue }
                XCTAssertEqual(shown.scroll.contentOffset.x, start.x, accuracy: 0.5, "\(place): back where it was")
                XCTAssertEqual(shown.scroll.contentOffset.y, start.y, accuracy: 0.5, place)
            }
            // A tab left with the margins there comes back without them. Its place is held by the middle of the whole view.
            let center = controller.view.bounds.center, left = try XCTUnwrap(controller.place()), before = try shown.point(ofPage: page, at: center)
            setEdgeToEdge(true)
            let again = try await PagesOnScreen.show(self, document, flow: flow, place: left), after = try again.point(ofPage: page, at: center)
            XCTAssertEqual(again.controller.zoom, zoom, "\(flow.rawValue), \(zoom)×: opened again")
            XCTAssertEqual(after.x, before.x, accuracy: 0.5, "\(flow.rawValue), \(zoom)×: opened again")
            XCTAssertEqual(after.y, before.y, accuracy: 0.5, "\(flow.rawValue), \(zoom)×: opened again")
        }
    }

    func testAPageAtItsTopStaysAtItsTop() async throws {
        let document = try await PagesOnScreen.document(self, (0..<5).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document)
        shown.session.go(to: 3, animated: false)
        for isOn in [true, false] {
            await setEdgeToEdge(isOn, under: shown)
            let page = try shown.frame(ofPage: 3)
            XCTAssertEqual(page.minY, shown.readable.minY + margin / 2 * page.width / letter, accuracy: 1, "just under the bar")
            XCTAssertEqual(shown.session.currentPage, 3)
        }
    }

    func testItWaitsForAPinchOrAStrokeToEnd() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document), controller = shown.controller, scroll = shown.scroll
        await waitUntil { controller.canvas(forPage: 0)?.isLoaded == true }
        var bakes = controller.bakeCount
        controller.scrollViewWillBeginZooming(scroll, with: nil)
        scroll.zoomScale = 1.5
        setEdgeToEdge(true)
        await PagesOnScreen.pass(0.1)
        XCTAssertEqual(controller.bakeCount, bakes, "the pinch goes on")
        XCTAssertEqual(scroll.zoomScale, 1.5, accuracy: 0.001)
        controller.scrollViewDidEndZooming(scroll, with: nil, atScale: scroll.zoomScale)
        XCTAssertEqual(controller.zoom, 1.5, accuracy: 0.001, "at the zoom the pinch reached")
        XCTAssertEqual(try shown.frame(ofPage: 0).width, 1.5 * shown.readable.width, accuracy: 0.5)

        bakes = controller.bakeCount
        let lift = try shown.touch(page: 0), before = try shown.frame(ofPage: 0)
        setEdgeToEdge(false)
        for _ in 0..<3 { await PagesOnScreen.pass(CanvasRest.liftPause) }
        XCTAssertEqual(controller.bakeCount, bakes, "not under a pen that is drawing")
        XCTAssertEqual(try shown.frame(ofPage: 0), before)
        lift()
        await waitUntil(5) { controller.bakeCount != bakes }
        XCTAssertEqual(controller.bakeCount, bakes + 1, "once it has lifted")
        XCTAssertEqual(try shown.frame(ofPage: 0).width, 1.5 * shown.readable.width * letter / (letter + margin * 2), accuracy: 0.5)
    }

    func testThePagePresentedFollowsAndThePagesComeBackWithoutTheMargins() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            setEdgeToEdge(false)
            let shown = try await PagesOnScreen.show(self, document, flow: flow, at: 1), place = flow.rawValue
            shown.session.enter(.presenting)
            shown.controller.toolTrayDidChange()
            let before = try shown.frame(ofPage: 1)
            await setEdgeToEdge(true, under: shown, place)
            let page = try shown.frame(ofPage: 1), room = shown.readable
            XCTAssertGreaterThan(page.width, before.width + 1, place)
            XCTAssertEqual(max(page.width / room.width, page.height / room.height), 1, accuracy: 0.001, place)
            XCTAssertEqual(page.midX, room.midX, accuracy: 0.5, place)
            shown.session.enter(.writing)
            shown.controller.toolTrayDidChange()
            XCTAssertEqual(shown.controller.zoom, 1, place)
            XCTAssertEqual(shown.session.currentPage, 1, place)
            XCTAssertEqual(try shown.frame(ofPage: 1).minX, shown.readable.minX, accuracy: 0.5, place)
            XCTAssertEqual(try shown.frame(ofPage: 1).maxX, shown.readable.maxX, accuracy: 0.5, place)
        }
    }

    func testAnOpenWhiteboardStaysPutAndThePagesFollowOnceItCloses() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, board])
        for flow in PageFlow.allCases {
            setEdgeToEdge(false)
            let shown = try await PagesOnScreen.show(self, document, flow: flow), controller = shown.controller, place = flow.rawValue
            shown.session.go(to: 1, animated: false)
            XCTAssertEqual(controller.openBoardID, board.id)
            let before = try shown.frame(ofPage: 1), bakes = controller.bakeCount
            setEdgeToEdge(true)
            await PagesOnScreen.pass(0.1)
            XCTAssertEqual(controller.bakeCount, bakes, place)
            XCTAssertEqual(try shown.frame(ofPage: 1), before, place)
            shown.session.leaveBoard()
            XCTAssertEqual(controller.zoom, 1, place)
            XCTAssertEqual(try shown.frame(ofPage: 0).minX, 0, accuracy: 0.5, place)
            XCTAssertEqual(try shown.frame(ofPage: 0).width, controller.view.bounds.width, accuracy: 0.5, place)
        }
    }

    // MARK: What is marked on the pages

    /// What is drawn over the pages, in the points of the first page.
    private func onThePage(_ rect: CGRect, in overlay: UIView, _ shown: PagesOnScreen) throws -> CGRect {
        let page = try shown.frame(ofPage: 0), scale = letter / page.width
        return overlay.convert(rect, to: shown.controller.view).offsetBy(dx: -page.minX, dy: -page.minY).scaled(by: scale)
    }

    private func assertSame(_ rect: CGRect, _ other: CGRect, _ message: String, line: UInt = #line) {
        for (one, two) in [(rect.minX, other.minX), (rect.minY, other.minY), (rect.maxX, other.maxX), (rect.maxY, other.maxY)] {
            XCTAssertEqual(one, two, accuracy: 0.5, message, line: line)
        }
    }

    func testTheBoxRoundCaughtInkStaysRoundIt() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter]), page = document.pages[0].id
        _ = await document.ink(page)
        document.replaceInk(page, with: PKDrawing(strokes: [stroke(from: CGPoint(x: 100, y: 200), to: CGPoint(x: 400, y: 260))]))
        setEdgeToEdge(false)
        let shown = try await PagesOnScreen.show(self, document), controller = shown.controller
        shown.toolbox.take(.lasso)
        controller.toolTrayDidChange()
        let everything = [CGPoint(x: -5000, y: -5000), CGPoint(x: 5000, y: -5000), CGPoint(x: 5000, y: 5000), CGPoint(x: -5000, y: 5000)]
        await waitUntil {
            controller.catchInk(inside: everything)
            return shown.session.inkSelectionCount == 1
        }
        let overlay = try XCTUnwrap(shown.scroll.firstView(InkLassoOverlay.self))
        func box() throws -> CGRect { try onThePage(XCTUnwrap(overlay.selectionBounds).scaled(by: overlay.scale), in: overlay, shown) }
        let before = try box()
        XCTAssertTrue(before.insetBy(dx: -2, dy: -2).contains(CGRect(x: 100, y: 200, width: 300, height: 60)), "\(before)")
        for isOn in [true, false] {
            await setEdgeToEdge(isOn, under: shown)
            assertSame(try box(), before, "Edge to Edge \(isOn)")
            XCTAssertEqual(shown.session.inkSelectionCount, 1, "and the ink stays caught")
        }
    }

    func testSelectedTextStaysWashed() async throws {
        let root = temporaryRoot(self), id = UUID(), package = NotebookPackage(root: root, id: id), size = PageSize.letter.points
        let sheet = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size)).pdfData { context in
            context.beginPage()
            ("Chapter One" as NSString).draw(at: CGPoint(x: 72, y: 72), withAttributes: [.font: UIFont.systemFont(ofSize: 28)])
        }
        let file = try await package.writeAsset(sheet, ext: "pdf")
        try await package.create(NotebookManifest(id: id, title: "Text", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter),
                                                  pages: [NotebookPage(background: .pdf(file: file, index: 0), paperColor: .white, size: size)]))
        setEdgeToEdge(false)
        let shown = try await PagesOnScreen.show(self, try await NotebookDocument.open(id, root: root))
        shown.session.enter(.selectingText)
        shown.controller.selectAllText()
        await waitUntil { shown.session.selectedText != nil }
        XCTAssertEqual(shown.session.selectedText, "Chapter One")
        let overlay = try XCTUnwrap(shown.scroll.firstView(TextSelectOverlay.self)), wash = try XCTUnwrap(overlay.layer.sublayers?.lazy.compactMap { $0 as? CAShapeLayer }.first)
        func washed() throws -> CGRect { try onThePage(XCTUnwrap(wash.path).boundingBoxOfPath, in: overlay, shown) }
        let before = try washed()
        XCTAssertEqual(before.minX, 72, accuracy: 4)
        for isOn in [true, false] {
            await setEdgeToEdge(isOn, under: shown)
            assertSame(try washed(), before, "Edge to Edge \(isOn)")
            XCTAssertEqual(shown.session.selectedText, "Chapter One")
        }
    }

    /// At 100% a word beside the edge of the page shows whole, so the pages needn't move for it.
    func testAMatchBesideTheEdgeOfAPageIsInSight() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        setEdgeToEdge(true)
        let shown = try await PagesOnScreen.show(self, document), scroll = shown.scroll
        shown.session.enter(.finding)
        shown.session.go(to: 1, animated: false)
        let before = scroll.contentOffset
        for x in [2, letter - 62] {
            let match = FindMatch(pageID: document.pages[1].id, page: 1, rect: CGRect(x: x, y: 200, width: 60, height: 24))
            shown.controller.showFind([match], current: match)
            await PagesOnScreen.pass(0.1)
            XCTAssertEqual(scroll.contentOffset, before, "\(x) points from the left")
        }
    }
}

private extension UIView {
    func firstView<View: UIView>(_ kind: View.Type) -> View? {
        subviews.lazy.compactMap { $0 as? View ?? $0.firstView(kind) }.first
    }
}
