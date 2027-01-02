import XCTest
import PencilKit
@testable import OwlLuna

/// A tool tray at the top or a side has a lane of its own, and the pages make room for it.
@MainActor
final class TrayLaneTests: XCTestCase {
    override func setUp() async throws { PagesOnScreen.keepSettings(self) }

    private let margin = PageStackLayout.margin

    /// Both flows at every edge.
    private func eachPlace(_ body: (PageFlow, TrayEdge, String) async throws -> Void) async throws {
        for flow in PageFlow.allCases {
            for edge in TrayEdge.allCases { try await body(flow, edge, "\(flow.rawValue), \(edge.rawValue)") }
        }
    }

    // MARK: Room

    func testThePagesFillWhatTheLaneLeavesWithNoRoomToMoveSideways() async throws {
        let document = try await PagesOnScreen.document(self, (0..<4).map { _ in PagesOnScreen.letter })
        try await eachPlace { flow, edge, place in
            let shown = try await PagesOnScreen.show(self, document, flow: flow, edge: edge)
            let room = shown.readable, page = try shown.frame(ofPage: 0), scale = page.width / PageSize.letter.points.width
            XCTAssertEqual(shown.controller.zoom, 1, place)
            XCTAssertEqual(shown.session.zoomPercent, 100, place)
            XCTAssertEqual(page.minX, room.minX + margin * scale, accuracy: 0.5, "\(place): the page fills the width there is")
            XCTAssertEqual(page.maxX, room.maxX - margin * scale, accuracy: 0.5, place)
            XCTAssertGreaterThanOrEqual(page.minY, room.minY, "\(place): it starts under the bar and the tray")
            if flow == .continuous { XCTAssertEqual(page.minY, room.minY + margin / 2 * scale, accuracy: 1, place) }
            for zoom: CGFloat in [1, 0.9, 0.75, 0.5, 0.25] {
                shown.controller.zoom(to: zoom)
                let inset = shown.scroll.contentInset, page = try shown.frame(ofPage: shown.controller.currentPage)
                XCTAssertEqual(inset.left + shown.scroll.contentSize.width + inset.right, shown.scroll.bounds.width, accuracy: 0.001,
                               "\(place), \(zoom)×: nothing to scroll sideways")
                XCTAssertEqual(shown.scroll.contentOffset.x, -inset.left, accuracy: 0.5, place)
                XCTAssertEqual(page.midX, room.midX, accuracy: 0.5, "\(place), \(zoom)×: in the middle of what the lane leaves")
            }
        }
    }

    /// Held against the frame the tray itself is placed by.
    func testTheLaneEndsWhereTheTrayDoes() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        for isRightToLeft in [false, true] {
            for edge in TrayEdge.allCases {
                let shown = try await PagesOnScreen.show(self, document, edge: edge, rightToLeft: isRightToLeft), scroll = shown.scroll
                let view = try XCTUnwrap(shown.controller.view), area = view.bounds.inset(by: view.safeAreaInsets)
                for mode in [EditorMode.writing, .focus] {
                    shown.session.enter(mode)
                    shown.controller.toolTrayDidChange()
                    let places = TrayPlaces(area: area, room: area.width, pens: shown.toolbox.shelf.usable.count, extras: shown.toolbox.extras.count,
                                            isRightToLeft: isRightToLeft, drop: shown.session.trayDrop)
                    var tray = places.frame(at: edge)
                    if isRightToLeft { tray.origin.x = area.width - tray.maxX }
                    tray = tray.offsetBy(dx: area.minX, dy: area.minY)
                    shown.controller.zoom(to: 2)
                    let inset = scroll.contentInset, place = "\(edge.rawValue), \(mode), right to left \(isRightToLeft)", isLeft = (edge == .leading) != isRightToLeft
                    // The page's margin at 200% is all there is between the two.
                    let gap = margin * (try shown.frame(ofPage: 0)).width / PageSize.letter.points.width
                    scroll.contentOffset = CGPoint(x: -inset.left, y: -inset.top)
                    if edge == .top { XCTAssertEqual(try shown.frame(ofPage: 0).minY, tray.maxY + gap, accuracy: 0.5, place) }
                    if edge.isSide, isLeft { XCTAssertEqual(try shown.frame(ofPage: 0).minX, tray.maxX + gap, accuracy: 0.5, place) }
                    scroll.contentOffset = CGPoint(x: scroll.contentSize.width + inset.right - scroll.bounds.width,
                                                   y: scroll.contentSize.height + inset.bottom - scroll.bounds.height)
                    if edge.isSide, !isLeft { XCTAssertEqual(try shown.frame(ofPage: 0).maxX, tray.minX - gap, accuracy: 0.5, place) }
                    if edge == .bottom { XCTAssertLessThanOrEqual(try shown.frame(ofPage: 0).maxY, tray.minY - gap + 0.5, place) }
                }
            }
        }
    }

    func testAPageZoomedInScrollsUntilBothItsEdgesAreClearOfTheTray() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        try await eachPlace { flow, edge, place in
            let shown = try await PagesOnScreen.show(self, document, flow: flow, edge: edge), scroll = shown.scroll, room = shown.readable
            shown.controller.zoom(to: 2)
            let inset = scroll.contentInset, gap = margin * (try shown.frame(ofPage: 0)).width / PageSize.letter.points.width
            scroll.contentOffset = CGPoint(x: -inset.left, y: -inset.top)
            XCTAssertEqual(try shown.frame(ofPage: 0).minX, room.minX + gap, accuracy: 0.5, "\(place): the left edge")
            XCTAssertEqual(try shown.frame(ofPage: 0).minY, room.minY + gap, accuracy: 0.5, "\(place): the top")
            scroll.contentOffset = CGPoint(x: scroll.contentSize.width + inset.right - scroll.bounds.width,
                                           y: scroll.contentSize.height + inset.bottom - scroll.bounds.height)
            XCTAssertEqual(try shown.frame(ofPage: 0).maxX, room.maxX - gap, accuracy: 0.5, "\(place): the right edge")
            let foot = try shown.frame(ofPage: 0).maxY
            // An iPhone has Add Page under the last page.
            if Device.isPhone {
                XCTAssertLessThan(foot, room.maxY - gap, place)
            } else {
                XCTAssertEqual(foot, room.maxY - gap, accuracy: 0.5, "\(place): the foot")
            }
        }
    }

    func testFitWidthIsExactlyOneForTheWidestPageAndFitPageStandsClearOfTheTray() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, .template(.blank, color: .white, size: .a5)])
        try await eachPlace { flow, edge, place in
            for size in [PagesOnScreen.portrait, PagesOnScreen.landscape] {
                let shown = try await PagesOnScreen.show(self, document, flow: flow, edge: edge, size: size), room = shown.readable
                shown.controller.zoom(to: 1.5)
                shown.controller.fit(.width)
                XCTAssertEqual(shown.controller.zoom, 1, accuracy: 1e-9, place)
                XCTAssertEqual(shown.session.zoomPercent, 100, place)
                for index in 0...1 {
                    shown.session.go(to: index, animated: false)
                    shown.controller.fit(.page)
                    let page = try shown.frame(ofPage: index)
                    XCTAssertTrue(room.insetBy(dx: -0.5, dy: -0.5).contains(page), "\(place): \(page) in \(room)")
                    XCTAssertEqual(page.midX, room.midX, accuracy: 1, place)
                    // On its side the iPad is short enough for the height to set the zoom.
                    if size == PagesOnScreen.landscape { XCTAssertEqual(page.midY, room.midY, accuracy: 0.5, "\(place): it fills the height there is") }
                }
            }
        }
    }

    func testTheLaneIsOnTheOtherSideRightToLeft() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        for (edge, isLeft) in [(TrayEdge.leading, false), (.trailing, true)] {
            let shown = try await PagesOnScreen.show(self, document, edge: edge, rightToLeft: true)
            let page = try shown.frame(ofPage: 0), bounds = shown.controller.view.bounds, safe = shown.controller.view.safeAreaInsets
            let left = page.minX, right = bounds.maxX - page.maxX, lane = ToolTray.lane + (isLeft ? safe.left : safe.right)
            XCTAssertEqual(isLeft ? left - right : right - left, lane, accuracy: 0.5, edge.rawValue)
            XCTAssertEqual(page.midX, shown.readable.midX, accuracy: 0.5)
        }
    }

    func testTheLaneTakesTheSafeAreaAtItsSideWithIt() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        let shown = try await PagesOnScreen.show(self, document, edge: .leading)
        let before = try shown.frame(ofPage: 0)
        shown.controller.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 40, bottom: 0, right: 40)
        shown.controller.view.layoutIfNeeded()
        let page = try shown.frame(ofPage: 0), scale = page.width / PageSize.letter.points.width
        XCTAssertEqual(shown.readable.minX, 40 + ToolTray.lane)
        XCTAssertEqual(page.minX, 40 + ToolTray.lane + margin * scale, accuracy: 0.5, "the tray stands inside the safe area")
        XCTAssertEqual(page.maxX, shown.controller.view.bounds.maxX - margin * scale, accuracy: 0.5, "on the other side the pages run on under it, as without a tray")
        shown.controller.additionalSafeAreaInsets = .zero
        shown.controller.view.layoutIfNeeded()
        XCTAssertEqual(try shown.frame(ofPage: 0).minX, before.minX, accuracy: 0.5)
    }

    func testASwipePastTheSideTurnsThePageBesideALane() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for edge in [TrayEdge.leading, .trailing] {
            let shown = try await PagesOnScreen.show(self, document, flow: .single, edge: edge), scroll = shown.scroll, controller = shown.controller
            for (distance, page) in [(80, 1), (80, 2), (-80, 1)] as [(CGFloat, Int)] {
                controller.scrollViewWillBeginDragging(scroll)
                scroll.contentOffset.x += distance
                controller.scrollViewDidEndDragging(scroll, willDecelerate: true)
                XCTAssertEqual(shown.session.currentPage, page, edge.rawValue)
                XCTAssertEqual(try shown.frame(ofPage: page).midX, shown.readable.midX, accuracy: 0.5, edge.rawValue)
            }
        }
    }

    func testAddPageFillsTheRoomBetweenTheLastPageAndTheFootWhereverTheTrayIs() async throws {
        try XCTSkipUnless(Device.isPhone, "only an iPhone has Add Page under the last page")
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        for edge in TrayEdge.allCases {
            let shown = try await PagesOnScreen.show(self, document, edge: edge)
            shown.controller.zoom(to: 0.5)
            let card = try XCTUnwrap(shown.scroll.subviews.first { $0 is AddPageCard }), page = try shown.frame(ofPage: 0)
            let frame = card.convert(card.bounds, to: shown.controller.view)
            XCTAssertFalse(card.isHidden, edge.rawValue)
            XCTAssertEqual(frame.minX, page.minX, accuracy: 0.5, "\(edge.rawValue): as wide as the page")
            XCTAssertEqual(frame.maxX, page.maxX, accuracy: 0.5, edge.rawValue)
            XCTAssertGreaterThanOrEqual(frame.minY, page.maxY, edge.rawValue)
            XCTAssertEqual(frame.maxY, shown.readable.maxY - Space.x3, accuracy: 0.5, "\(edge.rawValue): down to the tools, or the foot")
        }
    }

    func testTheBarOfAnItemUnderATrayAtTheTopIsCountedLower() async throws {
        var page = PagesOnScreen.letter
        page.items = [PageItem(content: .tape(.mustard), center: CGPoint(x: 300, y: 60), size: CGSize(width: 160, height: 22))]
        let document = try await PagesOnScreen.document(self, [page, PagesOnScreen.letter, PagesOnScreen.letter])
        func covered(_ edge: TrayEdge, shapes: Bool = false) async throws -> CGFloat {
            let shown = try await PagesOnScreen.show(self, document, edge: edge)
            shown.toolbox.setShapesOut(shapes)
            shown.controller.select(ItemSelection(pageID: page.id, itemID: page.items[0].id))
            let slot = try XCTUnwrap(shown.controller.canvas(forPage: 0)?.superview)
            let handles = try XCTUnwrap(slot.subviews.compactMap { $0 as? ItemSelectionView }.first)
            return handles.covered + slot.convert(CGPoint.zero, to: shown.controller.view).y
        }
        let foot = try await covered(.bottom), top = try await covered(.top), shapes = try await covered(.top, shapes: true), side = try await covered(.leading)
        XCTAssertGreaterThan(foot, 40)
        XCTAssertEqual(top, foot + ToolTray.lane, accuracy: 1)
        XCTAssertEqual(shapes, foot + ToolTray.lane * 2, accuracy: 1, "with the strip of shapes under the tray")
        XCTAssertEqual(side, foot, accuracy: 1)
    }

    // MARK: Moving the tray

    func testTheReadersPlaceIsKeptWhereverTheTrayGoesAndComesBackExactly() async throws {
        let document = try await PagesOnScreen.document(self, (0..<6).map { _ in PagesOnScreen.letter })
        for (flow, zoom) in [(PageFlow.continuous, 1), (.continuous, 2.5), (.continuous, 0.5), (.single, 2.5)] as [(PageFlow, CGFloat)] {
            let shown = try await PagesOnScreen.show(self, document, flow: flow, at: 2), controller = shown.controller
            controller.zoom(to: zoom)
            shown.scroll.contentOffset.y += 240
            if zoom > 1 { shown.scroll.contentOffset.x += 100 }
            let page = controller.currentPage, start = shown.scroll.contentOffset
            let middle = try shown.point(ofPage: page, at: shown.readable.center)
            for edge in [TrayEdge.leading, .top, .trailing, .bottom, .top, .bottom, .trailing, .bottom] {
                shown.move(to: edge)
                let place = "\(flow.rawValue), \(zoom)×, \(edge.rawValue)", now = try shown.point(ofPage: page, at: shown.readable.center)
                XCTAssertEqual(controller.zoom, zoom, place)
                XCTAssertEqual(shown.scroll.zoomScale, 1, "\(place): laid out, not magnified")
                XCTAssertEqual(now.x, middle.x, accuracy: 0.5, "\(place): the same point is in the middle of what can be read")
                XCTAssertEqual(now.y, middle.y, accuracy: 0.5, place)
                XCTAssertEqual(shown.session.currentPage, page, place)
                if edge == .bottom {
                    XCTAssertEqual(shown.scroll.contentOffset.x, start.x, accuracy: 0.5, "\(place): back where it was")
                    XCTAssertEqual(shown.scroll.contentOffset.y, start.y, accuracy: 0.5, place)
                }
            }
        }
    }

    func testAPageAtItsTopStaysAtItsTop() async throws {
        let document = try await PagesOnScreen.document(self, (0..<6).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document)
        shown.session.go(to: 3, animated: false)
        for edge in [TrayEdge.top, .leading, .bottom, .trailing, .top, .bottom] {
            shown.move(to: edge)
            let page = try shown.frame(ofPage: 3), scale = page.width / PageSize.letter.points.width
            XCTAssertEqual(page.minY, shown.readable.minY + margin / 2 * scale, accuracy: 1, "\(edge.rawValue): just under the bar, or the tray there")
            XCTAssertEqual(shown.session.currentPage, 3)
            XCTAssertEqual(shown.controller.currentPage, 3)
            shown.session.go(to: 4, animated: false)
            XCTAssertEqual(try shown.frame(ofPage: 4).minY, page.minY, accuracy: 1, "\(edge.rawValue): a page gone to lands there too")
            shown.session.go(to: 3, animated: false)
        }
    }

    func testAPageBeingGoneToIsStillGoneToAsTheTrayMovesOrTheIPadTurns() async throws {
        let document = try await PagesOnScreen.document(self, (0..<8).map { _ in PagesOnScreen.letter })
        func check(_ shown: PagesOnScreen, _ message: String) throws {
            let page = try shown.frame(ofPage: 5), scale = page.width / PageSize.letter.points.width
            XCTAssertEqual(page.minY, shown.readable.minY + margin / 2 * scale, accuracy: 1, message)
            XCTAssertEqual(shown.session.currentPage, 5, message)
        }
        for edge in [TrayEdge.top, .leading, .trailing] {
            let shown = try await PagesOnScreen.show(self, document)
            shown.session.go(to: 5)
            shown.move(to: edge)
            try check(shown, "the tray went to \(edge.rawValue) on the way")
        }
        let shown = try await PagesOnScreen.show(self, document)
        shown.session.go(to: 5)
        shown.window.frame.size = PagesOnScreen.landscape
        shown.window.layoutIfNeeded()
        shown.controller.view.layoutIfNeeded()
        try check(shown, "turned on the way")
    }

    func testPuttingTheToolsAwayGivesTheLaneBackAndNothingIsLaidOutTwice() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for edge in TrayEdge.allCases {
            let shown = try await PagesOnScreen.show(self, document, edge: edge), controller = shown.controller
            let before = try shown.frame(ofPage: 0), bakes = controller.bakeCount
            controller.toolTrayDidChange()
            controller.toolTrayDidChange()
            XCTAssertEqual(controller.bakeCount, bakes, "\(edge.rawValue): nothing changed")
            shown.session.toggleTools()
            controller.toolTrayDidChange()
            XCTAssertEqual(controller.bakeCount, bakes + (edge == .bottom ? 0 : 1), "\(edge.rawValue): the foot has no lane to give back")
            let wide = try shown.frame(ofPage: 0), scale = wide.width / PageSize.letter.points.width
            XCTAssertEqual(wide.width + margin * 2 * scale, controller.view.bounds.width, accuracy: 0.5, edge.rawValue)
            shown.session.toggleTools()
            controller.toolTrayDidChange()
            XCTAssertEqual(try shown.frame(ofPage: 0).minX, before.minX, accuracy: 0.5, edge.rawValue)
            XCTAssertEqual(try shown.frame(ofPage: 0).minY, before.minY, accuracy: 0.5, edge.rawValue)
            // Typing hides the tray, and its lane stays, so the pages don't change size under the words.
            let now = controller.bakeCount
            shown.session.enter(.finding)
            controller.toolTrayDidChange()
            shown.session.enter(.writing)
            controller.toolTrayDidChange()
            XCTAssertEqual(controller.bakeCount, now, edge.rawValue)
        }
    }

    func testPresentingHasNoLaneAndThePagesComeBackBesideTheTray() async throws {
        let document = try await PagesOnScreen.document(self, (0..<4).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            var plain: CGRect?
            for edge in [TrayEdge.bottom, .leading, .trailing, .top] {
                let shown = try await PagesOnScreen.show(self, document, flow: flow, edge: edge, at: 1), place = "\(flow.rawValue), \(edge.rawValue)"
                let before = try shown.frame(ofPage: 1)
                shown.session.enter(.presenting)
                shown.controller.toolTrayDidChange()
                let page = try shown.frame(ofPage: 1)
                XCTAssertEqual(page.midX, shown.controller.view.bounds.midX, accuracy: 0.5, "\(place): in the middle of the whole view")
                if let plain {
                    XCTAssertEqual(page.width, plain.width, accuracy: 0.5, "\(place): as large as with the tray at the foot")
                    XCTAssertEqual(page.midY, plain.midY, accuracy: 0.5, place)
                }
                plain = page
                shown.session.enter(.writing)
                shown.controller.toolTrayDidChange()
                XCTAssertEqual(shown.controller.zoom, 1, place)
                XCTAssertEqual(try shown.frame(ofPage: 1).minX, before.minX, accuracy: 0.5, place)
                XCTAssertEqual(try shown.frame(ofPage: 1).width, before.width, accuracy: 0.5, place)
                XCTAssertEqual(shown.session.currentPage, 1, place)
            }
        }
    }

    func testPresentingShowsThePageBeingReadFromAnyPartOfIt() async throws {
        let document = try await PagesOnScreen.document(self, (0..<5).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document, at: 2)
        for share in [0, 0.2, 0.4, 0.6] {
            shown.session.go(to: 2, animated: false)
            shown.scroll.contentOffset.y += try shown.frame(ofPage: 2).height * share
            XCTAssertEqual(shown.session.currentPage, 2)
            shown.session.enter(.presenting)
            XCTAssertEqual(shown.session.currentPage, 2, "\(share) of the way down the page")
            shown.session.enter(.writing)
            XCTAssertEqual(shown.session.currentPage, 2)
        }
    }

    func testWithTheBarAwayThePagesMakeRoomForATopTrayThatStandsLower() async throws {
        let document = try await PagesOnScreen.document(self, (0..<4).map { _ in PagesOnScreen.letter }), bar: CGFloat = 82
        for edge in TrayEdge.allCases {
            let shown = try await PagesOnScreen.show(self, document, edge: edge), pages = shown.controller, holder = UIViewController()
            shown.window.rootViewController = holder
            holder.addChild(pages)
            holder.view.addSubview(pages.view)
            pages.didMove(toParent: holder)
            func onScreen(_ page: Int) throws -> CGFloat { pages.view.frame.minY + (try shown.frame(ofPage: page)).minY }
            func putBar(_ isAway: Bool) {
                shown.session.enter(isAway ? .focus : .writing)
                pages.view.frame = holder.view.bounds.inset(by: UIEdgeInsets(top: isAway ? 0 : bar, left: 0, bottom: 0, right: 0))
                pages.view.layoutIfNeeded()
            }
            putBar(false)
            let bakes = shown.controller.bakeCount
            shown.scroll.contentOffset.y = -shown.scroll.contentInset.top
            putBar(true)
            let page = try shown.frame(ofPage: 0), scale = page.width / PageSize.letter.points.width
            XCTAssertEqual(page.minY, shown.readable.minY + margin * scale, accuracy: 1, "\(edge.rawValue): scrolled to the top, the first page starts under the tray")
            shown.session.go(to: 2, animated: false)
            pages.scrollViewWillBeginDragging(shown.scroll)
            let before = try onScreen(2)
            putBar(false)
            XCTAssertEqual(try onScreen(2), before, accuracy: 1, "\(edge.rawValue): the pages stay where they were on the screen")
            XCTAssertEqual(shown.controller.bakeCount, bakes, "\(edge.rawValue): nothing is laid out again")
        }
    }

    /// The bar is away in every mode but writing, and the pages reach up to where it was.
    func testTheFirstPageIsBackAtItsTopWithTheBar() async throws {
        let document = try await PagesOnScreen.document(self, (0..<4).map { _ in PagesOnScreen.letter })
        for edge in [TrayEdge.bottom, .top] {
            let shown = try await PagesOnScreen.show(self, document, edge: edge), scroll = shown.scroll, enter = shown.putUnderABar()
            func onScreen() throws -> CGFloat { shown.controller.view.frame.minY + (try shown.frame(ofPage: 0)).minY }
            func underTheTop() throws -> CGFloat { try shown.frame(ofPage: 0).minY - shown.readable.minY }
            await enter(.writing)
            let gap = try shown.frame(ofPage: 0).width / PageSize.letter.points.width * margin
            for (place, depth) in [("the very top", 0), ("gone to", gap / 2), ("further down", 300)] {
                for mode in [EditorMode.focus, .finding, .selecting] {
                    if place == "gone to" { shown.session.go(to: 0, animated: false) } else { scroll.contentOffset.y = depth - scroll.contentInset.top }
                    let before = try onScreen(), what = "\(edge.rawValue), \(mode), \(place)"
                    XCTAssertEqual(try underTheTop(), gap - depth, accuracy: 1, what)
                    for _ in 0..<2 {
                        await enter(mode)
                        if depth < gap {
                            XCTAssertEqual(try underTheTop(), gap - depth, accuracy: 1, "\(what): as far under what is there now")
                        } else {
                            XCTAssertEqual(try onScreen(), before, accuracy: 1, "\(what): the page stays still on the screen")
                        }
                        await enter(.writing)
                        XCTAssertEqual(try onScreen(), before, accuracy: 1, "\(what): and with the bar it is where it was")
                    }
                }
            }
            await enter(.focus)
            scroll.contentOffset.y = -scroll.contentInset.top
            await enter(.writing)
            XCTAssertEqual(try underTheTop(), gap, accuracy: 1, "\(edge.rawValue): scrolled to the top meanwhile")
        }
    }

    func testAPageThatWasPresentedIsAtItsTopOnceTheBarIsBack() async throws {
        let document = try await PagesOnScreen.document(self, (0..<4).map { _ in PagesOnScreen.letter })
        for edge in TrayEdge.allCases {
            let shown = try await PagesOnScreen.show(self, document, edge: edge), enter = shown.putUnderABar()
            for (from, to) in [(0, 0), (2, 2), (0, 2)] {
                await enter(.writing)
                shown.session.go(to: from, animated: false)
                await enter(.presenting)
                shown.session.go(to: to, animated: false)
                await enter(.writing)
                let page = try shown.frame(ofPage: to), place = "\(edge.rawValue), from page \(from + 1) to \(to + 1)"
                XCTAssertEqual(page.minY - shown.readable.minY, margin / 2 * page.width / PageSize.letter.points.width, accuracy: 1, place)
                XCTAssertEqual(shown.session.currentPage, to, place)
                // Scrolled since, the pages stay still again when a bar comes or goes.
                shown.controller.scrollViewWillBeginDragging(shown.scroll)
                shown.scroll.contentOffset.y += 200
                let before = shown.controller.view.frame.minY + (try shown.frame(ofPage: to)).minY
                for mode in [EditorMode.focus, .writing] {
                    await enter(mode)
                    XCTAssertEqual(shown.controller.view.frame.minY + (try shown.frame(ofPage: to)).minY, before, accuracy: 1, "\(place), then \(mode)")
                }
            }
        }
    }

    /// Two notebooks side by side share the tray. With the keys gone to the other, ⌘X would cut writing there.
    func testMovingTheTrayLeavesTheKeysWithTheNotebookBeingWorkedIn() async throws {
        let clipboard = UIPasteboard.withUniqueName()
        InkClipboard.pasteboard = clipboard
        addTeardownBlock { @MainActor in
            InkClipboard.pasteboard = .general
            UIPasteboard.remove(withName: clipboard.name)
        }
        let toolbox = Toolbox(defaults: nil), window = EditorWindow(), holder = UIViewController()
        toolbox.take(.lasso)
        var panes: [PageStackController] = [], sessions: [EditorSession] = [], documents: [NotebookDocument] = []
        for index in 0...1 {
            let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter]), session = EditorSession(document: document)
            let pane = PageStackController(session: session, toolbox: toolbox)
            session.canvas = pane
            session.isActivePane = { window.isActive(document.id) }
            holder.addChild(pane)
            holder.view.addSubview(pane.view)
            pane.view.frame = CGRect(x: CGFloat(index) * 600, y: 0, width: 594, height: 834)
            pane.didMove(toParent: holder)
            _ = await document.ink(document.pages[0].id)
            panes.append(pane)
            sessions.append(session)
            documents.append(document)
        }
        window.beside = OpenNotebook(id: documents[1].id)
        try PagesOnScreen.window(self, holder, size: PagesOnScreen.landscape)
        await waitUntil { panes.allSatisfy { $0.canvas(forPage: 0)?.isLoaded == true } }

        let ink = PKDrawing(strokes: [stroke(from: CGPoint(x: 100, y: 200), to: CGPoint(x: 400, y: 200))])
        let everything = [CGPoint(x: -5000, y: -5000), CGPoint(x: 5000, y: -5000), CGPoint(x: 5000, y: 5000), CGPoint(x: -5000, y: 5000)]
        for (worked, told) in [(1, [0, 1]), (1, [1, 0]), (0, [0, 1]), (0, [1, 0])] {
            for document in documents { document.replaceInk(document.pages[0].id, with: ink) }
            await waitUntil {
                for pane in panes { pane.catchInk(inside: everything) }
                return sessions.allSatisfy { $0.inkSelectionCount == 1 }
            }
            window.touched(documents[worked].id)
            panes[worked].paneBecameActive()
            toolbox.setEdge(toolbox.edge == .leading ? .bottom : .leading)
            for index in told { panes[index].toolTrayDidChange() }
            UIApplication.shared.sendAction(#selector(UIResponderStandardEditActions.cut), to: nil, from: nil, for: nil)
            let left = documents.map { $0.loadedInk($0.pages[0].id)?.strokes.count }
            XCTAssertEqual(left[worked], 0, "⌘X cuts what is caught in the notebook being worked in")
            XCTAssertEqual(left[1 - worked], 1, "and nothing in the other")
        }
    }

    // MARK: Whiteboards

    func testAnOpenWhiteboardStaysPutAndShowsEverythingClearOfTheTray() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, board])
        _ = await document.ink(board.id)
        let ink = PKDrawing(strokes: [stroke(from: CGPoint(x: 19_000, y: 19_500), to: CGPoint(x: 21_400, y: 20_900))])
        document.replaceInk(board.id, with: ink)
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow), controller = shown.controller
            shown.session.go(to: 1, animated: false)
            XCTAssertEqual(controller.openBoardID, board.id)
            controller.zoom(to: 1)
            let before = try shown.frame(ofPage: 1)
            for edge in TrayEdge.allCases {
                shown.move(to: edge)
                let place = "\(flow.rawValue), \(edge.rawValue)", now = try shown.frame(ofPage: 1)
                XCTAssertEqual(controller.zoom, 1, place)
                XCTAssertEqual(now.width, before.width, accuracy: 0.5, "\(place): the board keeps its scale")
                XCTAssertEqual(now.minX, before.minX, accuracy: 0.5, "\(place): and doesn't move")
                XCTAssertEqual(now.minY, before.minY, accuracy: 0.5, place)
            }
            for edge in TrayEdge.allCases {
                shown.move(to: edge)
                controller.fit(.page)
                let place = "\(flow.rawValue), \(edge.rawValue)", frame = try shown.frame(ofPage: 1), scale = frame.width / Whiteboard.side
                let everything = Whiteboard.frame(of: board, ink: ink).applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: frame.minX, ty: frame.minY))
                XCTAssertTrue(shown.readable.insetBy(dx: -1, dy: -1).contains(everything), "\(place): \(everything) in \(shown.readable)")
                XCTAssertEqual(everything.midX, shown.readable.midX, accuracy: 1, place)
                XCTAssertEqual(everything.midY, shown.readable.midY, accuracy: 1, place)
            }
            // The tray went to a side while the board was open: the pages behind it have made room too.
            shown.session.leaveBoard()
            let page = try shown.frame(ofPage: 0), scale = page.width / PageSize.letter.points.width
            XCTAssertEqual(page.width + margin * 2 * scale, shown.readable.width, accuracy: 0.5, flow.rawValue)
        }
    }

    // MARK: Waiting

    /// Page 3 at 200%, some way down it, with the tray sent to each edge that has a lane while `body` is under way.
    private func eachLaneThatWaits(_ body: @MainActor (PagesOnScreen, _ move: @MainActor () throws -> Void) async throws -> Void) async throws {
        let document = try await PagesOnScreen.document(self, (0..<6).map { _ in PagesOnScreen.letter })
        for edge in [TrayEdge.leading, .top, .trailing] {
            let shown = try await PagesOnScreen.show(self, document, at: 2), controller = shown.controller, place = edge.rawValue
            controller.zoom(to: 2)
            shown.scroll.contentOffset.y += 240
            await waitUntil { controller.canvas(forPage: 2)?.isLoaded == true }
            var middle = CGPoint.zero
            try await body(shown) {
                let bakes = controller.bakeCount, before = try shown.frame(ofPage: 2)
                middle = try shown.point(ofPage: 2, at: shown.readable.center)
                shown.move(to: edge)
                XCTAssertEqual(controller.bakeCount, bakes, "\(place): not yet")
                XCTAssertEqual(try shown.frame(ofPage: 2), before, "\(place): nothing moves meanwhile")
            }
            let page = try shown.frame(ofPage: 2), now = try shown.point(ofPage: 2, at: shown.readable.center)
            XCTAssertEqual(page.width, controller.zoom * shown.readable.width * PageSize.letter.points.width / (PageSize.letter.points.width + margin * 2),
                           accuracy: 0.5, "\(place): measured in the room the lane leaves")
            XCTAssertEqual(now.x, middle.x, accuracy: 0.5, "\(place): the same point is in the middle of what can be read")
            XCTAssertEqual(now.y, middle.y, accuracy: 0.5, place)
        }
    }

    func testTheLaneWaitsForAPinchToEnd() async throws {
        try await eachLaneThatWaits { shown, move in
            try shown.pinch(by: 1.2) {
                try move()
                XCTAssertEqual(shown.scroll.zoomScale, 1.2, accuracy: 0.001, "the pinch goes on")
            }
            XCTAssertEqual(shown.controller.zoom, 2.4, accuracy: 0.001, "at the zoom the pinch reached")
        }
    }

    func testTheLaneWaitsForAStrokeToEnd() async throws {
        try await eachLaneThatWaits { shown, move in
            let controller = shown.controller, bakes = controller.bakeCount, lift = try shown.touch(page: 2)
            try move()
            for _ in 0..<3 { await PagesOnScreen.pass(CanvasRest.liftPause) }
            XCTAssertEqual(controller.bakeCount, bakes, "not under a pen that is drawing")
            lift()
            await waitUntil { controller.bakeCount != bakes }
            XCTAssertEqual(controller.bakeCount, bakes + 1, "once it has lifted")
            XCTAssertEqual(controller.zoom, 2)
        }
    }
}

/// A notebook's pages in a window of their own, with a toolbox of their own, for the tests of the tray's lane and of the zoom.
@MainActor
struct PagesOnScreen {
    static let portrait = CGSize(width: 834, height: 1194)
    static let landscape = CGSize(width: 1194, height: 834)
    static var letter: NotebookPage { .template(.narrowRuled, color: .white, size: .letter) }

    let session: EditorSession
    let controller: PageStackController
    let toolbox: Toolbox
    let window: UIWindow
    let scroll: UIScrollView
    var document: NotebookDocument { session.document }

    /// The page flow, the margins beside the pages and the locked zooms are as they were once the test is over.
    static func keepSettings(_ test: XCTestCase) {
        for key in [SettingsKey.pageFlow, SettingsKey.edgeToEdge, SettingsKey.lockedZooms] {
            let saved = UserDefaults.standard.object(forKey: key)
            test.addTeardownBlock { UserDefaults.standard.set(saved, forKey: key) }
        }
    }

    static func document(_ test: XCTestCase, _ pages: [NotebookPage]) async throws -> NotebookDocument {
        let root = temporaryRoot(test)
        let manifest = NotebookManifest(title: "Pages", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter), pages: pages)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        return try await NotebookDocument.open(manifest.id, root: root)
    }

    /// Opens at `page`, or where `place` left it, and waits for the pages to have appeared.
    static func show(_ test: XCTestCase, _ document: NotebookDocument, flow: PageFlow = .continuous, edge: TrayEdge = .bottom, at page: Int = 0,
                     place: EditorPlace? = nil, size: CGSize = portrait, rightToLeft: Bool = false) async throws -> PagesOnScreen {
        UserDefaults.standard.set(flow.rawValue, forKey: SettingsKey.pageFlow)
        let toolbox = Toolbox(defaults: nil)
        toolbox.setEdge(edge)
        let session = EditorSession(document: document, initialPageID: place == nil ? document.pages[page].id : nil, initialPlace: place)
        let controller = PageStackController(session: session, toolbox: toolbox)
        session.canvas = controller
        if rightToLeft { controller.view.semanticContentAttribute = .forceRightToLeft }
        let window = try window(test, controller, size: size)
        let scroll = try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first)
        let anchor = try XCTUnwrap(controller.view.subviews.lazy.compactMap { $0 as? ResponderAnchor }.first)
        await waitUntil { anchor.isFirstResponder }
        XCTAssertTrue(anchor.isFirstResponder, "the pages take the keys as they appear")
        return PagesOnScreen(session: session, controller: controller, toolbox: toolbox, window: window, scroll: scroll)
    }

    /// A window of its own for `root`, until the test is over.
    @discardableResult
    static func window(_ test: XCTestCase, _ root: UIViewController, size: CGSize) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = root
        window.overrideUserInterfaceStyle = .light
        window.makeKeyAndVisible()
        // Left in sight, the app's own window can be given the keyboard focus by iPadOS, and every key with it.
        let own = (scene.delegate as? UIWindowSceneDelegate)?.window ?? nil
        own?.isHidden = true
        test.addTeardownBlock { @MainActor in
            window.isHidden = true
            own?.isHidden = false
        }
        root.view.layoutIfNeeded()
        return window
    }

    /// Puts the pages under a bar, which slides away in every mode but writing, and gives back the way into a mode.
    func putUnderABar() -> @MainActor (EditorMode) async -> Void {
        let session = session, pages = controller, window = window, holder = UIViewController()
        window.rootViewController = holder
        holder.addChild(pages)
        holder.view.addSubview(pages.view)
        pages.didMove(toParent: holder)
        return { mode in
            session.enter(mode)
            let start = pages.view.frame.minY, end: CGFloat = mode == .writing ? 82 : 0
            for way in [0.2, 0.7, 1] {
                pages.view.frame = holder.view.bounds.inset(by: UIEdgeInsets(top: start + (end - start) * way, left: 0, bottom: 0, right: 0))
                pages.view.layoutIfNeeded()
                await waitUntil { abs(pages.view.safeAreaInsets.top - max(0, window.safeAreaInsets.top - pages.view.frame.minY)) < 1 }
            }
        }
    }

    /// Comes back once what the pages put off by `delay` before now has had its turn, however slow the machine.
    static func pass(_ delay: TimeInterval) async {
        await withCheckedContinuation { done in DispatchQueue.main.asyncAfter(deadline: .now() + delay * 1.2) { done.resume() } }
    }

    /// What the bar and the tray leave of the view.
    var readable: CGRect {
        let bounds = controller.view.bounds, safe = controller.view.safeAreaInsets, edge = session.trayLane(at: toolbox.edge)
        let isRightToLeft = controller.view.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let isLeft = edge == (isRightToLeft ? .trailing : .leading), isRight = edge == (isRightToLeft ? .leading : .trailing)
        let atFoot = toolbox.edge == .bottom && session.showsToolTray ? ToolTray.lane + safe.bottom : 0
        return bounds.inset(by: UIEdgeInsets(top: safe.top + (edge == .top ? ToolTray.lane + session.trayDrop : 0), left: isLeft ? ToolTray.lane + safe.left : 0,
                                             bottom: atFoot, right: isRight ? ToolTray.lane + safe.right : 0))
    }

    /// The part of the view under the bar, by whose middle an open whiteboard is kept.
    var pageArea: CGRect { controller.view.bounds.inset(by: UIEdgeInsets(top: controller.view.safeAreaInsets.top, left: 0, bottom: 0, right: 0)) }

    /// Where a page is in the view.
    func frame(ofPage index: Int) throws -> CGRect {
        let slot = try XCTUnwrap(controller.canvas(forPage: index)?.superview, "page \(index + 1) is live")
        return slot.convert(slot.bounds, to: controller.view)
    }

    /// The point of a page that is at a spot of the view.
    func point(ofPage index: Int, at spot: CGPoint) throws -> CGPoint {
        let frame = try frame(ofPage: index), scale = frame.width / session.document.pages[index].size.width
        return CGPoint(x: (spot.x - frame.minX) / scale, y: (spot.y - frame.minY) / scale)
    }

    /// Puts the tray at another edge, as Customise Tools does.
    func move(to edge: TrayEdge) {
        toolbox.setEdge(edge)
        controller.toolTrayDidChange()
    }

    /// Turns the iPad, and waits until the next change of width isn't taken for a divider being dragged.
    func resize(to size: CGSize) async {
        window.frame = CGRect(origin: .zero, size: size)
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        await Self.pass(0.3)
    }

    /// Puts a finger that draws on a page, until what is returned is called.
    func touch(page index: Int) throws -> () -> Void {
        let canvas = try XCTUnwrap(controller.canvas(forPage: index)), finger = UITouch()
        canvas.drawingPolicy = .anyInput
        let watch = try XCTUnwrap(canvas.gestureRecognizers?.first { String(describing: type(of: $0)) == "TouchWatch" })
        watch.touchesBegan([finger], with: UIEvent())
        XCTAssertTrue(canvas.canvasRest.isTouched)
        return { watch.touchesEnded([finger], with: UIEvent()) }
    }

    func pinch(by scale: CGFloat) { pinch(by: scale) {} }

    /// A pinch by `scale` from where the pages are, begun, held and let go.
    func pinch(by scale: CGFloat, holding: () throws -> Void) rethrows {
        controller.scrollViewWillBeginZooming(scroll, with: nil)
        scroll.zoomScale = scale
        try holding()
        controller.scrollViewDidEndZooming(scroll, with: nil, atScale: scroll.zoomScale)
    }
}

extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}
