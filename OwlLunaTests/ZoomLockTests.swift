import XCTest
import SwiftData
import PencilKit
@testable import OwlLuna

/// A locked zoom stays put: a pinch does nothing, and the notebook comes back to it on this device.
@MainActor
final class ZoomLockTests: XCTestCase {
    override func setUp() async throws { PagesOnScreen.keepSettings(self) }

    private func kept(_ shown: PagesOnScreen) -> CGFloat? { ZoomLocks.zoom(for: shown.session.document.id) }

    /// Whether the scroll view lets a pinch begin, and two fingers scroll.
    private func takesPinch(_ shown: PagesOnScreen) throws -> Bool {
        shown.scroll.gestureRecognizerShouldBegin(try XCTUnwrap(shown.scroll.pinchGestureRecognizer))
    }

    func testLocksAreKeptByNotebook() throws {
        let name = "zoom-locks-\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        let one = UUID(), other = UUID(), board = UUID()
        XCTAssertNil(ZoomLocks.zoom(for: one, in: defaults))
        ZoomLocks.keep(1.2345678, for: one, in: defaults)
        ZoomLocks.keep(3, for: one, board: board, in: defaults)
        ZoomLocks.keep(0.25, for: other, in: defaults)
        XCTAssertEqual(ZoomLocks.zoom(for: one, in: defaults), 1.2345678)
        XCTAssertEqual(ZoomLocks.zoom(for: one, board: board, in: defaults), 3, "a whiteboard has its own beside the pages'")
        XCTAssertNil(ZoomLocks.zoom(for: other, board: board, in: defaults))
        ZoomLocks.unlock(one, in: defaults)
        XCTAssertNil(ZoomLocks.zoom(for: one, in: defaults))
        XCTAssertNil(ZoomLocks.zoom(for: one, board: board, in: defaults))
        XCTAssertEqual(ZoomLocks.zoom(for: other, in: defaults), 0.25)
    }

    func testADamagedLockNeverGivesAZoomThatCannotBe() throws {
        let name = "zoom-locks-\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        let ids = (0..<6).map { _ in UUID() }, stored: [Any] = [["pages": Double.nan], ["pages": 0.0], ["pages": 1000.0], ["pages": -Double.infinity], 0.5, ["pages": 0.75]]
        defaults.set(Dictionary(uniqueKeysWithValues: zip(ids.map(\.uuidString), stored)), forKey: SettingsKey.lockedZooms)
        XCTAssertEqual(ids.map { ZoomLocks.zoom(for: $0, in: defaults) }, [nil, 0.15, 5, 0.15, nil, 0.75])
        ZoomLocks.keep(2, for: ids[4], in: defaults)
        XCTAssertEqual(ZoomLocks.zoom(for: ids[5], in: defaults), 0.75, "the good ones are kept beside it")
    }

    func testDeletingANotebookForGoodForgetsItsLock() async throws {
        let name = "zoom-locks-\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let store = LibraryStore(root: temporaryRoot(self), context: container.mainContext, defaults: defaults)
        let manifest = NotebookManifest(title: "Locked", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), pages: [PagesOnScreen.letter])
        try await NotebookPackage(root: store.root, id: manifest.id).create(manifest)
        store.index(manifest)
        ZoomLocks.keep(1.5, for: manifest.id, in: defaults)
        let record = try XCTUnwrap(store.record(manifest.id))
        store.moveToTrash([record])
        XCTAssertEqual(ZoomLocks.zoom(for: manifest.id, in: defaults), 1.5, "Recently Deleted keeps it")
        await store.finishWritingNotebooks()
        store.deletePermanently([record])
        XCTAssertNil(ZoomLocks.zoom(for: manifest.id, in: defaults))
    }

    func testAPinchIsRefusedOnPagesAndWhiteboardsAndTwoFingersStillScroll() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, .board(template: .dotted, color: .white)])
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow)
            for page in 0...1 {
                shown.session.go(to: page, animated: false)
                XCTAssertTrue(try takesPinch(shown), "\(flow.rawValue), page \(page + 1)")
                shown.session.setZoomLocked(true)
                XCTAssertFalse(try takesPinch(shown), "\(flow.rawValue), page \(page + 1), locked")
                XCTAssertTrue(shown.scroll.gestureRecognizerShouldBegin(shown.scroll.panGestureRecognizer))
                shown.session.enter(.presenting)
                XCTAssertTrue(try takesPinch(shown), "\(flow.rawValue), page \(page + 1): presenting is not affected")
                shown.session.enter(.writing)
                XCTAssertFalse(try takesPinch(shown))
                shown.session.setZoomLocked(false)
                XCTAssertTrue(try takesPinch(shown), "\(flow.rawValue), page \(page + 1), unlocked again")
            }
        }
    }

    func testPickedValuesAndFitsMoveTheLockAndUnlockingForgetsIt() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            let shown = try await PagesOnScreen.show(self, document, flow: flow, size: PagesOnScreen.landscape), controller = shown.controller
            controller.zoom(to: 1.25)
            XCTAssertNil(kept(shown))
            shown.session.setZoomLocked(true)
            XCTAssertEqual(kept(shown), 1.25)
            XCTAssertEqual(controller.zoom, 1.25, "locking moves nothing")
            for level in ZoomLevels.all {
                controller.zoom(to: CGFloat(level) / 100)
                XCTAssertEqual(controller.zoom, CGFloat(level) / 100, "\(level)% is taken while locked")
                XCTAssertEqual(kept(shown), CGFloat(level) / 100)
                XCTAssertFalse(try takesPinch(shown))
            }
            controller.fit(.width)
            XCTAssertEqual(kept(shown), 1)
            controller.fit(.page)
            XCTAssertLessThan(controller.zoom, 0.6)
            XCTAssertEqual(kept(shown), controller.zoom)
            let zoom = controller.zoom
            shown.session.setZoomLocked(false)
            XCTAssertNil(kept(shown))
            XCTAssertEqual(controller.zoom, zoom, "unlocking moves nothing either")
        }
    }

    func testTheLockedZoomHoldsWhateverChangesRoundThePages() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, PagesOnScreen.letter, board, .template(.blank, color: .white, size: .a5)])
        for flow in PageFlow.allCases {
            for zoom: CGFloat in [0.25, 1.5] {
                let shown = try await PagesOnScreen.show(self, document, flow: flow), controller = shown.controller
                controller.zoom(to: zoom)
                shown.session.setZoomLocked(true)
                func check(_ when: String) {
                    XCTAssertEqual(controller.zoom, zoom, accuracy: 1e-9, "\(flow.rawValue), \(when)")
                    XCTAssertEqual(kept(shown), zoom, "\(flow.rawValue), \(when)")
                }
                await shown.resize(to: PagesOnScreen.landscape)
                check("turned")
                await shown.resize(to: PagesOnScreen.portrait)
                check("turned back")
                for index in [1, 3, 0] {
                    shown.session.go(to: index, animated: false)
                    check("page \(index + 1)")
                }
                for edge in [TrayEdge.leading, .top, .bottom] {
                    shown.move(to: edge)
                    check("the tray at \(edge.rawValue)")
                }
                shown.session.go(to: 2, animated: false)
                XCTAssertEqual(controller.openBoardID, board.id)
                XCTAssertEqual(controller.zoom, 1, "a whiteboard has its own")
                XCTAssertEqual(kept(shown), zoom)
                controller.zoom(to: 3)
                controller.fit(.page)
                XCTAssertEqual(kept(shown), zoom, "what is picked for a whiteboard is not the pages'")
                shown.session.leaveBoard()
                check("back from a whiteboard")
                shown.session.enter(.presenting)
                XCTAssertNotEqual(controller.zoom, zoom, "presenting fits the page by itself")
                shown.session.step(1)
                shown.pinch(by: 1.3)
                XCTAssertEqual(kept(shown), zoom, "which never overwrites the lock")
                shown.session.enter(.writing)
                check("after presenting")
                shown.session.setZoomLocked(false)
            }
        }
    }

    func testANotebookOpensAtItsLockedZoomWhereverItWasLeft() async throws {
        let document = try await PagesOnScreen.document(self, (0..<5).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            for zoom: CGFloat in [0.25, 0.75, 2] {
                let first = try await PagesOnScreen.show(self, document, flow: flow, at: 3)
                first.controller.zoom(to: 1.5)
                first.scroll.contentOffset.y += 200
                let place = try XCTUnwrap(first.controller.place())
                first.window.isHidden = true
                ZoomLocks.keep(zoom, for: document.id)

                for place in [place, nil] {
                    let shown = try await PagesOnScreen.show(self, document, flow: flow, at: 3, place: place)
                    let message = "\(flow.rawValue), \(zoom)×, \(place == nil ? "opened afresh" : "left at 1.5×")"
                    XCTAssertTrue(shown.session.isZoomLocked, message)
                    XCTAssertEqual(shown.controller.zoom, zoom, message)
                    XCTAssertEqual(shown.session.zoomPercent, Int(zoom * 100), message)
                    XCTAssertEqual(shown.session.currentPage, 3, message)
                    XCTAssertFalse(try takesPinch(shown), message)
                    await shown.resize(to: PagesOnScreen.landscape)
                    XCTAssertEqual(shown.controller.zoom, zoom, message)
                    XCTAssertEqual(kept(shown), zoom, "\(message): opening doesn't change it")
                    shown.window.isHidden = true
                }
                ZoomLocks.unlock(document.id)
            }
        }
    }

    func testAWhiteboardOpenedFirstLeavesTheLockToThePages() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, board])
        ZoomLocks.keep(0.5, for: document.id)
        let shown = try await PagesOnScreen.show(self, document, at: 1)
        XCTAssertEqual(shown.controller.openBoardID, board.id)
        XCTAssertEqual(shown.controller.zoom, 1)
        XCTAssertFalse(try takesPinch(shown))
        shown.session.leaveBoard()
        XCTAssertEqual(shown.controller.zoom, 0.5)
        XCTAssertEqual(kept(shown), 0.5)

        // Left on the board, the tab comes back to it, and the pages behind it are still at the lock.
        shown.session.go(to: 1, animated: false)
        shown.controller.zoom(to: 2)
        let place = try XCTUnwrap(shown.controller.place())
        shown.window.isHidden = true
        let back = try await PagesOnScreen.show(self, document, place: place)
        XCTAssertEqual(back.controller.openBoardID, board.id)
        XCTAssertEqual(back.controller.zoom, 2, accuracy: 1e-9)
        back.session.leaveBoard()
        XCTAssertEqual(back.controller.zoom, 0.5)
    }

    func testLockingOnAWhiteboardKeepsTheZoomOfThePagesBehindIt() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, .board(template: .dotted, color: .white)])
        let shown = try await PagesOnScreen.show(self, document)
        shown.controller.zoom(to: 1.25)
        shown.session.go(to: 1, animated: false)
        shown.controller.zoom(to: 3)
        shown.session.setZoomLocked(true)
        XCTAssertEqual(kept(shown), 1.25)
        XCTAssertEqual(shown.controller.zoom, 3)
        shown.session.leaveBoard()
        XCTAssertEqual(shown.controller.zoom, 1.25)
    }

    /// New can make a notebook that is only a whiteboard, with no pages for the lock to keep.
    func testALockedWhiteboardOpensAtItsZoomAgain() async throws {
        for others in [[], [PagesOnScreen.letter]] {
            var board = NotebookPage.board(template: .dotted, color: .white)
            board.items = [PageItem(content: .tape(.mustard), center: CGPoint(x: 900, y: 700), size: CGSize(width: 1600, height: 22))]
            let root = temporaryRoot(self), place = "\(others.count) pages before it"
            let manifest = NotebookManifest(title: "Board", defaults: PageDefaults(template: .dotted, paperColor: .white, pageSize: .letter), pages: others + [board])
            try await NotebookPackage(root: root, id: manifest.id).create(manifest)
            /// Opens it from its file, and waits for the board to have been placed by the ink that is read afterwards.
            func open() async throws -> PagesOnScreen {
                let shown = try await PagesOnScreen.show(self, try await NotebookDocument.open(manifest.id, root: root), at: others.count)
                var looks = 0
                await waitUntil {
                    looks += shown.document.loadedInk(board.id) == nil ? 0 : 1
                    return looks > 2
                }
                XCTAssertEqual(shown.controller.openBoardID, board.id, place)
                return shown
            }
            var shown = try await open()
            let fitted = shown.controller.zoom
            XCTAssertLessThan(fitted, 0.45, "\(place): it shows everything")
            for zoom: CGFloat in [0.5, 3] {
                shown.controller.zoom(to: zoom)
                shown.session.setZoomLocked(true)
                shown.window.isHidden = true
                shown = try await open()
                XCTAssertEqual(shown.controller.zoom, zoom, accuracy: 1e-9, "\(place): locked at \(zoom)")
                XCTAssertEqual(shown.session.zoomPercent, Int(zoom * 100), place)
                XCTAssertFalse(try takesPinch(shown), place)
            }
            shown.controller.zoom(to: 2)
            shown.window.isHidden = true
            shown = try await open()
            XCTAssertEqual(shown.controller.zoom, 2, accuracy: 1e-9, "\(place): what is picked moves the lock")
            shown.session.setZoomLocked(false)
            shown.window.isHidden = true
            shown = try await open()
            XCTAssertEqual(shown.controller.zoom, fitted, accuracy: 1e-9, "\(place): unlocked, it shows everything again")
        }
    }

    func testALockThatClosesDuringAPinchKeepsWhereItEnds() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await PagesOnScreen.show(self, document)
        shown.pinch(by: 1.3) {
            shown.session.setZoomLocked(true)
            XCTAssertNil(kept(shown), "not while it is still going")
            shown.scroll.zoomScale = 1.8
        }
        XCTAssertEqual(shown.controller.zoom, 1.8, accuracy: 0.001)
        XCTAssertEqual(kept(shown), shown.controller.zoom)
        XCTAssertFalse(try takesPinch(shown), "the next one is refused")
    }
}
