import XCTest
import PencilKit
@testable import OwlLuna

/// Highlights laid in unseen ink while highlights are kept even come back as they were drawn, render group and all.
@MainActor
final class UnseenInkTests: XCTestCase {
    private func mark(y: CGFloat, stamp: TimeInterval) -> PKStroke {
        let points = (0...20).map { i in
            PKStrokePoint(location: CGPoint(x: 100 + CGFloat(i) * 10, y: y), timeOffset: TimeInterval(i) / 60, size: CGSize(width: 14, height: 14),
                          opacity: 1, force: 0, azimuth: .pi / 2, altitude: .pi / 2)
        }
        return PKStroke(ink: PKInk(.marker, color: .systemYellow), path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: stamp)))
    }

    private func grouped(_ strokes: [PKStroke]) -> [PKStroke] {
        guard #available(iOS 27.0, *) else { return strokes }
        let group = UUID()
        return strokes.map { stroke in
            var stroke = stroke
            stroke.renderGroupID = group
            return stroke
        }
    }

    private func waitUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline { try? await Task.sleep(for: .milliseconds(20)) }
    }

    func testAHighlightHiddenAndShownKeepsItsNameAndRenderGroup() throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("render groups came with iOS 27") }
        let drawn = grouped([mark(y: 100, stamp: 1)])[0]
        let hidden = UnseenInk.hidden(drawn), shown = UnseenInk.shown(hidden)
        XCTAssertTrue(UnseenInk.isUnseen(hidden))
        XCTAssertFalse(UnseenInk.isUnseen(shown))
        XCTAssertEqual(shown.ink.color.cgColor.alpha, drawn.ink.color.cgColor.alpha)
        XCTAssertEqual(hidden.id, drawn.id)
        XCTAssertEqual(shown.id, drawn.id)
        XCTAssertEqual(hidden.renderGroupID, drawn.renderGroupID, "hidden, it is still one wet layer with the strokes drawn with it")
        XCTAssertEqual(shown.renderGroupID, drawn.renderGroupID, "and it comes back in that group")
    }

    func testAPagesHighlightsKeepTheirRenderGroupThroughTheGroundAndUndo() async throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("render groups came with iOS 27") }
        UserDefaults.standard.set(true, forKey: SettingsKey.evenHighlights)
        defer { UserDefaults.standard.removeObject(forKey: SettingsKey.evenHighlights) }
        let marks = grouped([mark(y: 100, stamp: 1), mark(y: 110, stamp: 2)])
        let open = try await OpenPage.open(self, ink: marks)
        let canvas = open.canvas, ground = try XCTUnwrap(canvas.ground)
        canvas.evens = true
        canvas.take(PKInkingTool(.marker, color: .systemYellow, width: 20), ruler: false, highlighterOnly: false)
        let groups = marks.map(\.renderGroupID)
        await waitUntil { ground.drawing.strokes.count == 2 && ground.drawing.strokes.allSatisfy(UnseenInk.isUnseen) }
        XCTAssertTrue(ground.drawing.strokes.allSatisfy(UnseenInk.isUnseen))
        XCTAssertEqual(ground.drawing.strokes.map(\.renderGroupID), groups, "the ground holds the highlights out of sight in their groups")

        let third = mark(y: 300, stamp: 3)
        ground.drawing = PKDrawing(strokes: ground.drawing.strokes + [third])
        await waitUntil { open.ink.count == 3 }
        XCTAssertEqual(open.ink.count, 3)
        XCTAssertEqual(open.ink.prefix(2).map(\.renderGroupID), groups, "a stroke drawn after them leaves their groups as they were")
        open.document.undoManager.undo()
        await waitUntil { ground.drawing.strokes.count == 2 }
        XCTAssertEqual(ground.drawing.strokes.map(\.renderGroupID), groups, "and so does Undo")
        XCTAssertEqual(ground.drawing.strokes.map(\.id), marks.map(\.id))
    }
}
