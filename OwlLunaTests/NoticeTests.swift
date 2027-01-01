import XCTest
import SwiftUI
@testable import OwlLuna

/// Every message is told, one that comes while another's notice closes included, and a notice is done with once its button is pressed.
@MainActor
final class NoticeTests: XCTestCase {
    @Observable
    fileprivate final class Errors {
        var first: String?
        var second: String?
        var renaming = false
        /// What the buttons of the notice on show close it with.
        @ObservationIgnored var close: PanelClose?
    }

    private let errors = Errors()
    private var window: UIWindow?

    private var card: UIViewController? { window?.rootViewController?.presentedViewController }

    private func show(_ view: some View) throws {
        let host = UIHostingController(rootView: view)
        window = try PagesOnScreen.window(self, host, size: PagesOnScreen.landscape)
        addTeardownBlock { @MainActor in host.dismiss(animated: false) }
    }

    /// The notice on show, once it is up and isn't `last`.
    private func notice(after last: UIViewController? = nil) async throws -> UIViewController {
        await waitUntil { self.card.map { $0 !== last && !$0.isBeingPresented && !$0.isBeingDismissed } == true }
        let card = try XCTUnwrap(card, "a notice is out")
        XCTAssertFalse(card === last, "and it is another one")
        return card
    }

    private func gone() async {
        await waitUntil { self.card == nil }
        await PagesOnScreen.pass(0.3)
        XCTAssertNil(card)
    }

    func testAMessageThatComesAsAnothersNoticeClosesIsTold() async throws {
        try show(ErrorsView(errors: errors))
        for pause in [0, 0.05, 0.15] {
            errors.first = "First"
            let first = try await notice()
            try first.pressEscape()
            if pause > 0 { await PagesOnScreen.pass(pause) }
            errors.first = "Second"
            let second = try await notice(after: first)
            XCTAssertEqual(errors.first, "Second", "\(pause) seconds after Escape")
            try second.pressEscape()
            await gone()
            XCTAssertNil(errors.first, "its own notice clears it")
        }
    }

    func testMessagesFromTwoPlacesAreEachTold() async throws {
        try show(ErrorsView(errors: errors))
        errors.first = "First"
        errors.second = "Second"
        let first = try await notice()
        try first.pressEscape()
        let second = try await notice(after: first)
        XCTAssertNil(errors.first)
        XCTAssertEqual(errors.second, "Second", "a notice clears only the message it told")
        try second.pressEscape()
        await gone()
        XCTAssertNil(errors.second)
    }

    /// OK on the first cleared both.
    func testTwoErrorsAboutFlashcardsAreEachTold() async throws {
        try OnScreen.read(self)
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter]), cards = FlashcardLibrary(root: document.package.root), id = document.id
        let tape = PageItem(content: .tape(TapeColor.allCases[0]), center: CGPoint(x: 300, y: 200), size: CGSize(width: 160, height: 40))
        document.updateItems(onPage: document.pages[0].id, actionName: EditorSession.addTextAction) { $0.append(tape) }
        try show(DeckSheet(session: EditorSession(document: document)).environment(cards))
        let screen = try XCTUnwrap(window)
        await waitUntil { OnScreen.things(in: screen)["deck.tape"] != nil }
        let package = document.package.url.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: package)
        addTeardownBlock { @MainActor in
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: package)
            await document.flush()
        }
        XCTAssertTrue(OnScreen.press("deck.tape", in: screen), "a picture of the page can't be written")
        let first = try await notice()
        cards.add([Flashcard(front: .init(text: "Q"), back: .init(text: "A"))], to: id)
        await cards.flush()
        XCTAssertNotNil(cards.lastError, "nor can a card")
        try first.pressEscape()
        let second = try await notice(after: first)
        XCTAssertNotNil(cards.lastError, "it is still to be told")
        try second.pressEscape()
        await gone()
        XCTAssertNil(cards.lastError)
    }

    func testAMessageTakenBackTakesItsNoticeWithItAndNotTheNext() async throws {
        try show(ErrorsView(errors: errors))
        errors.first = "First"
        let first = try await notice()
        errors.first = nil
        await PagesOnScreen.pass(0.05)
        errors.first = "Second"
        let second = try await notice(after: first)
        errors.first = nil
        await waitUntil { self.card !== second }
        await gone()
    }

    /// An error that came over an open card was never taken back, and no later one was told.
    func testANoticeThatTookAnotherCardsPlaceIsDoneWithOnceItsButtonIsPressed() async throws {
        try show(CardsView(errors: errors))
        errors.renaming = true
        _ = try await notice()
        for message in ["First", "Second"] {
            errors.first = message
            await waitUntil { self.errors.close != nil }
            var worked = false
            try XCTUnwrap(errors.close, "\(message) is told")(then: { worked = true })
            await waitUntil { self.errors.first == nil }
            XCTAssertTrue(worked, "the button does its work")
            XCTAssertNil(errors.first)
            XCTAssertNotNil(card, "the card it came over is back")
        }
        errors.renaming = false
        await gone()
    }

    /// The shelf and the editor both tell of flashcards that couldn't be saved.
    func testAMessageThatTwoNoticesTellIsDoneWithOnce() async throws {
        try show(TwiceView(errors: errors))
        errors.first = "First"
        _ = try await notice()
        try XCTUnwrap(errors.close)()
        await gone()
        XCTAssertNil(errors.first)
    }
}

private struct ErrorsView: View {
    @Bindable var errors: NoticeTests.Errors

    var body: some View { Color.white.notice("Something went wrong", message: $errors.first, $errors.second) }
}

private struct CardsView: View {
    @Bindable var errors: NoticeTests.Errors

    var body: some View {
        Color.white
            .notice("Rename", isPresented: $errors.renaming) { Text("Save") }
            .notice("Something went wrong", isPresented: Binding(isPresent: $errors.first)) { WayOut(errors: errors) }
    }
}

private struct TwiceView: View {
    @Bindable var errors: NoticeTests.Errors

    var body: some View {
        Color.white
            .notice("Something went wrong", isPresented: Binding(isPresent: $errors.first)) { WayOut(errors: errors) }
            .notice("Something went wrong", isPresented: Binding(isPresent: $errors.first)) { WayOut(errors: errors) }
    }
}

private struct WayOut: View {
    let errors: NoticeTests.Errors
    @Environment(\.panelClose) private var close

    var body: some View {
        Text("OK").onAppear { errors.close = close }.onDisappear { errors.close = nil }
    }
}

extension UIViewController {
    private final class Hand: UIView {
        override var canBecomeFirstResponder: Bool { true }
    }

    /// Presses Escape with the keys in this card: the system then takes it down itself.
    func pressEscape() throws {
        let hand = Hand()
        view.addSubview(hand)
        defer { hand.removeFromSuperview() }
        XCTAssertTrue(hand.becomeFirstResponder())
        let escape = try XCTUnwrap(keyCommands?.first { $0.input == UIKeyCommand.inputEscape }, "the card has a way out")
        XCTAssertTrue(UIApplication.shared.sendAction(try XCTUnwrap(escape.action), to: nil, from: escape, for: nil))
    }
}
