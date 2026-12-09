import XCTest
import PencilKit
@testable import OwlLuna

/// A shape the tray's lasso holds alone, reshaped by its tabs in a real editor.
@MainActor
final class ShapeReshapeCanvasTests: XCTestCase {
    private let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
    private let everything = [CGPoint(x: -5000, y: -5000), CGPoint(x: 5000, y: -5000), CGPoint(x: 5000, y: 5000), CGPoint(x: -5000, y: 5000)]
    private let pen = PKInkingTool(.pen, color: .black, width: 4)

    private func openEditor(_ shape: SnappedShape) async throws -> (session: EditorSession, controller: PageStackController, overlay: InkLassoOverlay) {
        let flow = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        UserDefaults.standard.set(PageFlow.continuous.rawValue, forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(flow, forKey: SettingsKey.pageFlow) }
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Notes", defaults: paper, pages: (0..<2).map { _ in paper.newPage() })
        let package = NotebookPackage(root: root, id: manifest.id)
        try await package.create(manifest)
        let ink = PKDrawing(strokes: [ShapeSnap.stroke(shape, tool: pen, startingNear: .zero)])
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [manifest.pages[0].id: ink]))
        let session = EditorSession(document: try await NotebookDocument.open(manifest.id, root: root))
        let toolbox = Toolbox(defaults: nil)
        let controller = PageStackController(session: session, toolbox: toolbox)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        for _ in 0..<100 where controller.canvas(forPage: 0)?.isLoaded != true { try? await Task.sleep(for: .seconds(0.05)) }
        toolbox.take(.lasso)
        controller.catchInk(inside: everything)
        session.document.undoManager.groupsByEvent = false
        XCTAssertEqual(session.inkSelectionCount, 1)
        return (session, controller, try find(InkLassoOverlay.self, in: controller.view))
    }

    private func step(_ session: EditorSession, _ change: () -> Void) {
        session.document.undoManager.beginUndoGrouping()
        change()
        session.document.undoManager.endUndoGrouping()
    }

    private func find<View: UIView>(_ type: View.Type, in root: UIView, where test: (View) -> Bool = { _ in true }) throws -> View {
        var views = [root]
        while !views.isEmpty {
            let view = views.removeFirst()
            if let found = view as? View, test(found) { return found }
            views += view.subviews
        }
        XCTFail("no \(type) in the editor")
        throw CancellationError()
    }

    private func held(_ session: EditorSession) throws -> SnappedShape {
        let document = session.document
        return try XCTUnwrap(ShapeGeometry.shape(of: try XCTUnwrap(document.loadedInk(document.pages[0].id)?.strokes.first)))
    }

    func testALetGoDragPutsTheBoxAndTabsBackRoundTheShapeAsItWas() async throws {
        let line = SnappedShape.line(CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 100))
        let (session, controller, overlay) = try await openEditor(line)
        let box = try XCTUnwrap(overlay.selectionBox), tabs = overlay.shapeTabs
        let end = tabs[1]
        controller.beginReshape(end.handle, from: end.at)
        controller.trackReshape(to: CGPoint(x: end.at.x + 150, y: end.at.y + 120))
        XCTAssertGreaterThan(try XCTUnwrap(overlay.selectionBox).size.height, box.size.height + 100, "the box follows the drag")

        controller.cancelReshape()
        let back = try XCTUnwrap(overlay.selectionBox)
        XCTAssertEqual(back.center.x, box.center.x, accuracy: 0.01, "let go, the box is round the shape as it was")
        XCTAssertEqual(back.center.y, box.center.y, accuracy: 0.01)
        XCTAssertEqual(back.size.width, box.size.width, accuracy: 0.01)
        XCTAssertEqual(back.size.height, box.size.height, accuracy: 0.01)
        XCTAssertEqual(overlay.shapeTabs, tabs)
        XCTAssertEqual(try held(session), line, "and nothing was drawn")
        XCTAssertNil(overlay.shapeTab(at: CGPoint(x: end.at.x + 150, y: end.at.y + 120)))
    }

    func testAPointDraggedPastThePagesFootStaysOnItsPage() async throws {
        let line = SnappedShape.line(CGPoint(x: 100, y: 700), CGPoint(x: 300, y: 760))
        let (session, controller, overlay) = try await openEditor(line)
        let end = overlay.shapeTabs[1]
        let origin = CGPoint(x: end.at.x - end.handle.point.x, y: end.at.y - end.handle.point.y)
        controller.beginReshape(end.handle, from: end.at)
        controller.trackReshape(to: CGPoint(x: end.at.x + 40, y: end.at.y + 260))
        XCTAssertEqual(overlay.shapeTabs[1].at.y, origin.y + 792, accuracy: 0.01, "during the drag its tab stays at the page's foot")
        step(session) { controller.endReshape(at: CGPoint(x: end.at.x + 40, y: end.at.y + 260)) }
        XCTAssertEqual(try held(session), .line(CGPoint(x: 100, y: 700), CGPoint(x: 340, y: 792)), "and the line ends there, on its own page")
        XCTAssertEqual(session.inkSelectionCount, 1)
        XCTAssertEqual(overlay.shapeTabs[1].at.y, origin.y + 792, accuracy: 0.01)
        XCTAssertEqual(session.document.undoManager.undoActionName, "Change Shape")
        XCTAssertTrue(session.document.loadedInk(session.document.pages[1].id)?.strokes.isEmpty ?? true, "nothing reached the next page")
    }

    func testARectangleKeepsTheKnobToTurnItAndALineHasNone() async throws {
        let rectangle = ShapeKind.rectangle.shape(from: CGPoint(x: 100, y: 200), to: CGPoint(x: 300, y: 300))
        let (session, controller, overlay) = try await openEditor(rectangle)
        let knob = try find(InkGrip.self, in: controller.view) { $0.handle == .knob }
        let corner = try find(InkGrip.self, in: controller.view) { $0.handle == .bottomRight }
        let bar = try find(InkGrip.self, in: controller.view) { $0.handle == .right }
        XCTAssertFalse(knob.isHidden, "a held rectangle keeps the knob")
        XCTAssertTrue(knob.isAccessibilityElement)
        XCTAssertTrue(corner.isHidden && bar.isHidden, "and not the box's other handles")
        XCTAssertEqual(overlay.shapeTabs.count, 4)

        step(session) { knob.accessibilityIncrement() }
        XCTAssertEqual(session.document.undoManager.undoActionName, "Rotate Ink")
        XCTAssertEqual(knob.accessibilityValue, "Turned 15° right")
        XCTAssertEqual(ShapeGeometry.kind(of: try held(session)), .rectangle, "turned, it is still a rectangle")
        XCTAssertEqual(overlay.shapeTabs.count, 4)
        guard case .polygon(let turned) = try held(session) else { return XCTFail() }
        XCTAssertEqual(atan2(turned[1].y - turned[0].y, turned[1].x - turned[0].x), .pi / 12, accuracy: 1e-6)
        XCTAssertEqual(session.inkSelectionCount, 1)
    }

    func testALineHasNoKnob() async throws {
        let (_, controller, overlay) = try await openEditor(.line(CGPoint(x: 100, y: 100), CGPoint(x: 300, y: 180)))
        XCTAssertTrue(try find(InkGrip.self, in: controller.view) { $0.handle == .knob }.isHidden, "a line is turned by its ends")
        XCTAssertEqual(overlay.shapeTabs.count, 2)
    }

    func testVoiceOverStepsATrianglesCorner() async throws {
        let triangle = SnappedShape.polygon([CGPoint(x: 200, y: 100), CGPoint(x: 300, y: 250), CGPoint(x: 100, y: 250)])
        let (session, controller, _) = try await openEditor(triangle)
        let top = try find(ShapeGrip.self, in: controller.view) { $0.accessibilityIdentifier == "page.shape.corner.0" }
        XCTAssertTrue(top.accessibilityTraits.contains(.adjustable))
        step(session) { top.accessibilityIncrement() }
        XCTAssertEqual(session.document.undoManager.undoActionName, "Change Shape")
        guard case .polygon(let corners) = try held(session) else { return XCTFail() }
        XCTAssertEqual(corners[0].y, 200 - 100 * ItemStep.growth, accuracy: 0.01, "a tenth further from the middle")
        XCTAssertEqual(corners[1], CGPoint(x: 300, y: 250))
        XCTAssertEqual(session.inkSelectionCount, 1)
    }
}
