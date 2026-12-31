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
    /// The editor on two pages, the first with a bookmark if it is given one.
    private func host(bookmark: String? = nil, textSize: DynamicTypeSize = .large) async throws -> (UIViewController, UIWindow) {
        let root = temporaryRoot(self), paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), schema = LibraryIndex.schema
        var pages = [paper.newPage(), paper.newPage()]
        pages[0].bookmark = bookmark
        var manifest = NotebookManifest(title: "Ribbon", defaults: paper, pages: pages)
        manifest.cover.cloth = .navy
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let editor = UIHostingController(rootView: EditorView(document: document) {}
            .environment(LibraryStore(root: root, context: container.mainContext)).environment(FlashcardLibrary(root: root)).environment(EditorWindow())
            .dynamicTypeSize(textSize))
        let window = try PagesOnScreen.window(self, editor, size: PagesOnScreen.portrait)
        addTeardownBlock { @MainActor in
            editor.dismiss(animated: false)
            window.rootViewController = nil
            _ = container
        }
        return (editor, window)
    }

    /// The bookmark was once drawn wider than its ribbon, which cut it off at both sides.
    func testTheBookmarkStaysInsideItsRibbonAtTheLargestTextSize() async throws {
        let (_, window) = try await host(bookmark: "Kept", textSize: .accessibility5)
        let size = window.bounds.size, width = Int(size.width), space = CGColorSpaceCreateDeviceRGB(), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let mustard = try XCTUnwrap(UIColor(Color.mustard).resolvedColor(with: window.traitCollection).cgColor.converted(to: space, intent: .defaultIntent, options: nil)?.components)
        var pixels = [UInt8](repeating: 0, count: width * Int(size.height) * 4), ribbon = CGRect.null
        func isMustard(_ x: Int, _ y: Int) -> Bool { (0..<3).allSatisfy { abs(CGFloat(pixels[(y * width + x) * 4 + $0]) / 255 - mustard[$0]) < 0.05 } }
        await waitUntil(10, every: 0.1) {
            let picture = UIGraphicsImageRenderer(size: size, format: format).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            guard let image = picture.cgImage else { return false }
            CGContext(data: &pixels, width: width, height: Int(size.height), bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image, in: CGRect(origin: .zero, size: size))
            ribbon = .null
            for y in 0..<250 { for x in 0..<width where isMustard(x, y) { ribbon = ribbon.union(CGRect(x: x, y: y, width: 1, height: 1)) } }
            return ribbon.width >= 26
        }
        XCTAssertEqual(ribbon.width, 28, accuracy: 2)
        for x in [Int(ribbon.minX) + 2, Int(ribbon.maxX) - 3] {
            XCTAssertNil((Int(ribbon.minY) + 1..<Int(ribbon.maxY) - 1).first { !isMustard(x, $0) }, "the bookmark reaches the ribbon's edge at \(x)")
        }
    }

    func testThePencilHeldOnTheRibbonOpensGoToPageAndLeavesNothingToTheButton() async throws {
        let (editor, window) = try await host()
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
