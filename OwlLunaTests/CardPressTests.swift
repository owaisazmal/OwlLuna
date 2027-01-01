import XCTest
import SwiftUI
@testable import OwlLuna

/// VoiceOver presses a button past its style. A menu's row did its work but left the menu open, and OK on an error did nothing at all.
@MainActor
final class CardPressTests: XCTestCase {
    @Observable
    fileprivate final class Work {
        var asks = false
        var error: String?
        var on = false
        var picked = 1
        @ObservationIgnored var done: [String] = []
        /// How many cards were up as each was done.
        @ObservationIgnored var cards: [Int] = []
        @ObservationIgnored var count: () -> Int = { 0 }

        func note(_ what: String) {
            done.append(what)
            cards.append(count())
        }
    }

    fileprivate struct Board: View {
        @Bindable var work: Work

        var body: some View {
            VStack {
                OwlLunaMenu(Text("Outer")) {
                    Button("Plain") { work.note("Plain") }
                    Button("Delete", role: .destructive) { work.note("Delete") }.accessibilityHint(Text("For good."))
                    Button("Greyed Out") { work.note("Greyed Out") }.disabled(true)
                    Toggle(isOn: Binding(get: { work.on }, set: { work.on = $0; work.note("Lined") })) { Text("Lined") }
                    OwlLunaPicker("Size", selection: Binding(get: { work.picked }, set: { work.picked = $0; work.note("Large") })) {
                        Text("Small").tag(1)
                        Text("Large").tag(2)
                    }
                    OwlLunaMenu(Text("Inner")) { Button("Within") { work.note("Within") } } label: { Label("Open Inner", systemImage: "star") }
                } label: { Text("Open Outer") }
                Button("Ask") { work.asks = true }
                    .notice("Delete this page?", isPresented: $work.asks, message: Text("You can undo this.")) {
                        Button("Cancel", role: .cancel) { work.note("Cancel") }
                        Button("Delete Page", role: .destructive) { work.note("Delete Page") }
                        Button("Keep") { work.note("Keep") }.disabled(true)
                    }
                Color.white.frame(height: 40).notice("Something went wrong", message: $work.error)
            }
        }
    }

    private var window: UIWindow!

    override func setUp() async throws {
        // SwiftUI makes what VoiceOver reads and presses only while something asks for it.
        typealias Read = @convention(c) () -> Int32
        typealias Switch = @convention(c) (Int32) -> Void
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        let read = unsafeBitCast(try XCTUnwrap(dlsym(library, "_AXSAutomationEnabled")), to: Read.self)
        let turn = unsafeBitCast(try XCTUnwrap(dlsym(library, "_AXSSetAutomationEnabled")), to: Switch.self), before = read()
        turn(1)
        addTeardownBlock { turn(before) }
    }

    func testAMenusRowClosesItAndThenDoesItsWork() async throws {
        for path in [["Open Outer", "Plain"], ["Open Outer", "Delete"], ["Open Outer", "Lined"], ["Open Outer", "Large"], ["Open Outer", "Open Inner", "Within"]] {
            let work = try await show(path.dropLast()), row = try XCTUnwrap(path.last)
            XCTAssertEqual(cards, path.count - 1)
            XCTAssertTrue(try XCTUnwrap(labelled(row), row).accessibilityActivate(), row)
            await waitUntil(5) { self.cards == 0 && !work.done.isEmpty }
            await PagesOnScreen.pass(0.3)
            XCTAssertEqual(cards, 0, "\(row): the menu has closed")
            XCTAssertEqual(work.done, [row], "once")
            XCTAssertEqual(work.cards, [0], "\(row): and after the menu")
            window.rootViewController = nil
        }
    }

    func testANoticesButtonClosesItAndThenDoesItsWork() async throws {
        for button in ["Cancel", "Delete Page"] {
            let work = try await show(["Ask"])
            XCTAssertTrue(try XCTUnwrap(labelled(button), button).accessibilityActivate(), button)
            await waitUntil(5) { self.cards == 0 && !work.asks }
            await PagesOnScreen.pass(0.3)
            XCTAssertEqual(cards, 0, button)
            XCTAssertFalse(work.asks, button)
            XCTAssertEqual(work.done, [button])
            window.rootViewController = nil
        }
    }

    func testOKTakesAnErrorAway() async throws {
        let work = try await show([])
        work.error = "The device is full."
        await waitUntil(5) { self.labelled("OK") != nil }
        await PagesOnScreen.pass(0.3)
        XCTAssertTrue(try XCTUnwrap(labelled("OK")).accessibilityActivate())
        await waitUntil(5) { work.error == nil && self.cards == 0 }
        XCTAssertNil(work.error)
        XCTAssertEqual(cards, 0)
    }

    func testOneGreyedOutDoesNothing() async throws {
        for path in [["Open Outer", "Greyed Out"], ["Ask", "Keep"]] {
            let work = try await show(path.dropLast()), row = try XCTUnwrap(path.last), element = try XCTUnwrap(labelled(row), row)
            XCTAssertTrue(element.accessibilityTraits.contains(.notEnabled), row)
            _ = element.accessibilityActivate()
            await PagesOnScreen.pass(0.6)
            XCTAssertEqual(work.done, [], row)
            XCTAssertEqual(cards, 1, "\(row): and the card stays")
            window.rootViewController = nil
        }
    }

    /// What is read out is what the button and its style say.
    func testARowIsStillReadAsItWas() async throws {
        _ = try await show(["Open Outer"])
        XCTAssertEqual(try XCTUnwrap(labelled("Delete")).accessibilityHint, "For good.")
        for row in ["Plain", "Delete", "Lined", "Open Inner"] { XCTAssertTrue(try XCTUnwrap(labelled(row), row).accessibilityTraits.contains(.button), row) }
        XCTAssertTrue(try XCTUnwrap(labelled("Small")).accessibilityTraits.contains(.selected))
        XCTAssertFalse(try XCTUnwrap(labelled("Large")).accessibilityTraits.contains(.selected))
    }

    // MARK: Helpers

    /// Shows the board and opens the cards one after another.
    private func show(_ path: [String]) async throws -> Work {
        let work = Work()
        work.count = { [weak self] in self?.cards ?? -1 }
        window = try PagesOnScreen.window(self, UIHostingController(rootView: Board(work: work)), size: PagesOnScreen.landscape)
        addTeardownBlock { @MainActor [window] in window?.rootViewController = nil }
        for (index, label) in path.enumerated() {
            await waitUntil(8) { self.labelled(label) != nil }
            await PagesOnScreen.pass(0.3)
            XCTAssertTrue(try XCTUnwrap(labelled(label), label).accessibilityActivate())
            await waitUntil(5) { self.cards == index + 1 }
            await PagesOnScreen.pass(0.4)
        }
        return work
    }

    private var cards: Int {
        var count = 0, top = window?.rootViewController
        while let next = top?.presentedViewController {
            top = next
            count += 1
        }
        return count
    }

    /// What VoiceOver reads as `label` in what is in front.
    private func labelled(_ label: String) -> NSObject? {
        var top = window.rootViewController
        while let next = top?.presentedViewController { top = next }
        func find(in thing: NSObject, depth: Int) -> NSObject? {
            guard depth < 60 else { return nil }
            if thing.accessibilityLabel == label, !(thing is UIView) { return thing }
            var inside = (thing.accessibilityElements ?? []).compactMap { $0 as? NSObject }
            if inside.isEmpty {
                let count = thing.accessibilityElementCount()
                if count != NSNotFound, count > 0 { inside = (0..<count).compactMap { thing.accessibilityElement(at: $0) as? NSObject } }
            }
            if let view = thing as? UIView { inside += view.subviews.filter { sub in !inside.contains { $0 === sub } } }
            for next in inside { if let found = find(in: next, depth: depth + 1) { return found } }
            return nil
        }
        return top.flatMap { find(in: $0.view, depth: 0) }
    }
}
