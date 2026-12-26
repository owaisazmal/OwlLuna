import XCTest
@testable import OwlLuna

/// When a highlight left by a pointer or a hovering Pencil is cleared, and from which screens.
@MainActor
final class HoverKeeperTests: XCTestCase {
    private let editor = UIViewController(), card = UIViewController(), sheet = UIViewController()

    /// A watch that has seen the pointer come and go over the editor alone.
    private func settledWatch() -> HoverWatch {
        let watch = HoverWatch()
        _ = watch.stale(in: [editor], leaving: false)
        _ = watch.stale(in: [editor], leaving: true)
        return watch
    }

    func testNothingIsClearedWhileTheSameScreenIsInFront() {
        let watch = settledWatch()
        XCTAssertEqual(watch.stale(in: [editor], leaving: false), [])
        XCTAssertEqual(watch.stale(in: [editor], leaving: true), [], "a Pencil that lands to write clears nothing")
    }

    func testACardClearsWhatItCoversOnceAndEverythingAsThePointerLeaves() {
        let watch = settledWatch()
        XCTAssertEqual(watch.stale(in: [editor, card], leaving: false), [editor], "the card's own controls keep their highlight")
        XCTAssertEqual(watch.stale(in: [editor, card], leaving: false), [])
        XCTAssertEqual(watch.stale(in: [editor, card], leaving: true), [editor, card])
        XCTAssertEqual(watch.stale(in: [editor, card], leaving: true), [])
    }

    func testThePointerLeavingUnderACardClearsAtOnce() {
        let watch = settledWatch()
        XCTAssertEqual(watch.stale(in: [editor, card], leaving: true), [editor, card])
    }

    func testAClosedCardLeavesTheControlUnderThePointerLit() {
        let watch = settledWatch()
        _ = watch.stale(in: [editor, card], leaving: false)
        XCTAssertEqual(watch.stale(in: [editor], leaving: false), [])
        XCTAssertEqual(watch.stale(in: [editor], leaving: true), [editor])
    }

    func testASheetInPlaceOfACardIsAChange() {
        let watch = settledWatch()
        _ = watch.stale(in: [editor, card], leaving: true)
        XCTAssertEqual(watch.stale(in: [editor, sheet], leaving: true), [editor, sheet])
    }

    func testClearingLeavesEveryInteractionAsItWas() {
        let outer = UIView(), inner = UIView(), on = UIPointerInteraction(), off = UIPointerInteraction()
        off.isEnabled = false
        outer.addInteraction(off)
        inner.addInteraction(on)
        outer.addSubview(inner)
        HoverKeeper.clear(outer)
        XCTAssertTrue(on.isEnabled)
        XCTAssertFalse(off.isEnabled, "one that was off stays off")
    }
}
