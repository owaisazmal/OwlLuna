import XCTest
import UIKit.UIGestureRecognizerSubclass
@testable import OwlLuna

/// When a canvas may be given a drawing: a moment after a stroke lands if nothing touches it, and otherwise once the touches on it have lifted.
@MainActor
final class CanvasRestTests: XCTestCase {
    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// Waits until `done` and says how long after `start` that is.
    private func wait(since start: Date = .now, until done: () -> Bool) async -> TimeInterval {
        await waitUntil(every: 0.004, done)
        return Date.now.timeIntervalSince(start)
    }

    /// The recogniser a rest follows a view's touches with.
    private func watch(on view: UIView) throws -> UIGestureRecognizer {
        try XCTUnwrap(view.gestureRecognizers?.first { String(describing: type(of: $0)) == "TouchWatch" })
    }

    private func lands(_ touch: UITouch, on view: UIView) throws { try watch(on: view).touchesBegan([touch], with: UIEvent()) }
    private func lifts(_ touch: UITouch, off view: UIView) throws { try watch(on: view).touchesEnded([touch], with: UIEvent()) }

    func testWorkRunsAMomentAfterItIsAskedForWhenNothingTouches() async throws {
        let rest = CanvasRest(), view = UIView()
        rest.watch(view)
        var runs = 0
        XCTAssertFalse(rest.isWaiting)
        let asked = Date.now
        rest.whenAtRest { runs += 1 }
        XCTAssertEqual(runs, 0, "never in the pass that asks: a drawing given as a stroke lands blinks it")
        XCTAssertTrue(rest.isWaiting)
        let took = await wait(since: asked) { runs > 0 }
        XCTAssertEqual(runs, 1)
        XCTAssertGreaterThanOrEqual(took, CanvasRest.pause - 0.012)
        XCTAssertFalse(rest.isWaiting)
        await pause(CanvasRest.liftPause + 0.1)
        XCTAssertEqual(runs, 1, "and once only")
    }

    func testATouchPutsTheWorkOffUntilItHasLifted() async throws {
        let rest = CanvasRest(), view = UIView(), touch = UITouch()
        rest.watch(view)
        var runs = 0
        rest.whenAtRest { runs += 1 }
        try lands(touch, on: view)
        XCTAssertTrue(rest.isTouched)
        await pause(CanvasRest.pause * 4)
        XCTAssertEqual(runs, 0, "nothing is given to a canvas with a touch on it")
        XCTAssertTrue(rest.isWaiting)
        let lifted = Date.now
        try lifts(touch, off: view)
        XCTAssertFalse(rest.isTouched)
        XCTAssertEqual(runs, 0)
        let took = await wait(since: lifted) { runs > 0 }
        XCTAssertEqual(runs, 1)
        XCTAssertGreaterThanOrEqual(took, CanvasRest.liftPause - 0.012, "with no stroke landing for the lift, the longer wait")
    }

    func testATouchAlreadyDownWhenTheWorkIsAskedForHoldsIt() async throws {
        let rest = CanvasRest(), view = UIView(), touch = UITouch()
        rest.watch(view)
        try lands(touch, on: view)
        var runs = 0
        rest.whenAtRest { runs += 1 }
        await pause(CanvasRest.pause * 5)
        XCTAssertEqual(runs, 0, "the next stroke had begun before this one landed")
        try lifts(touch, off: view)
        _ = await wait { runs > 0 }
        XCTAssertEqual(runs, 1)
    }

    func testAskingAgainAsTheNextStrokeLandsTakesTheEarlierWorksPlace() async throws {
        let rest = CanvasRest(), view = UIView(), touch = UITouch()
        rest.watch(view)
        var first = 0, second = 0
        rest.whenAtRest { first += 1 }
        try lands(touch, on: view)
        try lifts(touch, off: view)
        rest.whenAtRest { second += 1 }
        _ = await wait { second > 0 }
        XCTAssertEqual(second, 1)
        await pause(CanvasRest.liftPause + 0.1)
        XCTAssertEqual(first, 0, "one piece of work waits at a time")
        XCTAssertEqual(second, 1)
    }

    func testATouchLandingAndLiftingInsideThePauseStillPutsTheWorkOff() async throws {
        let rest = CanvasRest(), view = UIView(), touch = UITouch()
        rest.watch(view)
        var runs = 0
        rest.whenAtRest { runs += 1 }
        try lands(touch, on: view)
        let lifted = Date.now
        try lifts(touch, off: view)
        let took = await wait(since: lifted) { runs > 0 }
        XCTAssertEqual(runs, 1)
        XCTAssertGreaterThanOrEqual(took, CanvasRest.liftPause - 0.012, "the pause that was running does not count for the touch that came after")
    }

    func testCancelForgetsTheWork() async throws {
        let rest = CanvasRest(), view = UIView()
        rest.watch(view)
        var runs = 0
        rest.whenAtRest { runs += 1 }
        rest.cancel()
        XCTAssertFalse(rest.isWaiting)
        await pause(CanvasRest.liftPause + 0.1)
        XCTAssertEqual(runs, 0)
        rest.whenAtRest { runs += 1 }
        _ = await wait { runs > 0 }
        XCTAssertEqual(runs, 1, "and work asked for afterwards runs")
    }

    func testTouchesOnEitherWatchedViewCountAndAViewIsWatchedOnce() async throws {
        let rest = CanvasRest(), over = UIView(), under = UIView(), a = UITouch(), b = UITouch()
        rest.watch(over)
        rest.watch(under)
        rest.watch(under)
        XCTAssertEqual(under.gestureRecognizers?.count, 1)
        var runs = 0
        rest.whenAtRest { runs += 1 }
        try lands(a, on: under)
        XCTAssertTrue(rest.isTouched, "a touch on the canvas under counts as one on the page")
        try lands(b, on: over)
        try lifts(a, off: under)
        XCTAssertTrue(rest.isTouched)
        await pause(CanvasRest.liftPause + 0.1)
        XCTAssertEqual(runs, 0)
        try lifts(b, off: over)
        XCTAssertFalse(rest.isTouched)
        _ = await wait { runs > 0 }
        XCTAssertEqual(runs, 1)
    }

    func testATouchThatCannotDrawDoesNotCountAndDoesNotHideTheNextOneThatCan() async throws {
        let rest = CanvasRest(), view = UIView(), palm = UITouch(), pencil = UITouch(), next = UITouch()
        rest.watch(view) { $0 !== palm }
        let watch = try watch(on: view)
        var runs = 0
        try lands(palm, on: view)
        XCTAssertFalse(rest.isTouched, "a palm resting with Pencil-only drawing holds nothing up")
        rest.whenAtRest { runs += 1 }
        _ = await wait { runs > 0 }
        XCTAssertEqual(runs, 1)

        try lands(pencil, on: view)
        XCTAssertTrue(rest.isTouched)
        try lifts(pencil, off: view)
        XCTAssertFalse(rest.isTouched)
        XCTAssertEqual(watch.state, .possible, "with the palm still down the watch has not given up, or it would not be told of the next stroke")
        try lands(next, on: view)
        XCTAssertTrue(rest.isTouched)
        try lifts(next, off: view)
        try lifts(palm, off: view)
        XCTAssertFalse(rest.isTouched)
    }

    func testATouchSequenceUIKitEndsIsOverToldOrNot() async throws {
        let rest = CanvasRest(), view = UIView()
        rest.watch(view)
        var runs = 0
        rest.whenAtRest { runs += 1 }
        try lands(UITouch(), on: view)
        XCTAssertTrue(rest.isTouched)
        try watch(on: view).reset()
        XCTAssertFalse(rest.isTouched, "a canvas taken off the screen in the middle of a touch is not left touched")
        _ = await wait { runs > 0 }
        XCTAssertEqual(runs, 1, "and the work that waited on that touch runs")
    }
}
