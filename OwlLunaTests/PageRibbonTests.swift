import SwiftData
import SwiftUI
import XCTest
@testable import OwlLuna

/// The Pencil's tip on the page ribbon, with the press of the ribbon's button under it.
private final class PencilTip: UITouch {
    final class Press: UITapGestureRecognizer {
        private(set) var hasLostTouch = false
        override var isEnabled: Bool { didSet { if !isEnabled { hasLostTouch = true } } }
    }

    let press = Press()
    private let place: CGPoint
    private let screen: UIView

    init(at place: CGPoint, on screen: UIView) {
        (self.place, self.screen) = (place, screen)
        super.init()
        screen.addGestureRecognizer(press)
    }

    override var view: UIView? { screen }
    override var type: UITouch.TouchType { .pencil }
    override var gestureRecognizers: [UIGestureRecognizer]? { [press] }
    override func location(in view: UIView?) -> CGPoint { view?.convert(place, from: nil) ?? place }
}

/// The page ribbon held with the Pencil, which UI tests don't have. `HeldMenuUITests` holds it with a finger and the pointer.
@MainActor
final class PageRibbonTests: XCTestCase {
    func testThePencilHeldOnTheRibbonOpensGoToPageAndLeavesNothingToTheButton() async throws {
        let root = temporaryRoot(self), paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), schema = LibraryIndex.schema
        let manifest = NotebookManifest(title: "Ribbon", defaults: paper, pages: [paper.newPage(), paper.newPage()])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let editor = UIHostingController(rootView: EditorView(document: document) {}
            .environment(LibraryStore(root: root, context: container.mainContext)).environment(FlashcardLibrary(root: root)).environment(EditorWindow()))
        let window = try PagesOnScreen.window(self, editor, size: PagesOnScreen.portrait)
        addTeardownBlock { @MainActor in
            editor.dismiss(animated: false)
            window.rootViewController = nil
            _ = container
        }
        // The tray's hold is for sliding it, and Undo's follows the finger.
        func holds(_ view: UIView) -> [HoldProbe.HoldView] { ((view as? HoldProbe.HoldView).map { [$0] } ?? []) + view.subviews.flatMap(holds) }
        func ribbon() -> HoldProbe.HoldView? { holds(window).first { !$0.draggable && $0.followed == nil } }
        await waitUntil { ribbon()?.bounds.isEmpty == false }
        let hold = try XCTUnwrap(ribbon(), "the ribbon hears itself held")
        let middle = hold.convert(CGPoint(x: hold.bounds.midX, y: hold.bounds.midY), to: nil)
        let tip = PencilTip(at: middle, on: try XCTUnwrap(window.hitTest(middle, with: nil)))
        XCTAssertTrue(hold.gestureRecognizer(tip.press, shouldReceive: tip), "and hears the Pencil land")
        XCTAssertNil(editor.presentedViewController)
        hold.hold(.began, at: middle)
        XCTAssertTrue(tip.press.hasLostTouch, "the button doesn't take the Pencil's lifting for a tap, which opened the navigator too")
        await waitUntil { editor.presentedViewController != nil }
        XCTAssertNotNil(editor.presentedViewController, "Go to Page is out")
    }
}
