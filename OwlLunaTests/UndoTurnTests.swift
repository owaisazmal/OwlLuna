import XCTest
import PencilKit
@testable import OwlLuna

private final class InkListener: InkObserver {
    var replaced: [UUID] = []
    func document(_ document: NotebookDocument, didReplaceInkOf pageID: UUID) { replaced.append(pageID) }
}

/// Many undo steps taken at once, and undo turned back and forward while Undo is held.
@MainActor
final class UndoTurnTests: XCTestCase {
    private func makeDocument(pages: Int = 4) async throws -> (NotebookDocument, StorageRoot) {
        let root = temporaryRoot(self)
        let paper = PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter)
        let manifest = NotebookManifest(title: "Turn", defaults: paper, pages: (0..<pages).map { _ in paper.newPage() })
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        document.undoManager.groupsByEvent = false
        for page in document.pages { _ = await document.ink(page.id) }
        return (document, root)
    }

    private func onScreen(_ document: NotebookDocument) throws -> (EditorSession, PageStackController) {
        let session = EditorSession(document: document)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        return (session, controller)
    }

    private func step(_ document: NotebookDocument, _ change: () -> Void) {
        document.undoManager.beginUndoGrouping()
        change()
        document.undoManager.endUndoGrouping()
    }

    private func ink(_ count: Int) -> PKDrawing {
        PKDrawing(strokes: (0..<count).map { dot(at: CGPoint(x: 60 + CGFloat($0 % 20) * 25, y: 80 + CGFloat($0 / 20) * 24)) })
    }

    private func write(_ count: Int, on page: UUID, in document: NotebookDocument) {
        let before = document.loadedInk(page)?.strokes.count ?? 0
        for stroke in 1...count { step(document) { document.canvasDidChangeInk(page, to: ink(before + stroke)) } }
    }

    private func strokes(_ document: NotebookDocument, _ page: Int) -> Int? {
        document.loadedInk(document.pages[page].id)?.strokes.count
    }

    func testManyStepsTellTheCanvasOnce() async throws {
        let (document, _) = try await makeDocument()
        let listener = InkListener()
        document.inkObserver = listener
        let page = document.pages[0].id
        write(30, on: page, in: document)

        XCTAssertEqual(document.takeSteps(-25), page)
        XCTAssertEqual(strokes(document, 0), 5)
        XCTAssertEqual(listener.replaced, [page], "one drawing for the canvas, not twenty-five")
        XCTAssertEqual(document.undoManager.undoCount, 5)
        XCTAssertEqual(document.undoManager.redoCount, 25)

        document.takeSteps(10)
        XCTAssertEqual(strokes(document, 0), 15)
        XCTAssertEqual(listener.replaced, [page, page])
        document.takeSteps(500)
        XCTAssertEqual(strokes(document, 0), 30, "more than there are takes what there is")
        document.takeSteps(-500)
        XCTAssertEqual(strokes(document, 0), 0)
        XCTAssertNil(document.takeSteps(-1))
        XCTAssertFalse(document.isTakingSteps)
    }

    /// Ink, pages put in, taken out and moved, and papers: together they come out as they do one at a time.
    func testManyStepsComeOutAsOneAtATimeDoes() async throws {
        let (document, _) = try await makeDocument()
        let original = document.pages
        write(3, on: original[0].id, in: document)
        step(document) { document.insertPages([.template(.grid, color: .ivory, size: .a4)], at: 1) }
        let added = document.pages[1].id
        _ = await document.ink(added)
        write(2, on: added, in: document)
        step(document) { document.removePages([original[3].id]) }
        step(document) { document.movePage(from: 0, to: 2) }
        step(document) { document.setPaper(template: .dotted, color: .yellow, forPage: original[1].id) }
        step(document) { document.removePages([added]) }
        write(4, on: original[2].id, in: document)

        func state() -> String {
            document.pages.map { "\($0.id) \($0.appearanceKey) \(document.loadedInk($0.id)?.strokes.count ?? -1)" }.joined(separator: "\n")
        }
        let count = document.undoManager.undoCount
        var states = [state()]
        for _ in 0..<count { document.undoManager.undo(); states.append(state()) }
        document.takeSteps(count)
        XCTAssertEqual(state(), states[0])

        var structureTold = 0
        document.onStructureChange = { structureTold += 1 }
        for back in 1...count {
            structureTold = 0
            document.takeSteps(-back)
            XCTAssertEqual(state(), states[back], "\(back) back")
            XCTAssertLessThanOrEqual(structureTold, 1)
            document.takeSteps(back)
            XCTAssertEqual(state(), states[0], "\(back) back and forward again")
        }
    }

    func testStepsAreSaved() async throws {
        let (document, root) = try await makeDocument(pages: 1)
        document.saveDelay = .milliseconds(20)
        write(12, on: document.pages[0].id, in: document)
        document.takeSteps(-7)
        await document.flush()
        let again = try await NotebookDocument.open(document.id, root: root)
        let saved = await again.ink(again.pages[0].id)
        XCTAssertEqual(saved.strokes.count, 5)
    }

    func testThePageFollowsATurnAndEndsWhereItIsLeft() async throws {
        let (document, _) = try await makeDocument()
        let (session, controller) = try onScreen(document)
        let page = document.pages[0].id
        await waitUntil { controller.canvas(forPage: 0)?.isLoaded == true }
        write(40, on: page, in: document)

        session.beginUndoTurn()
        let turn = try XCTUnwrap(session.undoTurn)
        XCTAssertEqual([turn.start, turn.at, turn.total, turn.offset], [40, 40, 40, 0])
        for place in stride(from: 39, through: 4, by: -1) { turn.turn(to: place) }
        XCTAssertEqual(turn.wanted, 4)
        XCTAssertEqual(turn.at, 39, "the rest wait until the first is drawn")
        await waitUntil { turn.at == 4 }
        XCTAssertEqual(strokes(document, 0), 4)
        XCTAssertEqual(controller.canvas(forPage: 0)?.ink.strokes.count, 4)
        XCTAssertEqual(turn.offset, -36)

        turn.turn(to: 900)
        await waitUntil { turn.at == 40 }
        XCTAssertEqual(turn.wanted, 40, "it stops at the last step there is")
        turn.turn(to: -3)
        await waitUntil { turn.at == 0 }
        XCTAssertEqual(strokes(document, 0), 0)
        XCTAssertEqual(turn.total, 40)
    }

    /// A Pencil landing puts the wheel away, and a drawing given to the canvas then would lose its stroke.
    func testAWheelPutAwayTakesNoMoreSteps() async throws {
        let (document, _) = try await makeDocument()
        let (session, controller) = try onScreen(document)
        await waitUntil { controller.canvas(forPage: 0)?.isLoaded == true }
        write(40, on: document.pages[0].id, in: document)

        session.beginUndoTurn()
        let turn = try XCTUnwrap(session.undoTurn)
        turn.turn(to: 39)
        turn.turn(to: 10)
        XCTAssertEqual(turn.at, 39, "the rest wait until the first is drawn")
        session.undoTurn = nil
        // Past the quarter of a second the canvas is waited for.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(strokes(document, 0), 39)
        turn.turn(to: 5)
        XCTAssertEqual(strokes(document, 0), 39, "nor for a finger still on it as it fades")

        document.undoManager.undo()
        XCTAssertEqual(strokes(document, 0), 38)
        document.undoManager.redo()
        XCTAssertEqual(strokes(document, 0), 39)
        session.beginUndoTurn()
        let next = try XCTUnwrap(session.undoTurn)
        next.turn(to: 20)
        await waitUntil { next.at == 20 }
        XCTAssertEqual(strokes(document, 0), 20, "brought out again, it turns")
    }

    func testAStepOnAPageOffTheScreenBringsItUp() async throws {
        let (document, _) = try await makeDocument(pages: 6)
        let (session, controller) = try onScreen(document)
        write(2, on: document.pages[5].id, in: document)
        write(2, on: document.pages[0].id, in: document)
        XCTAssertTrue(controller.isOnScreen(page: 0))
        XCTAssertFalse(controller.isOnScreen(page: 5))

        session.beginUndoTurn()
        let turn = try XCTUnwrap(session.undoTurn)
        turn.turn(to: 2)
        await waitUntil { turn.at == 2 }
        XCTAssertEqual(session.currentPage, 0, "the page on show stays put for its own steps")
        turn.turn(to: 1)
        await waitUntil { turn.at == 1 }
        XCTAssertEqual(session.currentPage, 5)
        XCTAssertTrue(controller.isOnScreen(page: 5))
        turn.turn(to: 4)
        await waitUntil { turn.at == 4 }
        XCTAssertEqual(session.currentPage, 0, "and back for the steps after")
    }

    func testWhatHappensToTheStepsMeanwhileIsTakenIn() async throws {
        let (document, _) = try await makeDocument()
        let session = EditorSession(document: document)
        let page = document.pages[0].id
        write(10, on: page, in: document)

        session.beginUndoTurn()
        let turn = try XCTUnwrap(session.undoTurn)
        turn.turn(to: 6)
        document.undoManager.undo()
        session.refreshUndoState()
        XCTAssertEqual([turn.at, turn.wanted, turn.offset], [5, 5, -5], "a step undone with the keyboard moves the wheel with it")

        document.undoManager.levelsOfUndo = 3
        turn.refresh()
        XCTAssertEqual(turn.at, document.undoManager.undoCount)
        XCTAssertEqual(turn.wanted, turn.at)
        document.undoManager.levelsOfUndo = 200

        write(1, on: page, in: document)
        session.refreshUndoState()
        XCTAssertTrue(turn.isOver, "a new stroke makes them other steps")
        XCTAssertNil(session.undoTurn)
        let now = strokes(document, 0)
        turn.turn(to: 0)
        XCTAssertEqual(strokes(document, 0), now, "and one that is over takes none")
    }

    func testNothingToTurnMeansNoTurn() async throws {
        let (document, _) = try await makeDocument()
        let session = EditorSession(document: document)
        session.beginUndoTurn()
        XCTAssertNil(session.undoTurn)
        write(1, on: document.pages[0].id, in: document)
        session.isEditingText = true
        session.beginUndoTurn()
        XCTAssertNil(session.undoTurn, "a box being typed in keeps to its own undo")
        session.isEditingText = false
        document.undoManager.undo()
        session.beginUndoTurn()
        XCTAssertNotNil(session.undoTurn, "with everything undone it can still be turned forward")
    }

    private func touch(_ stage: HeldTouch.Stage, _ x: CGFloat, on view: UIView) -> HeldTouch {
        HeldTouch(stage: stage, from: CGPoint(x: 400, y: 50), to: CGPoint(x: 400 + x, y: 50), isPencil: false, view: view)
    }

    func testADragTurnsAStepForEachRibAndSettlesOnOne() async throws {
        let (document, _) = try await makeDocument()
        let session = EditorSession(document: document), view = UIView()
        write(10, on: document.pages[0].id, in: document)
        session.beginUndoTurn()
        let turn = try XCTUnwrap(session.undoTurn)
        XCTAssertFalse(turn.name.isEmpty, "at rest it names the step that Undo would take")

        turn.follow(touch(.changed, -60, on: view))
        XCTAssertEqual(turn.offset, 0, "a touch that never took hold turns nothing")
        turn.follow(touch(.began, 0, on: view))
        turn.follow(touch(.changed, -5, on: view))
        XCTAssertEqual(turn.offset, 0)
        XCTAssertEqual(turn.place, 10 - 5.0 / 12, accuracy: 0.001, "the ribs move with the finger between steps")
        turn.follow(touch(.changed, -40, on: view))
        XCTAssertEqual(turn.offset, -3)
        turn.follow(touch(.ended, -40, on: view))
        XCTAssertEqual(turn.place, 7, "let go, it settles on the step")
        XCTAssertEqual(strokes(document, 0), 7)

        turn.follow(touch(.began, 0, on: view))
        turn.follow(touch(.changed, -500, on: view))
        XCTAssertEqual([turn.offset, turn.at], [-10, 0], "it stops at the first step")
        turn.follow(touch(.changed, 24, on: view))
        XCTAssertEqual(turn.offset, -1, "and takes up from where it was taken hold of")
        document.undoManager.undo()
        session.refreshUndoState()
        XCTAssertEqual(turn.offset, -2)
        turn.follow(touch(.changed, 24, on: view))
        XCTAssertEqual(turn.offset, -2, "a step undone meanwhile moves the hold with it")
        turn.follow(touch(.ended, 24, on: view))

        view.semanticContentAttribute = .forceRightToLeft
        turn.follow(touch(.began, 0, on: view))
        turn.follow(touch(.ended, -24, on: view))
        XCTAssertEqual(turn.offset, 0, "right to left, forward is to the left")
    }

    func testTheWheelStandsClearOfItsButtonAndOnTheScreen() {
        let area = CGRect(x: 0, y: 74, width: 1032, height: 1302), size = UndoWheel.size
        func wheel(_ button: CGRect?, beside: Bool = false, in area: CGRect = area) -> CGRect {
            let centre = UndoWheel.centre(by: button, beside: beside, in: area)
            return CGRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: size.height)
        }
        let places: [(String, CGRect, Bool)] = [
            ("the bar", CGRect(x: 644, y: 30, width: 44, height: 44), false), ("the bar's corner", CGRect(x: 4, y: 30, width: 44, height: 44), false),
            ("the shapes", CGRect(x: 700, y: 1240, width: 44, height: 44), false), ("a rail", CGRect(x: 988, y: 300, width: 44, height: 44), true),
            ("a rail on the left", CGRect(x: 0, y: 80, width: 44, height: 44), true),
        ]
        for (name, button, beside) in places {
            let frame = wheel(button, beside: beside)
            XCTAssertFalse(frame.intersects(button), name)
            XCTAssertTrue(area.contains(frame), name)
        }
        XCTAssertGreaterThan(wheel(places[0].1).minY, places[0].1.maxY, "under the bar")
        XCTAssertLessThan(wheel(places[2].1).maxY, places[2].1.minY, "over the shapes")
        XCTAssertEqual(wheel(nil).midX, area.midX, "and in the middle with no button to stand by")
        XCTAssertTrue(CGRect(x: 0, y: 0, width: 320, height: 500).contains(wheel(CGRect(x: 270, y: 0, width: 44, height: 44), in: CGRect(x: 0, y: 0, width: 320, height: 500))))
    }
}
