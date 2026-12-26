import XCTest
import PencilKit
@testable import OwlLuna

/// A second screen that shows only the page while the notebook is written in.
@MainActor
final class SecondScreenCanvasTests: XCTestCase {
    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.secondScreen)
        SecondScreenInset.isOn = true
        addTeardownBlock { @MainActor in
            UserDefaults.standard.set(saved, forKey: SettingsKey.secondScreen)
            SecondScreenInset.isOn = false
        }
    }

    private func choose(_ screen: SecondScreen) { UserDefaults.standard.set(screen.rawValue, forKey: SettingsKey.secondScreen) }

    private func wait(_ message: String, line: UInt = #line, until isTrue: () -> Bool) async {
        for _ in 0..<200 where !isTrue() { try? await Task.sleep(for: .seconds(0.05)) }
        XCTAssertTrue(isTrue(), message, line: line)
    }

    private var stage: PresentationStageController? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).filter { !$0.isHidden }
            .compactMap { $0.rootViewController as? PresentationStageController }.first
    }

    private var pageView: UIImageView? { stage?.view.subviews.compactMap { $0 as? UIImageView }.first }

    private func open(_ pages: [NotebookPage]) async throws -> (session: EditorSession, controller: PageStackController, window: UIWindow) {
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Lecture", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), pages: pages)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let session = EditorSession(document: try await NotebookDocument.open(manifest.id, root: root))
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            window.rootViewController = nil
            window.isHidden = true
            ExternalDisplay.shared.end(for: controller)
        }
        controller.view.layoutIfNeeded()
        await wait("the page is ready to write on") { controller.canvas(forPage: 0)?.isLoaded == true }
        return (session, controller, window)
    }

    private var letter: NotebookPage { .template(.blank, color: .white, size: .letter) }

    /// The darkest a pixel round `point` of the page is on the second screen's picture, from 0 to 1.
    private func darkness(at point: CGPoint, pageWidth: CGFloat = 612) -> CGFloat {
        guard let picture = pageView?.image?.cgImage else { return 0 }
        let scale = CGFloat(picture.width) / pageWidth, side = 9
        var pixels = [UInt8](repeating: 255, count: side * side)
        let ctx = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
                            bitmapInfo: CGImageAlphaInfo.none.rawValue)
        ctx?.draw(picture, in: CGRect(x: -point.x * scale + CGFloat(side) / 2, y: point.y * scale - CGFloat(picture.height) + CGFloat(side) / 2,
                                      width: CGFloat(picture.width), height: CGFloat(picture.height)))
        return 1 - CGFloat(pixels.min() ?? 255) / 255
    }

    func testThePageGoesUpWhileWritingAndFollowsTheInk() async throws {
        choose(.mirror)
        let (session, _, _) = try await open([letter, letter])
        XCTAssertNil(stage, "the screen mirrors the iPad until the page is chosen")

        choose(.whole)
        await wait("the page goes up") { pageView?.image != nil }
        XCTAssertEqual(session.mode, .writing, "nothing about the editor changes")
        let spot = CGPoint(x: 300, y: 400), document = session.document, page = document.pages[0].id
        XCTAssertLessThan(darkness(at: spot), 0.1)

        document.canvasDidChangeInk(page, to: PKDrawing(strokes: [dot(at: spot)]))
        await wait("what is written shows") { darkness(at: spot) > 0.5 }
        try await Task.sleep(for: .seconds(0.1))
        document.undoManager.undo()
        await wait("and is gone once undone") { darkness(at: spot) < 0.1 }

        session.go(to: 1, animated: false)
        document.canvasDidChangeInk(document.pages[1].id, to: PKDrawing(strokes: [dot(at: CGPoint(x: 100, y: 100))]))
        await wait("the page turned to follows") { darkness(at: CGPoint(x: 100, y: 100)) > 0.5 }

        choose(.mirror)
        await wait("the screen is handed back") { stage == nil }
    }

    func testTheWholePageStaysWholeAndThePageAsSeenFollowsTheZoom() async throws {
        choose(.whole)
        let (_, controller, _) = try await open([letter])
        await wait("the page goes up") { pageView?.image != nil }
        controller.setZoom(3)
        let screen = try XCTUnwrap(stage).view.bounds
        try await Task.sleep(for: .seconds(0.3))
        XCTAssertEqual(try XCTUnwrap(pageView).frame.height, screen.height, accuracy: 0.5, "zooming in on the iPad doesn't show")

        choose(.seen)
        await wait("the screen shows the part that is zoomed in on") { (pageView?.frame.height ?? 0) > screen.height * 1.5 }
        choose(.whole)
        await wait("and all of it again") { abs((pageView?.frame.height ?? 0) - screen.height) < 0.5 }
    }

    func testAnOpenWhiteboardShowsWhatIsOnIt() async throws {
        choose(.whole)
        let board = NotebookPage.board(template: .blank, color: .white)
        let (session, controller, _) = try await open([letter, board])
        session.go(to: 1, animated: false)
        await wait("the board opens") { controller.openBoardID == board.id }
        await wait("and goes up") { pageView?.image != nil }
        let spot = CGPoint(x: 21_000, y: 19_500), ink = PKDrawing(strokes: [dot(at: spot)])
        session.document.canvasDidChangeInk(board.id, to: ink)
        let frame = Whiteboard.frame(of: board, ink: ink)
        await wait("the ink on it shows, wherever it is") {
            darkness(at: CGPoint(x: spot.x - frame.minX, y: spot.y - frame.minY), pageWidth: frame.width) > 0.5
        }
    }

    func testALockedNotebookLeavesTheScreenBlack() async throws {
        choose(.whole)
        let (session, _, _) = try await open([letter])
        await wait("the page goes up") { pageView?.image != nil }
        XCTAssertEqual(pageView?.isHidden, false)
        session.isCovered = true
        XCTAssertEqual(pageView?.isHidden, true)
        session.isCovered = false
        XCTAssertEqual(pageView?.isHidden, false)
    }

    func testPresentingTakesTheScreenAndGivesItBackToWhatWasChosen() async throws {
        choose(.mirror)
        let (session, _, _) = try await open([letter])
        session.enter(.presenting)
        await wait("presenting puts the page up whatever is chosen") { pageView?.image != nil }
        session.enter(.writing)
        XCTAssertNil(stage)

        choose(.whole)
        await wait("the page goes up") { pageView?.image != nil }
        session.enter(.presenting)
        session.enter(.writing)
        XCTAssertNotNil(stage, "the page stays up after presenting")
    }

    func testTheCameraKeepsThePageUpAndClosingTheNotebookTakesItDown() async throws {
        choose(.whole)
        let (_, controller, window) = try await open([letter])
        await wait("the page goes up") { pageView?.image != nil }

        controller.setModalShowing(true)
        let cover = UIViewController()
        cover.modalPresentationStyle = .fullScreen
        controller.present(cover, animated: false)
        await wait("the pages are covered") { controller.view.window == nil }
        try await Task.sleep(for: .seconds(1))
        XCTAssertNotNil(stage, "a cover of the editor's own doesn't show the iPad")
        cover.dismiss(animated: false)
        await wait("the pages are back") { controller.view.window != nil }
        controller.setModalShowing(false)

        window.rootViewController = UIViewController()
        await wait("the screen mirrors the iPad again") { stage == nil }
        XCTAssertTrue(ExternalDisplay.shared.isFree)
    }

    func testOfTwoNotebooksTheOneWorkedInHasTheScreen() async throws {
        choose(.whole)
        let first = try await open([letter])
        await wait("the page goes up") { pageView?.image != nil }
        let second = try await open([.template(.blank, color: .white, size: .a5)])
        second.controller.paneBecameActive()
        let shape = PageSize.a5.points.width / PageSize.a5.points.height
        await wait("the second one's page is up") { pageView.map { abs($0.frame.width / $0.frame.height - shape) < 0.01 } == true }
        second.window.rootViewController = nil
        await wait("and the first one's again once that is closed") {
            pageView.map { abs($0.frame.width / $0.frame.height - 612.0 / 792) < 0.01 } == true
        }
        XCTAssertNotNil(first.controller.view.window)
    }

    // MARK: The line being drawn

    func testALineStandsInForItsInkUntilThePictureHasIt() {
        let stage = PresentationStageController(), page = UUID(), rect = CGRect(x: 0, y: 0, width: 612, height: 792)
        stage.show(UIImage(), of: page, rect: rect, landed: 0)
        stage.trace(.began(color: .black, width: 2), on: page)
        stage.trace(.moved([.zero, CGPoint(x: 50, y: 50)]), on: page)
        XCTAssertEqual(stage.standIns, 1)
        stage.show(UIImage(), of: page, rect: rect, landed: stage.landed)
        XCTAssertEqual(stage.standIns, 1, "a picture from before the line landed leaves it up")
        stage.trace(.ended, on: page)
        stage.trace(.landed, on: page)
        stage.trace(.began(color: .black, width: 2), on: page)
        stage.show(UIImage(), of: page, rect: rect, landed: stage.landed)
        XCTAssertEqual(stage.standIns, 1, "the first line is in the picture, the next is still being drawn")
        stage.trace(.dropped, on: page)
        XCTAssertEqual(stage.standIns, 0, "a line that became a pinch goes")

        stage.trace(.began(color: .black, width: 2), on: page)
        stage.show(UIImage(), of: UUID(), rect: rect, landed: 0)
        XCTAssertEqual(stage.standIns, 0, "lines don't stay for another page")
    }

    func testALineCurvesAsItsStrokeWill() {
        let points = (0..<8).map { CGPoint(x: 60 * CGFloat($0), y: $0.isMultiple(of: 2) ? 0 : 60) }
        var line = InkTrace()
        for point in points { line.add(point) }
        let stroke = PKStrokePath(controlPoints: points.map {
            PKStrokePoint(location: $0, timeOffset: 0, size: CGSize(width: 2, height: 2), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }, creationDate: Date())
        let near = line.path.copy(strokingWithWidth: 1, lineCap: .round, lineJoin: .round, miterLimit: 1)
        // The last stretch is still a straight line to the touch.
        for at in stride(from: CGFloat(0), through: 6, by: 0.25) {
            XCTAssertTrue(near.contains(stroke.interpolatedLocation(at: at)), "at \(at)")
        }
    }

    func testALineThatLeftNoInkGoes() async {
        let stage = PresentationStageController(), page = UUID()
        stage.show(UIImage(), of: page, rect: CGRect(x: 0, y: 0, width: 612, height: 792), landed: 0)
        stage.trace(.began(color: .black, width: 2), on: page)
        stage.trace(.ended, on: page)
        XCTAssertEqual(stage.standIns, 1)
        await wait("nothing landed for it") { stage.standIns == 0 }
    }
}
