import XCTest
import SwiftUI
import SwiftData
@testable import OwlLuna

/// What waits behind a card and comes back after it: a text box being typed in, the pages' keys, an error. The editor is the real one.
@MainActor
final class BehindCardsTests: XCTestCase {
    private let editors = EditorWindow(), desk = IncomingPDFDesk()
    private var root: StorageRoot!
    private var manifests: [NotebookManifest] = []
    private var store: LibraryStore!
    private var window: UIWindow!
    /// A save can end after its test has, so what it needs is kept.
    private static var kept: [Any] = []

    override func setUp() async throws {
        root = temporaryRoot(self)
        // SwiftUI makes what VoiceOver reads and presses only while something asks for it.
        typealias Read = @convention(c) () -> Int32
        typealias Switch = @convention(c) (Int32) -> Void
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        let read = unsafeBitCast(try XCTUnwrap(dlsym(library, "_AXSAutomationEnabled")), to: Read.self)
        let turn = unsafeBitCast(try XCTUnwrap(dlsym(library, "_AXSSetAutomationEnabled")), to: Switch.self), before = read()
        turn(1)
        addTeardownBlock { turn(before) }
    }

    // MARK: The words typed so far

    /// The copy once lacked them, and they were gone for good from a page deleted and brought back.
    func testACopyOfAPageHasTheWordsBeingTypedOnIt() async throws {
        for picks in [true, false] {
            let id = try await typeAndOpenThePages(typing: "s", after: "cell"), document = try document(id)
            if picks {
                try await pickTheFirstPage()
                XCTAssertTrue(try XCTUnwrap(labelled("Duplicate")).accessibilityActivate())
            } else {
                await (try session(id)).duplicatePage(at: 0)
            }
            await waitUntil(8) { document.pages.count == 2 }
            XCTAssertEqual(words(document), [["cells"], ["cells"]], picks ? "picked" : "from its menu")
            await PagesOnScreen.pass(0.3)
            document.undoManager.undo()
            XCTAssertEqual(words(document), [["cells"]], "Undo takes off the copy, and no words")
            window.rootViewController = nil
        }
    }

    func testAPageDeletedAndBroughtBackHasTheWordsBeingTypedOnIt() async throws {
        for picks in [true, false] {
            // No wider than a phone: a folded iPhone Duo lays out a card's foot for its own screen, and would leave Delete out of a wider one.
            let id = try await typeAndOpenThePages(typing: "s", after: "cell", pages: 2, size: CGSize(width: 402, height: 834)), document = try document(id)
            if picks {
                try await pickTheFirstPage()
                XCTAssertTrue(try XCTUnwrap(labelled("Delete")).accessibilityActivate())
                await waitUntil(8) { self.labelled("Delete Page") != nil }
                await PagesOnScreen.pass(0.3)
                UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil)
                XCTAssertEqual(words(document), [["cells"], []], "behind the question nothing is undone")
                XCTAssertTrue(try XCTUnwrap(labelled("Delete Page")).accessibilityActivate())
            } else {
                try session(id).deletePage(document.pages[0].id)
            }
            await waitUntil(8) { document.pages.count == 1 }
            await PagesOnScreen.pass(0.5)
            XCTAssertTrue(UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil), "Command-Z is taken in the navigator")
            await waitUntil(2) { document.pages.count == 2 }
            XCTAssertEqual(words(document), [["cells"], []], picks ? "picked" : "from its menu")
            window.rootViewController = nil
        }
    }

    func testUndoAndRedoWhilePagesArePickedKeepTheWordsOfANewBox() async throws {
        let id = try await typeAndOpenThePages(typing: "cells", after: ""), document = try document(id)
        try await pickTheFirstPage()
        XCTAssertTrue(UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil))
        await PagesOnScreen.pass(0.3)
        XCTAssertEqual(words(document), [[]])
        document.undoManager.redo()
        await PagesOnScreen.pass(0.3)
        XCTAssertEqual(words(document), [["cells"]])
    }

    func testAnExportHasTheWordsBeingTyped() async throws {
        for row in ["This Page as an Image…", "Notebook as a PDF…"] {
            let id = try await notebook("Notebook")
            try host(id)
            await waitUntil(10) { self.holder is ResponderAnchor && self.labelled("Export") != nil }
            try write("s", after: "cell", of: id)
            XCTAssertTrue(try XCTUnwrap(labelled("Export")).accessibilityActivate())
            await waitUntil(8) { self.labelled(row) != nil }
            await PagesOnScreen.pass(0.4)
            XCTAssertEqual(words(try document(id)), [["cell"]], "the menu leaves the box being typed in")
            XCTAssertTrue(try XCTUnwrap(labelled(row)).accessibilityActivate())
            await waitUntil(8) { self.labelled(row) == nil && self.isCardUp }
            XCTAssertEqual(words(try document(id)), [["cells"]], row)
            try escape()
            await waitUntil(8) { self.card == nil }
            window.rootViewController = nil
        }
    }

    // MARK: The ribbons' keys

    func testTheRibbonsKeysStayWhileATextBoxIsSelectedInANarrowWindow() async throws {
        for width in [402, 507] as [CGFloat] {
            let id = try await notebook("Notebook"), both: [(String, UIKeyModifierFlags)] = [("d", .command), ("p", [.command, .shift])]
            try host(id, size: CGSize(width: width, height: 834))
            await waitUntil { self.holder is ResponderAnchor && both.allSatisfy { self.command($0.0, $0.1) != nil } }
            let document = try document(id)
            try select(aBoxSaying: "cell", of: id)
            await PagesOnScreen.pass(1.5)
            XCTAssertNotNil(command("p", [.command, .shift]), "\(width): Shift-Command-P opens the pages")
            XCTAssertTrue(press("d", .command), "\(width): Command-D is taken")
            XCTAssertNotNil(document.pages[0].bookmark, "\(width): and bookmarks the page")
            window.rootViewController = nil
        }
    }

    // MARK: Go to Page

    func testThePageOnShowGoneToFromItsCardStaysInFront() async throws {
        let id = try await notebook("Notebook", pages: 3)
        try host(id)
        await waitUntil { self.holder is ResponderAnchor }
        let pages = try XCTUnwrap(pages(id)), scroll = try XCTUnwrap(first(UIScrollView.self, in: pages.view))
        pages.scrollToPage(1)
        await PagesOnScreen.pass(0.3)
        // The second page is the one read, with the foot of the first above it, where a box is typed in.
        let top = scroll.contentOffset.y
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: top - 200), animated: false)
        await PagesOnScreen.pass(0.3)
        try write("s", after: "cell", of: id, at: CGPoint(x: 300, y: 740))
        await PagesOnScreen.pass(0.6)
        XCTAssertEqual(try document(id).manifest.library.currentPage, 1)
        // Holding the ribbon opens Go to Page.
        func holds(_ view: UIView) -> [HoldProbe.HoldView] { ((view as? HoldProbe.HoldView).map { [$0] } ?? []) + view.subviews.flatMap(holds) }
        try XCTUnwrap(holds(window).first { !$0.draggable && $0.followed == nil }).hold(.began, at: .zero)
        await waitUntil { self.holder is UITextField }
        let number = try XCTUnwrap(holder as? UITextField)
        number.insertText("2")
        number.sendActions(for: .editingDidEndOnExit)
        await waitUntil { self.card == nil }
        await PagesOnScreen.pass(1)
        XCTAssertEqual(scroll.contentOffset.y, top, accuracy: 2, "the page gone to stands under the bar")
        XCTAssertFalse(holder is UITextView, "and the box is put down")
        XCTAssertEqual(words(try document(id)).first, ["cells"])
    }

    // MARK: The keyboard

    /// The two frames UIKit was seen to send when a hardware key opens a card while the on-screen keyboard is up.
    func testThePagesKeepStillAsAWaitingBoxLosesItsKeyboard() async throws {
        let id = try await notebook("Notebook", pages: 3)
        try host(id, size: CGSize(width: 834, height: 1210))
        await waitUntil { self.holder is ResponderAnchor && self.command("p", [.command, .shift]) != nil }
        // High enough that the page needn't scroll for the keyboard, which can be a second in coming the first time.
        let box = try write("s", after: "cell", of: id)
        await PagesOnScreen.pass(1)
        let scroll = try XCTUnwrap(first(UIScrollView.self, in: try XCTUnwrap(pages(id)).view)), before = scroll.contentOffset.y
        XCTAssertTrue(press("p", [.command, .shift]))
        await waitUntil(5) { !box.isFirstResponder }
        XCTAssertFalse(box.isFirstResponder, "the box waits")
        for top in [0.0, 1210] {
            NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil,
                                            userInfo: [UIResponder.keyboardFrameEndUserInfoKey: NSValue(cgRect: CGRect(x: 0, y: top, width: 834, height: 275))])
            await PagesOnScreen.pass(0.12)
        }
        await PagesOnScreen.pass(1)
        XCTAssertEqual(scroll.contentOffset.y, before, accuracy: 1)
    }

    // MARK: Pages that come while the window's own card is out

    func testANotebookReadUnderThePDFCardGetsTheKeysOnceTheCardHasGone() async throws {
        let id = try await notebook("Notebook"), file = try pdf()
        try host(id, pdfs: true) {
            self.desk.receive([file], store: self.store)
            self.desk.showsCard = true
        }
        await waitUntil { self.isCardUp && self.pages(id)?.view.window != nil }
        await PagesOnScreen.pass(0.5)
        try escape()
        await waitUntil(5) { self.card == nil && self.holder is ResponderAnchor }
        XCTAssertNil(card)
        XCTAssertTrue(holder is ResponderAnchor, "the pages have the keys, not \(String(describing: holder))")
    }

    func testANotebookOpenedInATabUnderThePDFCardGetsTheKeysOnceTheCardHasGone() async throws {
        let one = try await notebook("One"), two = try await notebook("Two")
        try host(one)
        await waitUntil { self.holder is ResponderAnchor }
        desk.showsCard = true
        await PagesOnScreen.pass(0.2)
        editors.show(OpenNotebook(id: two))
        await waitUntil { self.pages(two)?.view.window != nil }
        await PagesOnScreen.pass(0.5)
        desk.showsCard = false
        await waitUntil(5) { self.holder is ResponderAnchor }
        XCTAssertTrue(holder is ResponderAnchor, "the pages have the keys, not \(String(describing: holder))")
    }

    // MARK: A menu's row

    @Observable
    fileprivate final class Work {
        var error: String?
        @ObservationIgnored var done: [String] = []
        @ObservationIgnored var outer: PanelClose?
        @ObservationIgnored var inner: PanelClose?
    }

    /// Hands out what a tapped row closes its menu with.
    fileprivate struct WayOut: View {
        let keep: (PanelClose?) -> Void
        @Environment(\.panelClose) private var close

        var body: some View { Color.clear.frame(height: 1).onAppear { keep(close) }.onDisappear { keep(nil) } }
    }

    fileprivate struct Board: View {
        @Bindable var work: Work

        var body: some View {
            VStack {
                OwlLunaMenu(Text("Outer")) {
                    WayOut { work.outer = $0 }
                    OwlLunaMenu(Text("Inner")) { WayOut { work.inner = $0 } } label: { Label("Open Inner", systemImage: "star") }
                } label: { Text("Open Outer") }
                Color.white.frame(height: 40).notice("Something went wrong", message: $work.error)
            }
        }
    }

    func testAMenusRowDoesItsWorkWithAnErrorWaitingUnderIt() async throws {
        for (inner, error) in [(false, nil), (true, nil), (false, "The device is full."), (true, "The device is full.")] {
            let work = Work(), window = try PagesOnScreen.window(self, UIHostingController(rootView: Board(work: work)), size: PagesOnScreen.landscape)
            self.window = window
            for label in inner ? ["Open Outer", "Open Inner"] : ["Open Outer"] {
                await waitUntil(8) { self.labelled(label) != nil }
                await PagesOnScreen.pass(0.4)
                XCTAssertTrue(try XCTUnwrap(labelled(label), label).accessibilityActivate())
            }
            await waitUntil(5) { (inner ? work.inner : work.outer) != nil }
            await PagesOnScreen.pass(0.6)
            work.error = error
            await PagesOnScreen.pass(0.6)
            try XCTUnwrap(inner ? work.inner : work.outer, "the menu is out")(then: { work.done.append("row") })
            await PagesOnScreen.pass(1.5)
            XCTAssertEqual(work.done, ["row"], "inner \(inner), error \(error ?? "none")")
            XCTAssertEqual(labelled("The device is full.") != nil, error != nil, "an error is told in its turn")
            window.rootViewController = nil
        }
    }

    /// Where that happens in the app: the Card for a shared PDF, over a notebook with an error of its own.
    func testAnotherNotebookOpensItsListWithAnErrorWaitingUnderThePDFCard() async throws {
        let id = try await notebook("Notebook"), library = AppModel.shared.library
        // The Card lists the notebooks of the app's own library.
        let listed = (0..<6).map { NotebookManifest(title: "Notebook \($0)", defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), pages: [PagesOnScreen.letter]) }
        for manifest in listed { library.index(manifest) }
        addTeardownBlock { @MainActor in for manifest in listed { if let record = library.record(manifest.id) { library.context.delete(record) } } }
        try host(id, pdfs: true)
        await waitUntil { self.holder is ResponderAnchor }
        desk.receive([try pdf()], store: store)
        await waitUntil(8) { self.isCardUp && self.labelled("Another Notebook…") != nil }
        let row = try XCTUnwrap(labelled("Another Notebook…"))
        try document(id).recorder?.errorMessage = "The microphone is in use."
        await PagesOnScreen.pass(0.5)
        XCTAssertTrue(row.accessibilityActivate())
        await waitUntil(5) { self.desk.showsList }
        XCTAssertTrue(desk.showsList, "the list of notebooks opens")
        if !desk.showsList {
            try document(id).recorder?.errorMessage = nil
            await waitUntil(5) { self.card == nil }
            desk.receive([try pdf()], store: store)
            await waitUntil(5) { self.desk.showsCard }
            XCTAssertTrue(desk.showsCard, "or at least the next PDF is asked about")
        }
    }

    // MARK: Helpers

    private func notebook(_ title: String, pages: Int = 1) async throws -> UUID {
        let manifest = NotebookManifest(title: title, defaults: PageDefaults(template: .blank, paperColor: .white, pageSize: .letter),
                                        pages: (0..<pages).map { _ in PagesOnScreen.letter })
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        manifests.append(manifest)
        return manifest.id
    }

    private func host(_ id: UUID, size: CGSize = PagesOnScreen.landscape, pdfs: Bool = false, before: () -> Void = {}) throws {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let cards = FlashcardLibrary(root: root)
        store = LibraryStore(root: root, context: container.mainContext)
        Self.kept += [container, store!, cards, editors, desk]
        for manifest in manifests { store.index(manifest) }
        editors.isUnderCard = { [desk] in desk.isAsking }
        editors.show(OpenNotebook(id: id))
        before()
        let panes = EditorPanes(primary: OpenNotebook(id: id), sceneID: "a") {}
        let view = pdfs ? AnyView(panes.incomingPDFs(desk, active: true, edge: .top)) : AnyView(panes)
        let window = try PagesOnScreen.window(self, UIHostingController(rootView: view.environment(store).environment(cards)
            .environment(WritingActivity(root: root)).environment(editors).modelContainer(container)), size: size)
        self.window = window
        addTeardownBlock { @MainActor in window.rootViewController = nil }
    }

    private func pdf() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "Shared \(UUID().uuidString).pdf")
        try Data("%PDF-1.4".utf8).write(to: url)
        return url
    }

    private func document(_ id: UUID) throws -> NotebookDocument { try XCTUnwrap(DocumentRegistry.shared.document(for: id)) }
    private func pages(_ id: UUID) -> PageStackController? { DocumentRegistry.shared.document(for: id)?.inkObserver as? PageStackController }
    private func session(_ id: UUID) throws -> EditorSession {
        try XCTUnwrap(Mirror(reflecting: try XCTUnwrap(pages(id))).descendant("session") as? EditorSession)
    }
    private func words(_ document: NotebookDocument) -> [[String?]] { document.pages.map { $0.items.map { $0.text?.string } } }
    private var card: UIViewController? { window.rootViewController?.presentedViewController }
    private var isCardUp: Bool { card?.isBeingPresented == false && card?.isBeingDismissed == false }
    private var holder: UIView? { holder(in: window) }
    private func holder(in view: UIView) -> UIView? { view.isFirstResponder ? view : view.subviews.lazy.compactMap { self.holder(in: $0) }.first }
    private func first<View: UIView>(_ kind: View.Type, in view: UIView) -> View? {
        view.subviews.lazy.compactMap { $0 as? View ?? self.first(kind, in: $0) }.first
    }

    private func command(_ input: String, _ flags: UIKeyModifierFlags) -> UIKeyCommand? {
        var next: UIResponder? = holder
        while let responder = next, !(responder is UIApplication) {
            if let command = responder.keyCommands?.first(where: { $0.input == input && $0.modifierFlags == flags }) { return command }
            next = responder.next
        }
        return nil
    }

    private func press(_ input: String, _ flags: UIKeyModifierFlags) -> Bool {
        guard let command = command(input, flags), let action = command.action else { return false }
        return UIApplication.shared.sendAction(action, to: nil, from: command, for: nil)
    }

    /// The way out of the card in front, as Escape takes it.
    private func escape() throws {
        final class Hand: UIView { override var canBecomeFirstResponder: Bool { true } }
        let card = try XCTUnwrap(card), hand = Hand()
        card.view.addSubview(hand)
        defer { hand.removeFromSuperview() }
        XCTAssertTrue(hand.becomeFirstResponder())
        let key = try XCTUnwrap(card.keyCommands?.first { $0.input == UIKeyCommand.inputEscape })
        XCTAssertTrue(UIApplication.shared.sendAction(try XCTUnwrap(key.action), to: nil, from: key, for: nil))
    }

    private func select(aBoxSaying words: String, of id: UUID, at centre: CGPoint = CGPoint(x: 300, y: 200)) throws {
        let document = try document(id), page = document.pages[0].id
        let note = PageItem(content: .text(TextBox(string: words)), center: centre, size: CGSize(width: 160, height: 40))
        document.updateItems(onPage: page, actionName: EditorSession.addTextAction) { $0.append(note) }
        try XCTUnwrap(pages(id)).select(ItemSelection(pageID: page, itemID: note.id))
    }

    /// Types in a box on the first page, with no keyboard on the screen.
    @discardableResult
    private func write(_ typed: String, after words: String, of id: UUID, at centre: CGPoint = CGPoint(x: 300, y: 200)) throws -> UITextView {
        try select(aBoxSaying: words, of: id, at: centre)
        let pages = try XCTUnwrap(pages(id))
        pages.editText()
        let box = try XCTUnwrap(first(UITextView.self, in: pages.view))
        box.inputView = UIView()
        box.reloadInputViews()
        box.insertText(typed)
        return box
    }

    /// Shift-Command-P opens the navigator over the box being typed in.
    private func typeAndOpenThePages(typing typed: String, after words: String, pages count: Int = 1, size: CGSize = PagesOnScreen.landscape) async throws -> UUID {
        let id = try await notebook("Notebook", pages: count)
        try host(id, size: size)
        await waitUntil(10) { self.holder is ResponderAnchor && self.command("p", [.command, .shift]) != nil }
        try write(typed, after: words, of: id)
        XCTAssertTrue(press("p", [.command, .shift]))
        await waitUntil(10) { self.isCardUp && self.tile?.accessibilityCustomActions?.isEmpty == false }
        return id
    }

    /// The first page in the navigator.
    private var tile: NSObject? { labelled("Page 1 of 1, current") ?? labelled("Page 1 of 2, current") }

    private func pickTheFirstPage() async throws {
        let select = try XCTUnwrap(tile?.accessibilityCustomActions?.first { $0.name == "Select" })
        XCTAssertTrue(select.actionHandler?(select) ?? false)
        await waitUntil(10) { self.labelled("Duplicate") != nil && self.card.flatMap { self.holder(in: $0.view) } is PageSelectionKeys.KeyHolder }
        await PagesOnScreen.pass(0.3)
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
