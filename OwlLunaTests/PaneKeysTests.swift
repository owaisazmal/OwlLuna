import XCTest
import SwiftUI
import SwiftData
@testable import OwlLuna

/// Of two notebooks side by side, the one last worked in has the keys, whichever of them a sheet, a card or a lock was over.
@MainActor
final class PaneKeysTests: XCTestCase {
    private let editors = EditorWindow()
    private let screen = UIViewController()
    private var documents: [NotebookDocument] = []
    private var sessions: [EditorSession] = []
    private var panes: [PageStackController] = []
    /// Kept past the test: a notebook that has closed is still being indexed.
    private var library: ModelContainer?
    private var cards: FlashcardLibrary?
    private var wentBack = false

    private func anchor(of pane: PageStackController) throws -> ResponderAnchor {
        try XCTUnwrap(pane.view.subviews.lazy.compactMap { $0 as? ResponderAnchor }.first)
    }

    /// Which of the two has the keys.
    private var holder: Int? { panes.firstIndex { (try? anchor(of: $0).isFirstResponder) == true } }

    private func openTwo() async throws {
        for index in 0...1 {
            let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter]), session = EditorSession(document: document)
            let pane = PageStackController(session: session, toolbox: Toolbox(defaults: nil)), editors = editors
            session.canvas = pane
            session.isActivePane = { editors.isActive(document.id) }
            // As the editor does once another notebook is the active one.
            session.onTouchDown = { [weak pane] in
                editors.touched(document.id)
                pane?.paneBecameActive()
            }
            screen.addChild(pane)
            screen.view.addSubview(pane.view)
            pane.view.frame = CGRect(x: CGFloat(index) * 600, y: 0, width: 594, height: 834)
            pane.didMove(toParent: screen)
            documents.append(document)
            sessions.append(session)
            panes.append(pane)
        }
        editors.beside = OpenNotebook(id: documents[1].id)
        try PagesOnScreen.window(self, screen, size: PagesOnScreen.landscape)
        await waitUntil { self.holder == 0 }
        XCTAssertEqual(holder, 0, "until one is touched, the first has the keys")
    }

    private func touch(_ index: Int) {
        sessions[index].onTouchDown?()
        XCTAssertEqual(holder, index, "the notebook touched has the keys")
    }

    private func addASticker(to index: Int) {
        sessions[index].addItem(.sticker(Sticker.noteYellow.rawValue), size: Sticker.noteYellow.defaultSize)
    }

    /// A field on the editor's screen that is being typed in, as Find's is.
    private func typeInAField(on view: UIView? = nil) -> UITextField {
        let field = UITextField(frame: CGRect(x: 40, y: 40, width: 200, height: 40))
        (view ?? screen.view).addSubview(field)
        XCTAssertTrue(field.becomeFirstResponder())
        return field
    }

    func testTheKeysStayWithTheNotebookWorkedInOnceSheetsAndLocksAreGone() async throws {
        try await openTwo()
        for worked in 0...1 {
            for covered in [[1 - worked], [worked], [0, 1], [1, 0]] {
                touch(worked)
                for index in covered { panes[index].setModalShowing(true) }
                // A lock takes the keys from the pages it covers.
                if covered.count == 2 { try anchor(of: panes[worked]).resignFirstResponder() }
                for index in covered { panes[index].setModalShowing(false) }
                XCTAssertEqual(holder, worked, "worked in \(worked), uncovered \(covered)")
            }
            XCTAssertFalse(try anchor(of: panes[1 - worked]).becomeFirstResponder(), "the other doesn't take them, as when the system hands them back")
        }
    }

    func testAFieldBeingTypedInKeepsTheKeys() async throws {
        try await openTwo()
        for worked in 0...1 {
            touch(worked)
            let field = typeInAField()
            for index in 0...1 {
                panes[index].setModalShowing(true)
                panes[index].setModalShowing(false)
                panes[index].reclaimKeys()
                XCTAssertTrue(field.isFirstResponder, "worked in \(worked), a sheet of \(index) gone")
            }
            touch(1 - worked)
            field.removeFromSuperview()
        }
    }

    /// With nobody holding the keys the system gives them to a notebook of its own choosing.
    func testTheKeysFindsFieldHadGoToTheNotebookWorkedIn() async throws {
        try await openTwo()
        for worked in 0...1 {
            for searched in 0...1 {
                sessions[searched].enter(.finding)
                touch(worked)
                let field = typeInAField()
                sessions[searched].enter(.writing)
                XCTAssertEqual(holder, worked, "worked in \(worked), Find closed in \(searched)")
                field.removeFromSuperview()
            }
            // Both are searched: the one beside goes on.
            sessions[1 - worked].enter(.finding)
            sessions[worked].enter(.finding)
            let field = typeInAField()
            sessions[1 - worked].enter(.writing)
            XCTAssertTrue(field.isFirstResponder)
            sessions[worked].enter(.writing)
            XCTAssertEqual(holder, worked)
            field.removeFromSuperview()
        }
    }

    /// From the bar, with no touch on the pages.
    func testAddingToANotebookOrBeginningAModeInItIsWorkingInIt() async throws {
        try await openTwo()
        for worked in 0...1 {
            let other = 1 - worked
            touch(worked)
            panes[other].setModalShowing(true)
            addASticker(to: other)
            panes[other].setModalShowing(false)
            XCTAssertEqual(holder, other, "the sticker added is moved and deleted with the keys")
            for mode in [EditorMode.presenting, .finding, .selecting, .focus] {
                touch(worked)
                sessions[other].enter(mode)
                XCTAssertEqual(holder, other, "\(mode)")
                sessions[other].enter(.writing)
                XCTAssertEqual(holder, other, "\(mode) ended")
            }
        }
    }

    func testTypingInABoxIsWorkingInItsNotebook() async throws {
        try await openTwo()
        for worked in 0...1 {
            let other = 1 - worked
            touch(worked)
            // From the bar, with no touch on the pages.
            sessions[other].addText()
            XCTAssertEqual(editors.active, documents[other].id)
            panes[worked].setModalShowing(true)
            panes[worked].setModalShowing(false)
            XCTAssertTrue(sessions[other].isEditingText, "a sheet of the notebook beside it doesn't end the typing")
            addASticker(to: worked)
            XCTAssertTrue(sessions[other].isEditingText, "nor does a picture that was a while on its way there")
            touch(worked)
            XCTAssertFalse(sessions[other].isEditingText, "touching the other notebook does")

            sessions[other].addText()
            NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: nil)
            XCTAssertFalse(sessions[other].isEditingText)
            XCTAssertEqual(holder, other, "typing done, the keys are with the notebook typed in")
        }
    }

    func testTheNotebookLeftTakesTheKeysWhenTheOneBesideItCloses() async throws { try await closeTheSecond(workedIn: 1) }

    func testTheNotebookLeftTakesTheKeysOfAFieldThatCloses() async throws { try await closeTheSecond(workedIn: 1, typing: true) }

    func testTheNotebookWorkedInTakesTheKeysOfAFieldThatCloses() async throws { try await closeTheSecond(workedIn: 0, typing: true) }

    /// With `typing`, a field in the second has the keys as it closes, as when it is closed from the first's title with its Find open.
    private func closeTheSecond(workedIn worked: Int, typing: Bool = false) async throws {
        try await hostTwo(workedIn: worked)
        if typing { _ = typeInAField(on: self.panes[1].view) }
        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: documents[1].id)
        await waitUntil { self.holder == 0 }
        XCTAssertNil(editors.beside, "the second has closed")
        XCTAssertEqual(holder, 0)
    }

    /// What a key did behind a sheet or a card of the other notebook's would go unseen.
    func testNoKeyReachesTheNotebookBesideTheOneWithASheet() async throws {
        let lock = NotebookLock.shared, usual = lock.authenticator
        addTeardownBlock { @MainActor in lock.authenticator = usual }
        lock.authenticator = ScriptedAuthenticator(passes: 0)
        // The tabs have keys of their own.
        editors.show(OpenNotebook(id: UUID()))
        try await hostTwo(workedIn: 1)
        let card = { (index: Int) in { (open: Bool) in self.documents[index].recorder?.errorMessage = open ? "The microphone is in use." : nil } }
        for (worked, cover) in [(1, card(0)), (0, card(1)), (1, { self.editors.pickingTab = $0 })] {
            let document = documents[worked], pane = panes[worked], other = 1 - worked
            let scroll = try XCTUnwrap(pane.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first)
            let pages = document.pages.count, top = scroll.contentOffset
            editors.touched(document.id)
            document.setBookmark("Kept", forPage: document.pages[0].id)
            await waitUntil { self.holder == worked && self.takes("z", .command) }

            cover(true)
            await waitUntil { pane.keyCommands?.isEmpty == true && !self.takes("z", .command) }
            XCTAssertFalse(press(UIKeyCommand.inputDownArrow), "worked in \(worked)")
            XCTAssertFalse(press("z", .command))
            UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil)
            XCTAssertFalse(press("n", .command))
            XCTAssertFalse(press("]", [.command, .shift]))
            XCTAssertTrue(press("w", .command), "left to iPadOS, it closes the window")
            // A notebook that closes saves first.
            await PagesOnScreen.pass(0.3)

            cover(false)
            await waitUntil { self.holder == worked && self.takes("z", .command) }
            // SwiftUI skips a fourth change between two drawn frames, so let one be drawn after each.
            await PagesOnScreen.pass(0.1)
            XCTAssertEqual(holder, worked)
            XCTAssertEqual(scroll.contentOffset, top)
            XCTAssertEqual(document.pages.map(\.bookmark), ["Kept"] + Array(repeating: nil, count: pages - 1), "nothing undone, no page added")
            XCTAssertEqual(editors.selected, documents[0].id)
            XCTAssertEqual(editors.beside?.id, documents[1].id)

            // The other's lock covers only the other.
            documents[other].updateLibraryState { $0.isLocked = true }
            await waitUntil { self.panes[other].keyCommands?.isEmpty == true }
            await PagesOnScreen.pass(0.1)
            XCTAssertTrue(press("z", .command))
            XCTAssertNil(document.pages[0].bookmark, "with nothing over it, the key is the notebook's again")
            documents[other].updateLibraryState { $0.isLocked = false }
            await waitUntil { self.panes[other].keyCommands?.isEmpty == false }
            await PagesOnScreen.pass(0.1)
        }
    }

    /// The box keeps its caret under the sheet, so the system's own Undo, Select All and Cut would still go to it.
    func testNoKeyChangesATextBoxBehindTheOtherNotebooksSheet() async throws {
        try await hostTwo(workedIn: 1)
        let document = documents[1], pane = panes[1], page = document.pages[0].id
        let note = PageItem(content: .text(TextBox(string: "Kept")), center: CGPoint(x: 300, y: 200), size: CGSize(width: 160, height: 40))
        document.updateItems(onPage: page, actionName: "Add Text") { $0.append(note) }
        pane.select(ItemSelection(pageID: page, itemID: note.id))
        pane.editText()
        let words = try XCTUnwrap(pane.view.firstView(UITextView.self))
        words.insertText("!")

        documents[0].recorder?.errorMessage = "The microphone is in use."
        await waitUntil { pane.keyCommands?.isEmpty == true }
        for action in [Selector(("undo:")), #selector(UIResponder.selectAll(_:)), #selector(UIResponder.cut(_:))] {
            UIApplication.shared.sendAction(action, to: nil, from: nil, for: nil)
        }
        XCTAssertEqual(words.text, "Kept!")

        documents[0].recorder?.errorMessage = nil
        await waitUntil { pane.keyCommands?.isEmpty == false }
        XCTAssertTrue(words.isFirstResponder, "it goes on being typed in")
        UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil)
        XCTAssertEqual(words.text, "Kept")
    }

    func testNoKeyChangesFindsWordBehindTheOtherNotebooksSheet() async throws {
        let field = try await findBehindACard()
        for action in [Selector(("undo:")), #selector(UIResponder.selectAll(_:)), #selector(UIResponder.cut(_:))] {
            UIApplication.shared.sendAction(action, to: nil, from: nil, for: nil)
        }
        XCTAssertEqual(field.text, "cells")

        documents[0].recorder?.errorMessage = nil
        await waitUntil { field.isFirstResponder }
        XCTAssertTrue(field.isFirstResponder, "it goes on being typed in")
        field.insertText("!")
        XCTAssertEqual(field.text, "cells!")
    }

    /// Behind a card of its own notebook's, and behind a sheet: the list of notebooks for a tab.
    func testNoKeyChangesFindsWordBehindItsOwnNotebooksSheet() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        let window = try XCTUnwrap(panes[0].view.window), field = try await find(in: window)
        field.insertText("cells")
        let caret = try XCTUnwrap(field.position(from: field.beginningOfDocument, offset: 2))
        let card = { (open: Bool) in self.documents[0].recorder?.errorMessage = open ? "The microphone is in use." : nil }
        for cover in [card, { self.editors.pickingTab = $0 }] {
            field.selectedTextRange = field.textRange(from: caret, to: caret)
            cover(true)
            await waitUntil { window.rootViewController?.presentedViewController?.isBeingPresented == false }
            XCTAssertNotNil(window.rootViewController?.presentedViewController)
            for action in [Selector(("undo:")), #selector(UIResponder.selectAll(_:)), #selector(UIResponder.cut(_:))] {
                UIApplication.shared.sendAction(action, to: nil, from: nil, for: nil)
            }
            XCTAssertEqual(field.text, "cells")

            cover(false)
            await waitUntil { window.rootViewController?.presentedViewController == nil && field.isFirstResponder }
            XCTAssertTrue(field.isFirstResponder, "it goes on being typed in")
            field.insertText("!")
            XCTAssertEqual(field.text, "ce!lls", "where the caret was")
            field.deleteBackward()
        }
    }

    /// Behind the same two, the words of a text box being typed in. Leaving the app under one keeps them.
    func testNoKeyChangesATextBoxBehindItsOwnNotebooksSheet() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        let window = try XCTUnwrap(panes[0].view.window), words = try typeInABox(of: 0)
        let card = { (open: Bool) in self.documents[0].recorder?.errorMessage = open ? "The microphone is in use." : nil }
        for cover in [card, { self.editors.pickingTab = $0 }] {
            words.selectedRange = NSRange(location: 2, length: 0)
            cover(true)
            await waitUntil { window.rootViewController?.presentedViewController?.isBeingPresented == false }
            XCTAssertNotNil(window.rootViewController?.presentedViewController)
            undoSelectAllAndCut()
            XCTAssertEqual(words.text, "cells")

            cover(false)
            await waitUntil { window.rootViewController?.presentedViewController == nil && words.isFirstResponder }
            XCTAssertTrue(words.isFirstResponder, "it goes on being typed in")
            words.insertText("!")
            XCTAssertEqual(words.text, "ce!lls", "where the caret was")
            UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil)
            XCTAssertEqual(words.text, "cells", "and Undo is the box's again")
        }

        words.insertText("!")
        card(true)
        await waitUntil { window.rootViewController?.presentedViewController?.isBeingPresented == false }
        XCTAssertEqual(boxes(of: 0), ["cell"], "what is typed goes to the page once the box is put down")
        NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: nil)
        XCTAssertEqual(boxes(of: 0), ["ce!lls"])
        card(false)
        await waitUntil { self.holder == 0 }
        XCTAssertEqual(holder, 0, "the keys are the page's")
    }

    /// Go to Page has a field of its own, which has the keys while its card is out.
    func testTypingGoesOnAfterACardWithAFieldUnlessItWentToAnotherPage() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        let window = try XCTUnwrap(panes[0].view.window), document = documents[0]
        document.insertPages([PagesOnScreen.letter], at: 1)
        let words = try typeInABox(of: 0)
        words.selectedRange = NSRange(location: 2, length: 0)
        let number = try await goToPage(in: window)
        number.insertText("2")
        XCTAssertEqual(number.text, "2")
        XCTAssertTrue(press(UIKeyCommand.inputEscape), "the card's own key")
        await waitUntil { window.rootViewController?.presentedViewController == nil && words.isFirstResponder }
        XCTAssertTrue(words.isFirstResponder, "it goes on being typed in")
        words.insertText("!")
        XCTAssertEqual(words.text, "ce!lls", "where the caret was")
        XCTAssertEqual(document.manifest.library.currentPage, 0)

        let next = try await goToPage(in: window)
        next.insertText("2")
        next.sendActions(for: .editingDidEndOnExit)
        await waitUntil { window.rootViewController?.presentedViewController == nil && self.holder == 0 }
        XCTAssertEqual(holder, 0, "the box doesn't call the reader back")
        XCTAssertEqual(document.manifest.library.currentPage, 1)
        XCTAssertEqual(boxes(of: 0), ["ce!lls"], "and what was typed in it is kept")
    }

    /// As with Find, below.
    func testATextBoxLeavesTheKeysToTheNotebookWorkedInFromItsSheet() async throws {
        try await hostTwo(workedIn: 1)
        let window = try XCTUnwrap(panes[1].view.window)
        _ = try typeInABox(of: 1)
        await card(true, over: window)
        editors.touched(documents[0].id)
        await card(false, over: window)
        await waitUntil { self.holder == 0 }
        XCTAssertEqual(holder, 0)
        XCTAssertNil(panes[1].view.firstView(UITextView.self))
        XCTAssertEqual(boxes(of: 1), ["cells"], "what was typed is kept")
    }

    /// The screen round the editor shows it, over both notebooks of the window.
    func testNoKeyReachesTheNotebooksBehindTheNoticeOfACloseThatCouldntSave() async throws {
        // The tabs have keys of their own.
        editors.show(OpenNotebook(id: UUID()))
        try await hostTwo(workedIn: 1)
        let window = try XCTUnwrap(panes[1].view.window)
        documents[0].setBookmark("Kept", forPage: documents[0].pages[0].id)
        try await closeUnsaved(1, over: window)
        for worked in [1, 0] {
            editors.touched(documents[worked].id)
            await waitUntil { self.panes.allSatisfy { $0.keyCommands?.isEmpty == true } && !self.takes("z", .command) }
            XCTAssertFalse(press(UIKeyCommand.inputDownArrow), "worked in \(worked)")
            for key in ["z", "f", "n"] { XCTAssertFalse(press(key, .command), "\(key), worked in \(worked)") }
            XCTAssertFalse(press("]", [.command, .shift]))
            XCTAssertTrue(press("w", .command), "left to iPadOS, it closes the window")
            undoSelectAllAndCut()
            await PagesOnScreen.pass(0.3)
            XCTAssertEqual(documents.map { $0.pages.map(\.bookmark) }, [["Kept"], ["Kept"]], "nothing undone, no page added")
            XCTAssertEqual(editors.selected, documents[0].id)
            XCTAssertEqual(editors.beside?.id, documents[1].id)
        }

        editors.touched(documents[1].id)
        try window.rootViewController?.presentedViewController?.pressEscape()
        await waitUntil { self.holder == 1 && self.takes("z", .command) }
        XCTAssertEqual(holder, 1, "Keep Editing gives the keys back")
        XCTAssertTrue(press("z", .command))
        XCTAssertNil(documents[1].pages[0].bookmark)
    }

    /// Close Anyway takes the notebook with its notice.
    func testTheNotebookLeftTakesTheKeysWhenOneThatCouldntSaveGoes() async throws {
        try await hostTwo(workedIn: 1)
        documents[0].setBookmark("Kept", forPage: documents[0].pages[0].id)
        try await closeUnsaved(1, over: try XCTUnwrap(panes[1].view.window))
        editors.beside = nil
        await waitUntil { self.holder == 0 && self.takes("z", .command) }
        XCTAssertEqual(holder, 0)
        XCTAssertTrue(press("z", .command))
        XCTAssertNil(documents[0].pages[0].bookmark)
    }

    func testNoKeyChangesFindsWordBehindTheNoticeOfACloseThatCouldntSave() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        let window = try XCTUnwrap(panes[0].view.window), field = try await find(in: window)
        field.insertText("cells")
        try await closeUnsaved(0, over: window)
        undoSelectAllAndCut()
        XCTAssertEqual(field.text, "cells")

        try window.rootViewController?.presentedViewController?.pressEscape()
        await waitUntil { field.isFirstResponder }
        XCTAssertTrue(field.isFirstResponder, "it goes on being typed in")
        field.insertText("!")
        XCTAssertEqual(field.text, "cells!")
    }

    /// The Card for a PDF from another app is the window's, as are the notices about what came in and about a note that couldn't be created.
    func testNoKeyReachesTheNotebooksBehindTheWindowsOwnCard() async throws {
        let desk = IncomingPDFDesk(), run = PDFImportRun()
        editors.isUnderCard = { desk.isAsking || run.isAsking }
        try await hostTwo(workedIn: 1)
        documents[1].setBookmark("Kept", forPage: documents[1].pages[0].id)
        await waitUntil { self.takes("z", .command) }
        let missed = { run.add([URL(filePath: "/Notes.pdf")]) { _, _, _ in throw ImportError.invalidPDF } }
        let covers: [(comes: () -> Void, goes: (() -> Void)?)] = [
            ({ desk.showsCard = true }, { desk.showsCard = false }),
            ({ self.editors.quickNoteError = "The device is full." }, { self.editors.quickNoteError = nil }),
            (missed, nil),
        ]
        for cover in covers {
            cover.comes()
            await waitUntil { self.panes.allSatisfy { $0.keyCommands?.isEmpty == true } && !self.takes("z", .command) }
            XCTAssertFalse(press("z", .command))
            undoSelectAllAndCut()
            XCTAssertTrue(press("w", .command), "left to iPadOS, it closes the window")
            await PagesOnScreen.pass(0.3)
            XCTAssertEqual(documents[1].pages[0].bookmark, "Kept")
            XCTAssertEqual(editors.beside?.id, documents[1].id)
            guard let goes = cover.goes else { continue }
            goes()
            await waitUntil { self.holder == 1 && self.takes("z", .command) }
            XCTAssertEqual(holder, 1, "the keys come back")
        }
    }

    /// OK on the first cleared them all.
    func testErrorsFromTwoPlacesAreEachTold() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        let window = try XCTUnwrap(panes[0].view.window), recorder = try XCTUnwrap(documents[0].recorder), cards = try XCTUnwrap(cards)
        recorder.errorMessage = "The microphone is in use."
        await waitUntil { window.rootViewController?.presentedViewController?.isBeingPresented == false }
        let first = try XCTUnwrap(window.rootViewController?.presentedViewController)
        try refuseWrites(to: documents[0])
        cards.add([Flashcard(front: .init(text: "Q"), back: .init(text: "A"))], to: documents[0].id)
        await cards.flush()
        XCTAssertNotNil(cards.lastError)

        try first.pressEscape()
        await waitUntil { window.rootViewController?.presentedViewController.map { $0 !== first && !$0.isBeingPresented } == true }
        XCTAssertNil(recorder.errorMessage)
        XCTAssertNotNil(cards.lastError, "the other is still to be told")
        XCTAssertEqual(panes[0].keyCommands, [], "and its card has the keys")
        try window.rootViewController?.presentedViewController?.pressEscape()
        await waitUntil { window.rootViewController?.presentedViewController == nil && self.holder == 0 }
        XCTAssertNil(cards.lastError)
        XCTAssertEqual(holder, 0)
    }

    /// Something added to a notebook from its own sheet makes it the one worked in.
    func testFindLeavesTheKeysToTheNotebookWorkedInFromItsSheet() async throws {
        let field = try await findBehindACard()
        editors.touched(documents[0].id)
        documents[0].recorder?.errorMessage = nil
        await waitUntil { self.holder == 0 }
        await PagesOnScreen.pass(0.5)
        XCTAssertEqual(holder, 0)
        XCTAssertEqual(field.text, "cells")
    }

    /// The notebook behind the card has no say over the other's field.
    func testACardLeavesItsOwnNotebooksFindBeingTypedIn() async throws {
        try await hostTwo(workedIn: 0)
        let window = try XCTUnwrap(panes[0].view.window), field = try await find(in: window)
        await card(true, over: window)
        await card(false, over: window)
        await waitUntil { field.isFirstResponder }
        XCTAssertTrue(field.isFirstResponder)
    }

    /// Find's field in the second notebook, being typed in when a card of the first comes up.
    private func findBehindACard() async throws -> UITextField {
        try await hostTwo(workedIn: 1)
        let window = try XCTUnwrap(panes[1].view.window), field = try await find(in: window)
        field.insertText("cells")
        await card(true, over: window)
        XCTAssertNotNil(window.rootViewController?.presentedViewController)
        return field
    }

    /// The system's own keys, which go to whatever is being typed in, and else to the notebook's undo.
    private func undoSelectAllAndCut() {
        for action in [Selector(("undo:")), #selector(UIResponder.selectAll(_:)), #selector(UIResponder.cut(_:))] {
            UIApplication.shared.sendAction(action, to: nil, from: nil, for: nil)
        }
    }

    /// A text box on a notebook's first page with "cell" in it, being typed in: an "s" so far.
    private func typeInABox(of index: Int) throws -> UITextView {
        let document = documents[index], pane = panes[index], page = document.pages[0].id
        let note = PageItem(content: .text(TextBox(string: "cell")), center: CGPoint(x: 300, y: 200), size: CGSize(width: 160, height: 40))
        document.updateItems(onPage: page, actionName: "Add Text") { $0.append(note) }
        pane.select(ItemSelection(pageID: page, itemID: note.id))
        pane.editText()
        let words = try XCTUnwrap(pane.view.firstView(UITextView.self))
        // iOS ends the typing if the simulator's own keyboard stops, as it can on a slow machine.
        words.inputView = UIView()
        words.reloadInputViews()
        words.insertText("s")
        return words
    }

    /// The words of the text boxes on a notebook's first page.
    private func boxes(of index: Int) -> [String?] { documents[index].pages[0].items.map { $0.text?.string } }

    /// Opens Go to Page as a hold on the ribbon does, for its field.
    private func goToPage(in window: UIWindow) async throws -> UITextField {
        func holds(_ view: UIView) -> [HoldProbe.HoldView] { ((view as? HoldProbe.HoldView).map { [$0] } ?? []) + view.subviews.flatMap(holds) }
        try XCTUnwrap(holds(window).first { !$0.draggable && $0.followed == nil }, "the ribbon").hold(.began, at: .zero)
        await waitUntil { window.keyHolder is UITextField }
        return try XCTUnwrap(window.keyHolder as? UITextField, "its field has the keys")
    }

    private func refuseWrites(to document: NotebookDocument) throws {
        let package = document.package.url.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: package)
        addTeardownBlock { @MainActor in
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: package)
            // Saved, it isn't tried again in the tests that follow.
            await document.flush()
        }
    }

    /// Closes the notebook worked in with a change that can't be saved, for the notice that says so.
    private func closeUnsaved(_ index: Int, over window: UIWindow) async throws {
        let document = documents[index]
        try refuseWrites(to: document)
        document.setBookmark("Kept", forPage: document.pages[0].id)
        XCTAssertTrue(press("w", .command))
        await waitUntil { window.rootViewController?.presentedViewController?.isBeingPresented == false }
        XCTAssertNotNil(window.rootViewController?.presentedViewController, "the notice is out")
    }

    /// Opens Find in the notebook worked in.
    private func find(in window: UIWindow) async throws -> UITextField {
        press("f", .command)
        await waitUntil { window.keyHolder is UITextField }
        return try XCTUnwrap(window.keyHolder as? UITextField, "Find's field is being typed in")
    }

    /// Brings out a card of the first notebook, or puts it away.
    private func card(_ isOut: Bool, over window: UIWindow) async {
        documents[0].recorder?.errorMessage = isOut ? "The microphone is in use." : nil
        await waitUntil { isOut ? window.rootViewController?.presentedViewController?.isBeingPresented == false : window.rootViewController?.presentedViewController == nil }
    }

    /// Focus Mode ends with Escape, but not in the notebook behind the sheet: the key is the sheet's.
    func testEscapeIsLeftToTheOtherNotebooksSheet() async throws {
        try await hostTwo(workedIn: 1)
        press("f", [.command, .control])
        for open in [false, true, false] {
            documents[0].recorder?.errorMessage = open ? "The microphone is in use." : nil
            await waitUntil { self.takes(UIKeyCommand.inputEscape) != open }
            XCTAssertNotEqual(takes(UIKeyCommand.inputEscape), open)
        }
    }

    /// iPadOS asks for all the keys at the first one pressed. After that SwiftUI can lose one that goes from button to button.
    func testCommandWClosesTheTabOnShowWhateverWasPressedBeforeItOpened() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        XCTAssertTrue(takes("n", .command))
        try await openASecondTab()
        guard takes("w", .command) else { return XCTFail("left to iPadOS, it closes the window") }

        editors.pickingTab = true
        await PagesOnScreen.pass(0.5)
        XCTAssertTrue(press("w", .command))
        await PagesOnScreen.pass(0.5)
        XCTAssertEqual(editors.tabs.count, 2, "nothing closes under the list of notebooks for a tab")
        editors.pickingTab = false
        await waitUntil { self.holder == 0 && self.takes("]", [.command, .shift]) }

        press("w", .command)
        await waitUntil { self.editors.tabs.count == 1 }
        XCTAssertEqual(editors.selected, documents[0].id)
        XCTAssertFalse(wentBack)

        try await showing(0)
        press("w", .command)
        await waitUntil { self.wentBack }
        XCTAssertTrue(wentBack, "a notebook on its own goes back to the library")
    }

    /// Find, Focus Mode and Present put the bars away, and their buttons with them.
    func testCommandWWorksWithTheBarsPutAway() async throws {
        try await hostTwo(workedIn: 0, beside: false)
        try await openASecondTab()
        for (key, flags) in [("f", .command), ("\r", [.command, .alternate]), ("f", [.command, .control])] as [(String, UIKeyModifierFlags)] {
            press(key, flags)
            await waitUntil { self.takes(UIKeyCommand.inputEscape) }
            guard takes("w", .command) else { return XCTFail("left to iPadOS, it closes the window") }
        }
        press("w", .command)
        await waitUntil { self.editors.tabs.count == 1 }
        XCTAssertEqual(editors.selected, documents[0].id)

        try await showing(0)
        press("f", [.command, .control])
        await waitUntil { self.takes(UIKeyCommand.inputEscape) }
        press("w", .command)
        await waitUntil { self.wentBack }
        XCTAssertTrue(wentBack, "Focus Mode ends with its notebook")
    }

    func testCommandWClosesTheNotebookWorkedInOfTwo() async throws {
        editors.show(OpenNotebook(id: UUID()))
        try await hostTwo(workedIn: 1)
        press("w", .command)
        await waitUntil { self.editors.beside == nil }
        XCTAssertNil(editors.beside)
        XCTAssertEqual(editors.selected, documents[0].id, "the tabs are the other pane's")
        XCTAssertFalse(wentBack)
    }

    /// The command for a key that the system comes to first, from the notebook that has the keys up to its window.
    private func command(_ input: String, _ flags: UIKeyModifierFlags) -> UIKeyCommand? {
        var next: UIResponder? = panes[0].view.window?.keyHolder
        while let responder = next, !(responder is UIApplication) {
            if let command = responder.keyCommands?.first(where: { $0.input == input && $0.modifierFlags == flags }) { return command }
            next = responder.next
        }
        return nil
    }

    private func takes(_ input: String, _ flags: UIKeyModifierFlags = []) -> Bool { command(input, flags) != nil }

    /// Whether something in the window took the key.
    @discardableResult
    private func press(_ input: String, _ flags: UIKeyModifierFlags = []) -> Bool {
        guard let command = command(input, flags), let action = command.action else { return false }
        return UIApplication.shared.sendAction(action, to: nil, from: command, for: nil)
    }

    private func openASecondTab() async throws {
        editors.show(OpenNotebook(id: documents[1].id))
        try await showing(1)
    }

    /// Waits for the only notebook on the screen to have the keys.
    private func showing(_ index: Int) async throws {
        await waitUntil { (self.documents[index].inkObserver as? PageStackController)?.view.window != nil }
        panes = [try XCTUnwrap(documents[index].inkObserver as? PageStackController)]
        await waitUntil { self.holder == 0 && self.takes("n", .command) }
        XCTAssertEqual(holder, 0)
    }

    /// The window's whole editor, bars, sheets and all. Without `beside`, the second notebook is still to be opened.
    private func hostTwo(workedIn worked: Int, beside: Bool = true) async throws {
        let root = temporaryRoot(self), schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        library = container
        let store = LibraryStore(root: root, context: container.mainContext), registry = DocumentRegistry.shared, cards = FlashcardLibrary(root: root)
        self.cards = cards
        for title in ["First", "Second"] {
            let manifest = NotebookManifest(title: title, defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), pages: [PagesOnScreen.letter])
            try await NotebookPackage(root: root, id: manifest.id).create(manifest)
            let document = try await NotebookDocument.open(manifest.id, root: root)
            registry.register(document, scene: "a")
            addTeardownBlock { @MainActor in registry.unregister(document.id, document: document) }
            documents.append(document)
        }
        editors.show(OpenNotebook(id: documents[0].id))
        if beside { editors.beside = OpenNotebook(id: documents[1].id) }
        editors.active = documents[worked].id
        let panes = UIHostingController(rootView: EditorPanes(primary: OpenNotebook(id: documents[0].id), sceneID: "a") { self.wentBack = true }
            .libraryNotices(editors, IncomingPDFDesk(), active: true)
            .environment(store).environment(cards).environment(WritingActivity(root: root)).environment(editors).modelContainer(container))
        let window = try PagesOnScreen.window(self, panes, size: PagesOnScreen.landscape)
        addTeardownBlock { @MainActor in window.rootViewController = nil }
        let shown = documents.prefix(beside ? 2 : 1)
        await waitUntil { shown.allSatisfy { $0.inkObserver != nil } }
        self.panes = try shown.map { try XCTUnwrap($0.inkObserver as? PageStackController) }
        await waitUntil { self.holder == worked }
        XCTAssertEqual(holder, worked)
    }
}

private extension UIView {
    var keyHolder: UIView? { isFirstResponder ? self : subviews.lazy.compactMap(\.keyHolder).first }

    func firstView<View: UIView>(_ kind: View.Type) -> View? {
        subviews.lazy.compactMap { $0 as? View ?? $0.firstView(kind) }.first
    }
}
