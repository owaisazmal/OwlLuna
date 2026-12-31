import XCTest
import PencilKit
@testable import OwlLuna

/// Hears what a canvas is given, and passes it on.
private final class DrawingEar: NSObject, PKCanvasViewDelegate {
    private let next: PKCanvasViewDelegate?
    private(set) var given: [[PKStroke]] = []

    init(on canvas: PKCanvasView) {
        next = canvas.delegate
        super.init()
        canvas.delegate = self
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        given.append(canvasView.drawing.strokes)
        next?.canvasViewDrawingDidChange?(canvasView)
    }

    func canvasViewDidFinishRendering(_ canvasView: PKCanvasView) { next?.canvasViewDidFinishRendering?(canvasView) }
}

/// A canvas marked as maybe showing ink it no longer has is drawn again, and stops being marked once that no longer applies.
@MainActor
final class GoneInkFlagTests: XCTestCase {
    private func line(y: CGFloat, _ ink: PKInk = PKInk(.pen, color: .black)) -> PKStroke {
        let points = (0...10).map { i in
            PKStrokePoint(location: CGPoint(x: 100 + CGFloat(i) * 20, y: y), timeOffset: TimeInterval(i) / 60, size: CGSize(width: 3, height: 3),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: ink, path: PKStrokePath(controlPoints: points, creationDate: Date()))
    }

    /// Takes the page's last highlight away as if PencilKit still drew it live, and tells what the redraw then gives its canvas.
    private func redraw(ofGroundIn open: OpenPage, leaving ink: [PKStroke]) async throws -> [[PKStroke]] {
        let ground = try XCTUnwrap(open.canvas.ground)
        await waitUntil { ground.drawing.strokes.count == ink.count + 1 && !ground.hasBlankInkTile }
        ground.mayShowGoneInk = true
        open.canvas.ink = PKDrawing(strokes: ink)
        let ear = DrawingEar(on: ground)
        await waitUntil { !ground.mayShowGoneInk }
        XCTAssertFalse(ground.mayShowGoneInk, "the canvas was drawn again")
        XCTAssertEqual(ground.drawing.strokes.count, ink.count)
        XCTAssertEqual(open.canvas.ink.strokes.count, ink.count)
        XCTAssertFalse(open.document.undoManager.canUndo, "the redraw is no change to the page")
        return ear.given
    }

    func testAnEmptiedCanvasIsDrawnAgainWithAStrokeThatShowsNothing() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100, PKInk(.marker, color: .yellow))])
        let given = try await redraw(ofGroundIn: open, leaving: [])
        // Given nothing twice, PencilKit doesn't wait for its copy of the stroke it drew live, and the copy stays on the page.
        XCTAssertEqual(given.map(\.count), [1, 0])
        XCTAssertEqual(given.first?.first?.ink.color.cgColor.alpha, 0)
    }

    func testACanvasThatKeepsInkIsEmptiedAndGivenItBack() async throws {
        let kept = line(y: 300, PKInk(.marker, color: .yellow))
        let open = try await OpenPage.open(self, ink: [kept, line(y: 100, PKInk(.marker, color: .yellow))])
        let given = try await redraw(ofGroundIn: open, leaving: [kept])
        XCTAssertEqual(given.map(\.count), [0, 1])
        XCTAssertEqual(given.last?.first?.path.creationDate, kept.path.creationDate)
    }

    func testAStrokeLandingClearsTheMark() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100)])
        let canvas = open.canvas
        canvas.mayShowGoneInk = true
        // Checked before the canvas renders, which would clear it another way.
        canvas.drawing = PKDrawing(strokes: canvas.drawing.strokes + [line(y: 200)])
        XCTAssertFalse(canvas.mayShowGoneInk, "PencilKit draws the tiles again for a stroke that lands")
    }

    func testACanvasGivenAnotherPageOrPooledLosesTheMark() async throws {
        let open = try await OpenPage.open(self, ink: [line(y: 100)])
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground)
        let page = canvas.pageID
        defer { canvas.pageID = page }
        for next in [UUID(), nil] as [UUID?] {
            canvas.mayShowGoneInk = true
            ground.mayShowGoneInk = true
            canvas.pageID = next
            XCTAssertFalse(canvas.mayShowGoneInk)
            XCTAssertFalse(ground.mayShowGoneInk, "the ground goes with its page")
        }
    }
}
