import XCTest
import SwiftUI
@testable import OwlLuna

/// What goes wrong in the library is told over whatever is in front, and ⌘Z undoes only what can be seen. The library is the real one.
@MainActor
final class LibraryNoticesTests: XCTestCase {
    private final class Change: NSObject { var undone = 0 }

    private var root: StorageRoot!
    private var app: AppModel!
    private var window: UIWindow!
    private var id = UUID()
    private let change = Change()
    /// A save can end after its test has, so what it needs is kept.
    private static var kept: [Any] = []

    // MARK: Errors over a notebook

    /// The notebook left the screen until OK, and with Reduce Motion the keys got through to it.
    func testAnErrorInTheLibraryIsToldOverTheOpenNotebook() async throws {
        for still in [false, true] {
            try await openTheLibrary(still: still)
            let pages = try await openTheNotebook(), document = try document, below = screens
            document.setBookmark("Kept", forPage: document.pages[0].id)
            try await failToSave()
            await waitUntil(10) { self.screens == below + 1 && self.isSettled && self.command("n", .command) == nil }
            XCTAssertEqual(screens, below + 1, "still \(still): the error is told")
            XCTAssertNotNil(pages.view.window, "still \(still): over the notebook")
            XCTAssertNil(command("n", .command), "still \(still)")
            XCTAssertNil(command("z", .command), "still \(still)")
            undoAsTheSystemDoes()
            XCTAssertEqual(document.pages[0].bookmark, "Kept", "still \(still): no key gets through")
            try front?.pressEscape()
            await waitUntil(10) { self.screens == below && self.holder is ResponderAnchor && self.command("z", .command) != nil }
            XCTAssertNil(app.library.lastError, "still \(still)")
            XCTAssertTrue(self.pages === pages, "still \(still): the notebook was never taken down")
            XCTAssertTrue(press("z", .command), "still \(still): the keys are back")
            XCTAssertNil(document.pages[0].bookmark, "still \(still)")
            window.rootViewController = nil
        }
    }

    /// The sheet went with the notebook and didn't come back.
    func testAnErrorInTheLibraryWaitsForANotebooksSheet() async throws {
        for still in [false, true] {
            try await openTheLibrary(still: still)
            let pages = try await openTheNotebook(), below = screens
            XCTAssertTrue(press("p", [.command, .shift]))
            await waitUntil(10) { self.screens == below + 1 && self.isSettled }
            let sheet = front
            try await failToSave()
            await PagesOnScreen.pass(1)
            XCTAssertTrue(front === sheet, "still \(still): the pages are finished with first")
            try sheet?.pressEscape()
            await waitUntil(10) { self.front !== sheet && self.screens == below + 1 && self.isSettled }
            XCTAssertEqual(screens, below + 1, "still \(still): then the error is told")
            try front?.pressEscape()
            await waitUntil(10) { self.screens == below && self.holder is ResponderAnchor }
            XCTAssertNil(app.library.lastError, "still \(still)")
            XCTAssertTrue(self.pages === pages, "still \(still)")
            window.rootViewController = nil
        }
    }

    func testTypingGoesOnAfterAnErrorInTheLibrary() async throws {
        for still in [false, true] {
            try await openTheLibrary(still: still)
            let pages = try await openTheNotebook(), document = try document, page = document.pages[0].id, below = screens
            let box = PageItem(content: .text(TextBox(string: "cell")), center: CGPoint(x: 300, y: 200), size: CGSize(width: 160, height: 40))
            document.updateItems(onPage: page, actionName: EditorSession.addTextAction) { $0.append(box) }
            pages.select(ItemSelection(pageID: page, itemID: box.id))
            pages.editText()
            let typing = try XCTUnwrap(holder as? UITextView, "still \(still)")
            typing.inputView = UIView()
            typing.reloadInputViews()
            typing.insertText("s")
            try await failToSave()
            await waitUntil(10) { self.screens == below + 1 && self.isSettled && !(self.holder is UITextView) }
            XCTAssertEqual(screens, below + 1, "still \(still)")
            XCTAssertFalse(holder is UITextView, "still \(still): nothing is typed behind it")
            try front?.pressEscape()
            await waitUntil(10) { self.screens == below && self.holder is UITextView }
            XCTAssertTrue(holder === typing, "still \(still): typing goes on in the same box")
            typing.insertText("!")
            pages.select(nil)
            XCTAssertEqual(document.pages[0].items.map { $0.text?.string }, ["cells!"], "still \(still)")
            window.rootViewController = nil
        }
    }

    func testANoteThatCouldntBeCreatedAndAnErrorAreEachToldOverTheNotebook() async throws {
        try await openTheLibrary()
        let pages = try await openTheNotebook(), below = screens
        try await failToSave { self.app.pendingAction = .quickNote }
        for told in 1...2 {
            await waitUntil(10) { self.screens == below + 1 && self.isSettled }
            await PagesOnScreen.pass(0.3)
            XCTAssertEqual(screens, below + 1, "\(told) of 2")
            try front?.pressEscape()
            await PagesOnScreen.pass(0.6)
        }
        await waitUntil(10) { self.screens == below && self.holder is ResponderAnchor }
        XCTAssertEqual(screens, below, "no third")
        XCTAssertNil(app.library.lastError)
        XCTAssertTrue(self.pages === pages)
    }

    /// A notebook opened from a link comes over the library and what the library was telling.
    func testAnErrorBeingToldInTheLibraryGoesOnOverANotebookThatOpens() async throws {
        try await openTheLibrary()
        try await failToSave()
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        XCTAssertEqual(screens, 2)
        let pages = try await openTheNotebook(toldOver: true)
        await waitUntil(10) { self.screens == 3 && self.isSettled }
        XCTAssertEqual(screens, 3, "told over the notebook")
        XCTAssertNotNil(pages.view.window)
        try front?.pressEscape()
        await waitUntil(10) { self.screens == 2 && self.holder is ResponderAnchor }
        XCTAssertNil(app.library.lastError)
        XCTAssertTrue(holder is ResponderAnchor)
    }

    /// A link to another notebook can take this one away while something is told over it.
    func testAnErrorOverANotebookThatClosesIsToldInTheLibrary() async throws {
        try await openTheLibrary()
        try await openTheNotebook()
        let below = screens
        try await failToSave()
        await waitUntil(10) { self.screens == below + 1 && self.isSettled }
        XCTAssertEqual(screens, below + 1)
        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: id)
        await waitUntil(20) { self.pages?.view.window == nil && self.screens == 2 && self.isSettled }
        XCTAssertNil(pages?.view.window)
        XCTAssertNotNil(app.library.lastError)
        XCTAssertEqual(screens, 2, "nobody has pressed OK yet")
        try front?.pressEscape()
        await waitUntil(10) { self.screens == 1 && self.command("z", .command) != nil }
        XCTAssertNil(app.library.lastError)
    }

    // MARK: ⌘Z

    /// The system looks for something to undo all the way up to the window, and there it found the library's last change.
    func testUndoInANotebookLeavesTheLibraryAsItIs() async throws {
        try await openTheLibrary()
        try changeTheLibrary()
        await PagesOnScreen.pass(0.1)
        try changeTheLibrary()
        try await openTheNotebook()
        let document = try document, page = document.pages[0].id, below = screens
        document.setBookmark("One", forPage: page)
        await PagesOnScreen.pass(0.3)
        document.setBookmark("Two", forPage: page)
        await PagesOnScreen.pass(0.3)
        XCTAssertTrue(press("p", [.command, .shift]))
        await waitUntil(10) { self.screens == below + 1 && self.isSettled }
        undoAsTheSystemDoes()
        XCTAssertEqual(document.pages[0].bookmark, "One", "under its own sheet it is the page's change")
        try front?.pressEscape()
        await waitUntil(10) { self.screens == below && self.holder is ResponderAnchor && self.command("z", .command) != nil }
        XCTAssertTrue(press("z", .command))
        XCTAssertNil(document.pages[0].bookmark)
        await PagesOnScreen.pass(0.5)
        undoAsTheSystemDoes()
        XCTAssertEqual(change.undone, 0, "with nothing left to undo in the notebook")

        NotificationCenter.default.post(name: .owlLunaCloseEditor, object: id)
        await waitUntil(20) { self.screens == 1 && self.isSettled }
        for round in 1...2 {
            // With a keyboard attached the list of places takes the keys from the shelf about a second later.
            await PagesOnScreen.pass(round == 1 ? 0.3 : 1.2)
            XCTAssertTrue(press("z", .command))
            XCTAssertEqual(change.undone, round, "it waits in the library")
        }
        XCTAssertTrue(press("f", .command))
        await waitUntil(5) { self.holder is UITextField }
        XCTAssertTrue(holder is UITextField, "and ⌘F goes to its search field")
    }

    func testUndoDoesNothingBehindANotice() async throws {
        try await openTheLibrary()
        try changeTheLibrary()
        try await failToSave()
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        _ = press("z", .command)
        _ = press("f", .command)
        undoAsTheSystemDoes()
        await PagesOnScreen.pass(0.3)
        XCTAssertEqual(change.undone, 0, "in the library")
        XCTAssertFalse(holder is UITextField, "nothing is searched for there either")
        try front?.pressEscape()
        await waitUntil(10) { self.screens == 1 && self.command("z", .command) != nil }

        let pages = try await openTheNotebook(), document = try document, below = screens
        for zoomed in [false, true] {
            document.setBookmark("Kept", forPage: document.pages[0].id)
            if zoomed {
                // Ink selected in the zoom window gives its canvas the keys.
                pages.setZoomWindow(true)
                let canvas = try XCTUnwrap(views(in: pages.view).first { $0.accessibilityIdentifier == "zoom.canvas" })
                XCTAssertTrue(canvas.becomeFirstResponder())
            }
            document.recorder?.errorMessage = "The microphone is in use."
            await waitUntil(10) { self.screens == below + 1 && self.isSettled }
            undoAsTheSystemDoes()
            XCTAssertEqual(document.pages[0].bookmark, "Kept", "in a notebook, zoomed \(zoomed)")
            XCTAssertEqual(change.undone, 0)
            try front?.pressEscape()
            await waitUntil(10) { self.screens == below }
            undoAsTheSystemDoes()
            XCTAssertNil(document.pages[0].bookmark, "after it ⌘Z works again, zoomed \(zoomed)")
        }
    }

    /// On an iPhone and in a narrow iPad window Back leads to the list of places, with no shelf beside it.
    func testUndoWorksWhereTheListOfPlacesStandsAlone() async throws {
        try await openTheLibrary(narrow: true)
        try changeTheLibrary()
        let shelf = try XCTUnwrap(holder)
        guard let pile = controllers(in: window.rootViewController).compactMap({ $0 as? UINavigationController }).first(where: { $0.viewControllers.count > 1 }) else {
            throw XCTSkip("This iPhone has the places in its bar.")
        }
        pile.popViewController(animated: true)
        await waitUntil(10) { shelf.window == nil && self.screenHas("z", .command) }
        XCTAssertNil(shelf.window, "the shelf has gone")
        XCTAssertNil(holder, "the arrows are the list's")
        XCTAssertTrue(screenHas("z", .command))
        XCTAssertTrue(screenHas("z", [.command, .shift]))
    }

    // MARK: Keys

    /// Each of them reached the shelf behind its own menus and sheets, and all but ⌘Z and ⌘F behind a notice too.
    func testNoKeyReachesTheShelfBehindWhatIsInFront() async throws {
        try OnScreen.read(self)
        try await openTheLibrary()
        try changeTheLibrary()
        let keys: [(input: String, flags: UIKeyModifierFlags)] = [("z", .command), ("f", .command), ("n", .command), ("n", [.command, .shift]), ("t", .command),
                                                                 (",", .command), ("s", [.command, .control])]
        func sidebar() -> Bool { OnScreen.things(in: window)["Hide Sidebar"] != nil }
        let hadSidebar = sidebar()
        for cover in ["a menu", "a notice", "a sheet"] {
            switch cover {
            case "a menu": XCTAssertTrue(OnScreen.press("Sort", in: window))
            case "a notice": try await failToSave()
            default:
                XCTAssertTrue(OnScreen.press("library.select", in: window))
                await waitUntil(10) { OnScreen.things(in: self.window)["library.selectAll"] != nil }
                XCTAssertTrue(OnScreen.press("library.selectAll", in: window))
                await waitUntil(10) { OnScreen.things(in: self.window)["library.selection.tags"]?.contains { !$0.accessibilityTraits.contains(.notEnabled) } == true }
                XCTAssertTrue(OnScreen.press("library.selection.tags", in: window))
            }
            await waitUntil(10) { self.screens == 2 && self.isSettled }
            XCTAssertEqual(screens, 2, cover)
            for key in keys { _ = press(key.input, key.flags) }
            undoAsTheSystemDoes()
            await PagesOnScreen.pass(0.5)
            XCTAssertEqual(change.undone, 0, cover)
            XCTAssertEqual(screens, 2, "\(cover): nothing opens over it")
            if cover == "a sheet" { window.rootViewController?.dismiss(animated: false) } else { try front?.pressEscape() }
            await waitUntil(10) { self.screens == 1 && self.isSettled }
            await PagesOnScreen.pass(0.8)
            XCTAssertEqual(screens, 1, "\(cover): nor once it has closed")
            XCTAssertEqual(sidebar(), hadSidebar, "\(cover): the sidebar stays as it was")
            XCTAssertEqual(root.packageIDs(), [id], "\(cover): and no note is made")
        }
        await waitUntil(10) { self.command("z", .command) != nil }
        XCTAssertTrue(press("z", .command))
        XCTAssertEqual(change.undone, 1, "with nothing in front it is undone")
        XCTAssertTrue(press("n", .command))
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        XCTAssertEqual(screens, 2, "and ⌘N opens New Notebook")
    }

    /// ⌘, has its button in the list of places, which is off the screen on an iPhone and with the sidebar hidden.
    func testEachKeyWorksOnTheShelfWithNothingInFront() async throws {
        try OnScreen.read(self)
        for narrow in [false, true] {
            try await openTheLibrary(narrow: narrow)
            func opens(_ input: String, _ flags: UIKeyModifierFlags, _ what: String) async {
                let name = "\(what), \(narrow ? "narrow" : "wide")"
                XCTAssertTrue(press(input, flags), name)
                await waitUntil(10) { self.screens == 2 && self.isSettled }
                XCTAssertEqual(screens, 2, name)
                window.rootViewController?.dismiss(animated: false)
                await waitUntil(10) { self.screens == 1 && self.isSettled && self.command("n", .command) != nil }
            }
            func sidebar() -> Bool { OnScreen.things(in: window)["Hide Sidebar"] != nil }
            await opens(",", .command, "Settings")
            await opens("n", .command, "New Notebook")
            if window.traitCollection.horizontalSizeClass == .regular {
                let before = sidebar()
                for now in [!before, before] {
                    XCTAssertTrue(press("s", [.command, .control]))
                    await waitUntil(10) { sidebar() == now }
                    XCTAssertEqual(sidebar(), now, "the sidebar comes and goes")
                    await PagesOnScreen.pass(0.5)
                    await opens(",", .command, "Settings with the sidebar \(now ? "showing" : "hidden")")
                    await opens("n", .command, "New Notebook with the sidebar \(now ? "showing" : "hidden")")
                }
            }
            XCTAssertTrue(press("f", .command))
            await waitUntil(10) { self.holder is UITextField }
            XCTAssertTrue(holder is UITextField, "the search field has the keys")
            holder?.resignFirstResponder()
            await waitUntil(10) { !(self.holder is UITextField) && self.command("t", .command) != nil }
            XCTAssertTrue(press(narrow ? "t" : "n", narrow ? .command : [.command, .shift]))
            await waitUntil(20) { self.root.packageIDs().count == 2 && self.screens == 2 && self.isSettled }
            XCTAssertEqual(root.packageIDs().count, 2, narrow ? "today's page is made" : "a note is made")
            XCTAssertEqual(screens, 2, "and opened")
            window.rootViewController = nil
        }
    }

    // MARK: PDFs coming in

    @Observable
    fileprivate final class Shown {
        var isOpen = false
        var isLeaving = false
    }

    /// The library and a notebook over it, as far as its notices go.
    fileprivate struct Screens: View {
        let editors: EditorWindow
        let app: AppModel
        var desk = IncomingPDFDesk()
        @Bindable var shown: Shown

        var body: some View {
            Color.white
                .incomingPDFs(desk, active: !shown.isOpen && !shown.isLeaving)
                .libraryNotices(editors, desk, active: !shown.isOpen && !shown.isLeaving)
                .fullScreenCover(isPresented: $shown.isOpen) {
                    Color.gray.libraryNotices(editors, desk, active: true).incomingPDFs(desk, active: true, edge: .top).appModels(app)
                }
                .appModels(app)
        }
    }

    func testALockedPDFIsAskedAboutInFrontAndNotSkippedWhenTheNotebookGoes() async throws {
        let editors = EditorWindow(), shown = Shown(), run = PDFImportRun()
        app = AppModel(root: temporaryRoot(self))
        Self.kept.append(app!)
        show(Screens(editors: editors, app: app, shown: shown))
        shown.isOpen = true
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        editors.shelfImport = run
        var typed: [String?] = []
        run.add([URL(filePath: "/Locked.pdf")]) { _, password, _ in
            typed.append(await password(false))
            throw ImportError.locked
        }
        await waitUntil(10) { self.screens == 3 && self.isSettled }
        XCTAssertEqual(screens, 3, "asked over the notebook")
        XCTAssertTrue(editors.isBehindSheet(nil))
        shown.isOpen = false
        await waitUntil(10) { self.screens == 1 }
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        XCTAssertEqual(screens, 2, "then over the library")
        XCTAssertNotNil(run.asking)
        XCTAssertEqual(typed, [])
        run.answer("secret")
        await waitUntil(10) { self.screens == 1 && editors.shelfImport == nil }
        XCTAssertEqual(typed, ["secret"])
        XCTAssertEqual(screens, 1, "one that was skipped needs no telling")
        XCTAssertNil(editors.shelfImport)
        XCTAssertFalse(editors.isBehindSheet(nil))
    }

    func testWhatIsToldOverANotebookThatGoesIsToldInTheLibrary() async throws {
        let editors = EditorWindow(), shown = Shown(), run = PDFImportRun()
        app = AppModel(root: temporaryRoot(self))
        Self.kept.append(app!)
        let desk = IncomingPDFDesk()
        show(Screens(editors: editors, app: app, desk: desk, shown: shown))
        for what in ["an error", "a PDF", "a PDF for a notebook", "the file of a notebook"] {
            func isLeft() -> Bool { editors.shelfError != nil || editors.shelfImport?.hasNews == true || desk.isAsking }
            shown.isOpen = true
            await waitUntil(10) { self.screens == 2 && self.isSettled }
            switch what {
            case "an error": editors.shelfError = "The device is full."
            case "a PDF":
                editors.shelfImport = run
                run.add([URL(filePath: "/Notes.pdf")]) { _, _, _ in throw ImportError.invalidPDF }
            case "a PDF for a notebook": try await sharePDF(with: desk)
            default: desk.bringIn([try file("Notes.owlluna")], shelf: nil, store: app.library)
            }
            await waitUntil(10) { self.screens == 3 && self.isSettled }
            XCTAssertEqual(screens, 3, what)
            await close(shown)
            await waitUntil(10) { self.screens == 2 && self.isSettled }
            XCTAssertEqual(screens, 2, "\(what): nobody has pressed OK yet")
            XCTAssertTrue(isLeft(), what)
            try front?.pressEscape()
            await waitUntil(10) { self.screens == 1 && !isLeft() }
            XCTAssertFalse(isLeft(), what)
        }
    }

    func testALockedPDFForANotebookIsAskedAboutAgainInTheLibrary() async throws {
        let shown = Shown(), desk = IncomingPDFDesk()
        app = AppModel(root: temporaryRoot(self))
        Self.kept.append(app!)
        show(Screens(editors: EditorWindow(), app: app, desk: desk, shown: shown))
        shown.isOpen = true
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        let notebook = try await sharePDF(with: desk, password: "secret")
        await waitUntil(10) { self.screens == 3 && self.isSettled }
        XCTAssertEqual(screens, 3, "asked over the notebook")
        await close(shown)
        await waitUntil(10) { self.screens == 2 && self.isSettled }
        XCTAssertEqual(screens, 2, "then over the library")
        XCTAssertNotNil(desk.run?.asking, "it wasn't skipped")
        desk.run?.answer("secret")
        await waitUntil(10) { self.screens == 1 && desk.added != nil }
        XCTAssertEqual(desk.added?.notebook, notebook, "its pages are in")
        XCTAssertNil(desk.run)
    }

    /// Those of the first were never told when others came before OK.
    func testWhatDidntComeInIsToldWithWhatIsPickedMeanwhile() async throws {
        try OnScreen.read(self)
        let desk = IncomingPDFDesk()
        app = AppModel(root: temporaryRoot(self))
        Self.kept.append(app!)
        show(Screens(editors: EditorWindow(), app: app, desk: desk, shown: Shown()))
        // The chooser for the second is still up as the first ends.
        let chooser = UIViewController()
        window.rootViewController?.present(chooser, animated: false)
        for name in ["One", "Two"] {
            desk.bringIn([try file("\(name).owlluna")], shelf: nil, store: app.library)
            await waitUntil(10) { desk.notebookRun?.isFinished == true }
        }
        XCTAssertEqual(desk.notebookRun?.missed.map(\.name), ["One", "Two"])
        chooser.dismiss(animated: false)
        await waitUntil(10) { self.screens == 2 && self.isSettled && self.front !== chooser }
        let words = OnScreen.things(in: try XCTUnwrap(front?.view)).keys
        for name in ["One", "Two"] { XCTAssertTrue(words.contains { $0.contains(name) }, "\(name) in \(words.sorted())") }
        try front?.pressEscape()
        await waitUntil(10) { self.screens == 1 && desk.notebookRun == nil }
        XCTAssertEqual(screens, 1, "told once")
        XCTAssertNil(desk.notebookRun)
    }

    func testAPDFThatDidntComeInIsToldInFront() async throws {
        for open in [true, false] {
            let editors = EditorWindow(), shown = Shown(), run = PDFImportRun(), below = open ? 2 : 1
            app = AppModel(root: temporaryRoot(self))
            Self.kept.append(app!)
            show(Screens(editors: editors, app: app, shown: shown))
            shown.isOpen = open
            await waitUntil(10) { self.screens == below && self.isSettled }
            editors.shelfImport = run
            run.add([URL(filePath: "/Notes.pdf")]) { _, _, _ in throw ImportError.invalidPDF }
            await waitUntil(10) { self.screens == below + 1 && self.isSettled }
            XCTAssertEqual(screens, below + 1, "open \(open)")
            try front?.pressEscape()
            await waitUntil(10) { self.screens == below && editors.shelfImport == nil && editors.toldOver == nil }
            XCTAssertNil(editors.shelfImport, "open \(open): told once")
            XCTAssertNil(editors.toldOver, "open \(open)")
            window.rootViewController = nil
        }
    }

    // MARK: Helpers

    /// A file that is no PDF and no notebook, or a PDF with a password.
    private func file(_ name: String, password: String? = nil) throws -> URL {
        let url = temporaryRoot(self).url.appending(path: name)
        guard let password else {
            try Data("not one".utf8).write(to: url)
            return url
        }
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextUserPassword as String: password, kCGPDFContextOwnerPassword as String: password]
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 200), format: format).writePDF(to: url) { $0.beginPage() }
        return url
    }

    /// Shares a PDF from another app and picks a notebook for it. Without a password it is one that can't be read.
    @discardableResult
    private func sharePDF(with desk: IncomingPDFDesk, password: String? = nil) async throws -> UUID {
        let manifest = NotebookManifest(title: "Shared", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), pages: [PagesOnScreen.letter])
        try await NotebookPackage(root: app.root, id: manifest.id).create(manifest)
        app.library.index(manifest)
        desk.receive([try file("Lab Sheet.pdf", password: password)], store: app.library)
        desk.add(to: manifest.id, title: manifest.title, store: app.library)
        return manifest.id
    }

    /// As in the app, the notebook is on its way out before the library has its notices back.
    private func close(_ shown: Shown) async {
        let notebook = chain[1]
        shown.isLeaving = true
        shown.isOpen = false
        await waitUntil(10) { self.screens == 1 || notebook.isBeingDismissed }
        shown.isLeaving = false
        await waitUntil(10) { self.screens == 1 || self.chain[1] !== notebook }
    }

    private func show(_ view: some View, narrow: Bool = false) {
        window = try? PagesOnScreen.window(self, UIHostingController(rootView: view), size: narrow ? CGSize(width: 390, height: 844) : PagesOnScreen.landscape)
        if narrow { window.traitOverrides.horizontalSizeClass = .compact }
        addTeardownBlock { @MainActor [window] in window?.rootViewController = nil }
    }

    private func openTheLibrary(still: Bool = false, narrow: Bool = false) async throws {
        root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Notebook", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter),
                                        pages: [PagesOnScreen.letter, PagesOnScreen.letter])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        id = manifest.id
        app = AppModel(root: root)
        let curtain = LaunchCurtain()
        Self.kept += [app!, curtain]
        // The library notes the open notebook for its window, which is the app's own here.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first { $0 is UIWindowScene }).session.persistentIdentifier
        let before = WindowMemory.remembered(in: scene)
        addTeardownBlock { @MainActor in WindowMemory.remember(before?.notebook, beside: before?.beside, tabs: before?.tabs ?? [], in: scene) }
        show(LibraryRootView().environment(curtain).appModels(app).environment(\._accessibilityReduceMotion, still), narrow: narrow)
        await app.start()
        await waitUntil(20) { self.holder is SearchActivator.ActivatorView }
        XCTAssertTrue(holder is SearchActivator.ActivatorView, "the library has the keys")
    }

    @discardableResult
    private func openTheNotebook(toldOver: Bool = false) async throws -> PageStackController {
        app.pendingAction = .open(id, page: nil)
        await waitUntil(20) { self.pages?.view.window != nil && (toldOver || self.isSettled && self.holder is ResponderAnchor && self.command("p", [.command, .shift]) != nil) }
        return try XCTUnwrap(pages, "the notebook opens")
    }

    private var document: NotebookDocument { get throws { try XCTUnwrap(DocumentRegistry.shared.document(for: id)) } }
    private var pages: PageStackController? { DocumentRegistry.shared.document(for: id)?.inkObserver as? PageStackController }

    /// The library can't write in its folder while it saves its smart shelves and does `too`.
    private func failToSave(_ too: () -> Void = {}) async throws {
        let folder = root.library.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        too()
        app.library.saveSmartShelves([SmartShelf(name: "Maths", tags: ["maths"])])
        await waitUntil(10) { self.app.library.lastError != nil }
        await PagesOnScreen.pass(0.3)
        XCTAssertNotNil(app.library.lastError)
    }

    /// Something to undo in the library.
    private func changeTheLibrary() throws {
        try XCTUnwrap(holder?.undoManager).registerUndo(withTarget: change) { $0.undone += 1 }
    }

    /// The system's own Undo, which ⌘Z becomes when nothing in the app takes it.
    private func undoAsTheSystemDoes() {
        UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil)
    }

    private var holder: UIView? { views(in: window).first { $0.isFirstResponder } }

    private func views(in root: UIView) -> [UIView] {
        var all = [root], next = 0
        while next < all.count {
            all += all[next].subviews
            next += 1
        }
        return all
    }

    private func controllers(in root: UIViewController?) -> [UIViewController] {
        var all = root.map { [$0] } ?? [], next = 0
        while next < all.count {
            all += all[next].children
            next += 1
        }
        return all
    }

    private var chain: [UIViewController] {
        var chain: [UIViewController] = [], next = window.rootViewController
        while let screen = next {
            chain.append(screen)
            next = screen.presentedViewController
        }
        return chain
    }
    private var screens: Int { chain.count }
    private var front: UIViewController? { chain.last }
    private var isSettled: Bool { chain.allSatisfy { !$0.isBeingPresented && !$0.isBeingDismissed } }

    /// The command for a key, from what has the keys, or else iPadOS's focus, up to the window.
    private func command(_ input: String, _ flags: UIKeyModifierFlags) -> UIKeyCommand? {
        var next = keysGoTo
        while let responder = next, !(responder is UIApplication) {
            if let command = responder.keyCommands?.first(where: { $0.input == input && $0.modifierFlags == flags }) { return command }
            next = responder.next
        }
        return nil
    }

    private var keysGoTo: UIResponder? { holder ?? UIFocusSystem.focusSystem(for: window)?.focusedItem as? UIResponder ?? front?.view }

    /// Whether the screen itself has a key, with nobody holding the keys for it.
    private func screenHas(_ input: String, _ flags: UIKeyModifierFlags) -> Bool {
        controllers(in: window.rootViewController).contains { $0.keyCommands?.contains { $0.input == input && $0.modifierFlags == flags } == true }
    }

    private func press(_ input: String, _ flags: UIKeyModifierFlags) -> Bool {
        guard let command = command(input, flags), let action = command.action, let taker = keysGoTo?.target(forAction: action, withSender: command) else { return false }
        return UIApplication.shared.sendAction(action, to: taker, from: command, for: nil)
    }
}
