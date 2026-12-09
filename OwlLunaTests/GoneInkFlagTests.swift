import XCTest
import PencilKit
@testable import OwlLuna

/// A canvas marked as maybe showing ink it no longer has stops being so once that no longer applies.
@MainActor
final class GoneInkFlagTests: XCTestCase {
    private func line(y: CGFloat) -> PKStroke {
        let points = (0...10).map { i in
            PKStrokePoint(location: CGPoint(x: 100 + CGFloat(i) * 20, y: y), timeOffset: TimeInterval(i) / 60, size: CGSize(width: 3, height: 3),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date()))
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
