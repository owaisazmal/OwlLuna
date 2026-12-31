import SwiftData
import SwiftUI
import XCTest
@testable import OwlLuna

/// Find's bar: in one row where it has the room. Elsewhere its arrows stand on a board of their own, and what was found stays clear of both.
@MainActor
final class FindBarTests: XCTestCase {
    private typealias Place = FindBarLayout.Place

    override func setUp() async throws { PagesOnScreen.keepSettings(self) }

    // MARK: The bar

    /// The bar's parts as they are drawn. The field is red, the answer black, the arrows blue, Done green, and what tells the place magenta.
    private struct Drawn {
        let size: CGSize
        let place: Place?
        let field, done: CGRect
        let answer, arrows: CGRect?
    }

    /// Without an `answer` the bar holds the field and Done alone.
    private func draw(_ answer: String?, room: CGFloat, words: String = "No matches", textSize: CGFloat = 15, done: CGFloat = 65) throws -> Drawn {
        func said(_ text: String) -> some View { Text(text).font(.system(size: textSize, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 8) }
        let arrows = Color(red: 0, green: 0, blue: 1).frame(width: 89, height: 44)
        let bar = FindBarLayout {
            Color(red: 1, green: 0, blue: 0).frame(idealWidth: 190, maxWidth: .infinity).frame(height: 48)
            HStack(spacing: 0) {
                if let answer {
                    if !answer.isEmpty { said(answer) }
                    arrows
                }
            }
            Color(red: 0, green: 1, blue: 0).frame(width: done, height: 44)
            HStack(spacing: 0) {
                said(words)
                arrows
            }
            .hidden()
            Text(words).font(.system(size: textSize)).padding(.leading, 8).hidden()
            Color(red: 1, green: 0, blue: 1).frame(height: 1)
        }
        let renderer = ImageRenderer(content: bar.background(.white))
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(width: room, height: nil)
        let image = try XCTUnwrap(renderer.cgImage), pixels = bytes(of: image), width = image.width, height = image.height
        var boxes: [String: CGRect] = [:]
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4, isRed = pixels[i] > 128, isGreen = pixels[i + 1] > 128, isBlue = pixels[i + 2] > 128
                let part = switch (isRed, isGreen, isBlue) {
                case (true, false, false): "field"
                case (false, false, false): "answer"
                case (false, false, true): "arrows"
                case (false, true, false): "done"
                case (true, false, true): "place"
                default: ""
                }
                let pixel = CGRect(x: x, y: y, width: 1, height: 1)
                boxes[part] = boxes[part]?.union(pixel) ?? pixel
            }
        }
        return Drawn(size: CGSize(width: width, height: height), place: Place(rawValue: Int(boxes["place"]?.width ?? 0)),
                     field: try XCTUnwrap(boxes["field"]), done: try XCTUnwrap(boxes["done"]), answer: boxes["answer"], arrows: boxes["arrows"])
    }

    /// An image's pixels, four bytes each.
    private func bytes(of image: CGImage) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return bytes
    }

    func testTheBarIsInOneRowWhereTheLongestAnswerFits() throws {
        let empty = try draw("", room: 600), found = try draw("1 of 12", room: 600)
        XCTAssertEqual([empty.place, found.place], [.bar, .bar])
        XCTAssertEqual(empty.size, CGSize(width: 190 + 4 + 89 + 65, height: 48), "with nothing to say the arrows follow the field")
        XCTAssertEqual(try XCTUnwrap(empty.arrows).minX, empty.field.maxX + 4, accuracy: 1)
        let answer = try XCTUnwrap(found.answer), arrows = try XCTUnwrap(found.arrows)
        XCTAssertGreaterThan(answer.minX, found.field.maxX + 4)
        XCTAssertLessThan(answer.maxX, arrows.minX - 4, "the answer stands between the field and the arrows")
        XCTAssertEqual(arrows.midY, found.field.midY, accuracy: 1)
        XCTAssertEqual(answer.midY, found.field.midY, accuracy: 3)
        XCTAssertEqual(found.done.maxX, found.size.width, accuracy: 1)
    }

    /// The views around the bar may offer it the width it has just taken. Once it took that for the room it had, and the arrows went to their board on a wide screen.
    func testTheBarStaysInOneRowWhenOfferedTheWidthItHasTaken() throws {
        for answer in ["", "1 of 12", nil] {
            let bar = try draw(answer, room: 600), again = try draw(answer, room: bar.size.width), what = answer ?? "not told its place"
            XCTAssertEqual([bar.place, again.place], [.bar, .bar], what)
            XCTAssertEqual(again.size, bar.size, what)
            XCTAssertNotEqual(try draw(answer, room: bar.size.width - 2).place, .bar, what)
        }
    }

    func testElsewhereTheFieldAndDoneFillOneRow() throws {
        // What the bar has on screens 320, 375, 402 and 440 points wide.
        let cases: [(room: CGFloat, words: String, place: Place)] = [
            (292, "No matches", .board), (347, "No matches", .field), (347, "Sin coincidencias", .board), (374, "Sin coincidencias", .field), (412, "Sin coincidencias", .field)]
        for (room, words, place) in cases {
            let bar = try draw(nil, room: room, words: words), what = "\(words) in \(room)"
            XCTAssertEqual(bar.size, CGSize(width: room, height: 48), what)
            XCTAssertEqual(bar.field.minX, 0, what)
            XCTAssertEqual(bar.field.maxX, bar.done.minX - 4, accuracy: 1, "\(what): the field has all that Done leaves")
            XCTAssertEqual(bar.done.maxX, room, accuracy: 1, what)
            XCTAssertEqual(bar.place, place, "\(what): the typed word keeps about 80 points beside them")
        }
    }

    /// "Terminé" at the largest text size on a zoomed iPhone SE.
    func testDoneHasARowWhereItWouldLeaveTheTypedWordTooLittle() throws {
        let bar = try draw(nil, room: 292, words: "Aucun résultat", textSize: 45, done: 210)
        XCTAssertEqual(bar.size.width, 292, accuracy: 1)
        XCTAssertEqual(bar.field.width, 288, accuracy: 1)
        XCTAssertGreaterThanOrEqual(bar.done.minY, bar.field.maxY)
        XCTAssertEqual(bar.done.maxX, 292, accuracy: 1)
        XCTAssertEqual(bar.place, .board)
    }

    /// At the largest text sizes the way to clear the field was drawn larger than its 44 points, out over the edge.
    func testTheWayToClearTheFieldStaysInsideIt() throws {
        struct Field: View {
            @FocusState private var isFocused: Bool
            var body: some View { OwlLunaSearchField("Find in Notebook", text: .constant("cells"), capsTextSize: false, focus: $isFocused) }
        }
        let image = try XCTUnwrap(ImageRenderer(content: Field().frame(width: 200).padding(20).background(.white).dynamicTypeSize(.accessibility5)).cgImage)
        let pixels = bytes(of: image), middle = (image.height / 2 * image.width + 220 - 22) * 4
        XCTAssertLessThan(pixels[middle], 160, "the cross is drawn")
        for y in 0..<image.height {
            for x in 221..<image.width where pixels[(y * image.width + x) * 4] < 250 { return XCTFail("something is drawn \(x - 220) points past the field") }
        }
    }

    // MARK: What it says

    /// Typed notes, a line to a box.
    private func notes(_ pages: [[(line: String, y: CGFloat)]]) async throws -> NotebookDocument {
        try await PagesOnScreen.document(self, pages.map { lines in
            var page = PagesOnScreen.letter
            page.items = lines.map { PageItem(content: .text(TextBox(string: $0.line)), center: CGPoint(x: 220, y: $0.y), size: CGSize(width: 300, height: 24)) }
            return page
        })
    }

    func testTheAnswerStandsUntilTheNextSearchHasOne() async throws {
        let document = try await notes([[("All living things are made of cells.", 100)], [("Red blood cells carry oxygen.", 100)], []])
        let finder = NotebookFinder(document: document)
        finder.delay = .zero
        var said: [FindAnswer?] = []
        finder.onChange = { said.append(finder.answer) }
        func search(_ word: String) async {
            said = []
            finder.search(word)
            said.append(finder.answer)
            await waitUntil { !finder.isSearching }
        }
        await search("cells")
        XCTAssertNil(said.first ?? nil, "nothing is said before the first search has something to say")
        XCTAssertEqual(finder.answer, FindAnswer(position: 1, count: 2))
        finder.step(1)
        XCTAssertEqual(finder.answer, FindAnswer(position: 2, count: 2))

        await search("cell")
        XCTAssertTrue(said.allSatisfy { ($0?.count ?? 0) > 0 }, "a letter fewer and the arrows never go: \(said)")
        XCTAssertEqual(finder.answer, FindAnswer(position: 1, count: 2))
        await search("yeast")
        XCTAssertTrue(said.allSatisfy { $0 == FindAnswer(position: 1, count: 2) }, "what was found stands until the search has ended: \(said)")
        XCTAssertEqual(finder.answer, FindAnswer(position: 0, count: 0))
        await search("yeasts")
        XCTAssertTrue(said.allSatisfy { $0 == FindAnswer(position: 0, count: 0) }, "a letter more and it doesn't blink: \(said)")
        finder.clear()
        XCTAssertNil(finder.answer)
    }

    /// The whole editor, at a phone's width and at an iPad's.
    func testTheArrowsHaveABoardOnlyWhereTheBarHasNoRoomForThem() async throws {
        let document = try await notes([[("All living things are made of cells.", 100)], [("Red blood cells carry oxygen.", 100)]]), schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let root = document.package.root
        var shown: EditorSession?
        let editor = UIHostingController(rootView: EditorView(document: document, shown: { shown = $0 }) {}
            .environment(LibraryStore(root: root, context: container.mainContext)).environment(FlashcardLibrary(root: root)).environment(EditorWindow()))
        let window = try PagesOnScreen.window(self, editor, size: CGSize(width: 402, height: 874))
        addTeardownBlock { @MainActor in
            window.rootViewController = nil
            _ = container
        }
        await waitUntil { shown != nil && document.inkObserver != nil }
        let session = try XCTUnwrap(shown), finder = session.finder
        finder.delay = .zero
        session.enter(.finding)
        for (width, isNarrow) in [(CGFloat(402), true), (744, false), (402, true)] {
            window.frame.size.width = width
            await waitUntil(10) { (session.findPlace != .bar) == isNarrow }
            XCTAssertEqual(session.findPlace != .bar, isNarrow, "\(width) points wide")
            finder.search("cells")
            await waitUntil(10) { !finder.isSearching && (session.findStepsHeight > 0 || !isNarrow) }
            XCTAssertEqual(finder.answer?.count, 2)
            XCTAssertEqual(session.showsFindSteps, isNarrow, "\(width) points wide: found")
            if isNarrow { XCTAssertEqual(session.findStepsHeight, FindSteps.height, accuracy: 0.5, "as tall as the pages take it to be before it is out") }
            finder.search("yeast")
            await waitUntil(10) { !finder.isSearching }
            // Beside a folded iPhone Duo's rail the field has no room for the words.
            XCTAssertEqual(session.showsFindSteps, session.findPlace == .board, "\(width) points wide: with nothing found the board is out only to say so")
        }
        session.findPlace = .field
        XCTAssertFalse(session.showsFindSteps)
        session.findPlace = .board
        XCTAssertTrue(session.showsFindSteps, "where the field has no room for the words, the board says them")
        session.enter(.writing)
        XCTAssertFalse(session.showsFindSteps)
        await waitUntil(5) { session.findStepsHeight == 0 }
        XCTAssertEqual(session.findStepsHeight, 0, "the pages hear that both boards are gone")
    }

    // MARK: The pages under it

    /// A notebook's pages on an iPhone's screen with Find open and its arrows on their board.
    private func find(in document: NotebookDocument, flow: PageFlow = .continuous) async throws -> PagesOnScreen {
        let shown = try await PagesOnScreen.show(self, document, flow: flow, size: CGSize(width: 402, height: 874))
        shown.session.findPlace = .field
        shown.session.findStepsHeight = FindSteps.height
        return shown
    }

    /// Tells the pages of a keyboard that covers `height` of their foot.
    private func putKeyboard(_ height: CGFloat, over shown: PagesOnScreen) throws {
        let view = try XCTUnwrap(shown.controller.view), screen = shown.window.screen
        let top = view.convert(CGPoint(x: 0, y: view.bounds.maxY - height), to: screen.coordinateSpace).y
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil,
                                        userInfo: [UIResponder.keyboardFrameEndUserInfoKey: NSValue(cgRect: CGRect(x: 0, y: top, width: 402, height: max(height, 300)))])
    }

    /// What the two boards leave of the view. The bar stands 8 points under the safe area, and the arrows' board 8 over the keyboard or the home indicator.
    private func room(_ shown: PagesOnScreen, keyboard: CGFloat) -> CGRect {
        let bounds = shown.controller.view.bounds, safe = shown.controller.view.safeAreaInsets, session = shown.session
        return bounds.inset(by: UIEdgeInsets(top: safe.top + 8 + FindBarLayout.row + session.findBarDrop, left: 0,
                                             bottom: max(keyboard, safe.bottom) + 8 + session.findStepsHeight, right: 0))
    }

    private func match(_ shown: PagesOnScreen, page: Int, y: CGFloat) -> FindMatch {
        FindMatch(pageID: shown.document.pages[page].id, page: page, rect: CGRect(x: 72, y: y, width: 120, height: 24))
    }

    /// Where a match is in the view.
    private func place(of match: FindMatch, in shown: PagesOnScreen) throws -> CGRect {
        let page = try shown.frame(ofPage: match.page), scale = page.width / PageSize.letter.points.width
        return CGRect(x: page.minX + match.rect.minX * scale, y: page.minY + match.rect.minY * scale, width: match.rect.width * scale, height: match.rect.height * scale)
    }

    func testWhatWasFoundIsNeverUnderEitherBoard() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        for flow in PageFlow.allCases {
            // At the usual text size, and at the largest with Done in a row of its own.
            for (drop, height) in [(CGFloat(0), FindSteps.height), (103, 120)] {
                let shown = try await find(in: document, flow: flow), session = shown.session
                session.enter(.finding)
                (session.findBarDrop, session.findStepsHeight) = (drop, height)
                // The first line of the first page, one halfway down the next and the last line of the last, there and back.
                let found = [(0, 4), (1, 380), (2, 764)].map { match(shown, page: $0.0, y: $0.1) }
                for keyboard: CGFloat in [0, 336] {
                    try putKeyboard(keyboard, over: shown)
                    for match in found + found.reversed().dropFirst() {
                        shown.controller.showFind(found, current: match)
                        let what = "\(flow.rawValue), \(drop) lower, keyboard \(keyboard), page \(match.page + 1)"
                        var isClear = false
                        await waitUntil(5) {
                            isClear = !shown.scroll.isScrollAnimating && (try? place(of: match, in: shown)).map(room(shown, keyboard: keyboard).contains) == true
                            return isClear
                        }
                        XCTAssertTrue(isClear, "\(what): \((try? place(of: match, in: shown)) ?? .null) in \(room(shown, keyboard: keyboard))")
                    }
                }
            }
        }
    }

    func testTheLastLinesScrollClearOfTheArrows() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter, PagesOnScreen.letter])
        let shown = try await find(in: document), scroll = shown.scroll
        shown.session.enter(.finding)
        for keyboard: CGFloat in [0, 336] {
            try putKeyboard(keyboard, over: shown)
            shown.session.go(to: 1, animated: false)
            scroll.contentOffset.y = scroll.contentSize.height + scroll.contentInset.bottom - scroll.bounds.height
            XCTAssertLessThanOrEqual(try shown.frame(ofPage: 1).maxY, room(shown, keyboard: keyboard).maxY, "keyboard \(keyboard)")
        }
    }

    func testTheMatchStaysInSightAsTheKeyboardComesAndOneScrolledAwayFromIsLeft() async throws {
        let document = try await PagesOnScreen.document(self, (0..<6).map { _ in PagesOnScreen.letter })
        let shown = try await find(in: document), found = match(shown, page: 0, y: 764)
        shown.session.enter(.finding)
        try putKeyboard(0, over: shown)
        shown.controller.showFind([found], current: found)
        await waitUntil(5) { !shown.scroll.isScrollAnimating }
        XCTAssertGreaterThan(try place(of: found, in: shown).maxY, room(shown, keyboard: 336).maxY, "where the keyboard will be")
        try putKeyboard(336, over: shown)
        try await waitUntil(5) { try !shown.scroll.isScrollAnimating && room(shown, keyboard: 336).contains(place(of: found, in: shown)) }
        XCTAssertTrue(room(shown, keyboard: 336).contains(try place(of: found, in: shown)))

        shown.session.go(to: 3, animated: false)
        let offset = shown.scroll.contentOffset
        try putKeyboard(0, over: shown)
        await PagesOnScreen.pass(0.4)
        XCTAssertEqual(shown.scroll.contentOffset.y, offset.y, accuracy: 1, "the reader has gone on")
    }

    func testThePagesStartLowerOnlyOnceSomethingWasFoundBehindTheBar() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await find(in: document), enter = shown.putUnderABar()
        func top() throws -> CGFloat { shown.controller.view.frame.minY + (try shown.frame(ofPage: 0)).minY }
        func show(_ y: CGFloat) async throws -> CGFloat {
            let found = match(shown, page: 0, y: y)
            shown.controller.showFind([found], current: found)
            await PagesOnScreen.pass(0.1)
            await waitUntil(5) { !shown.scroll.isScrollAnimating }
            return try top()
        }
        await enter(.writing)
        shown.scroll.contentOffset.y = -shown.scroll.contentInset.top
        let writing = try top()
        await enter(.focus)
        let bare = try top()
        await enter(.finding)
        XCTAssertEqual(try top(), bare, accuracy: 1, "Find's bar moves nothing as it opens")
        let further = try await show(300)
        XCTAssertEqual(further, bare, accuracy: 1, "nor as something is found in plain sight")
        let first = try await show(4)
        XCTAssertEqual(first, bare + 60, accuracy: 1, "the first lines are brought out from behind it")
        let again = try await show(300)
        XCTAssertEqual(again, bare + 60, accuracy: 1, "and the page doesn't go back and forth between two matches")

        await enter(.writing)
        XCTAssertEqual(try top(), writing, accuracy: 1, "with the app's bar the pages are back where they were")
        await enter(.finding)
        XCTAssertEqual(try top(), bare, accuracy: 1, "and Find opens as it did the first time")
        await enter(.focus)
        XCTAssertEqual(try top(), bare, accuracy: 1)
    }

    func testTurningOnceFindHasGoneToTheVeryTopKeepsThePagesThere() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await find(in: document), session = shown.session, first = match(shown, page: 0, y: 4)
        session.go(to: 1, animated: false)
        session.enter(.finding)
        shown.controller.showFind([first], current: first)
        await PagesOnScreen.pass(0.1)
        await waitUntil(5) { !shown.scroll.isScrollAnimating }
        session.enter(.writing)
        (session.findBarDrop, session.findStepsHeight) = (0, 0)
        await PagesOnScreen.pass(0.5)
        for size in [CGSize(width: 874, height: 402), CGSize(width: 402, height: 874)] {
            await shown.resize(to: size)
            XCTAssertEqual(shown.scroll.contentOffset.y, -shown.scroll.contentInset.top, accuracy: 1, "\(size.width) points wide")
        }
    }

    func testTheRoomIsGivenBackWhereTheAppsBarStaysAway() async throws {
        let document = try await PagesOnScreen.document(self, (0..<3).map { _ in PagesOnScreen.letter })
        let shown = try await find(in: document), session = shown.session
        // At the usual text size the bar is in one row all along, and only the arrows' board tells.
        for (next, drop) in [(EditorMode.focus, CGFloat(36)), (.focus, 0), (.presenting, 36), (.presenting, 0)] {
            session.enter(.focus)
            session.go(to: 0, animated: false)
            session.enter(next)
            let before = try shown.frame(ofPage: 0)
            session.enter(.finding)
            (session.findBarDrop, session.findStepsHeight) = (drop, FindSteps.height)
            let found = match(shown, page: 0, y: 4), lower = 59 + drop + shown.controller.view.safeAreaInsets.top
            shown.controller.showFind([found], current: found)
            await waitUntil(5) { shown.scroll.contentInset.top > lower }
            XCTAssertGreaterThan(shown.scroll.contentInset.top, lower, "\(next), \(drop) lower")
            session.enter(next)
            (session.findBarDrop, session.findStepsHeight) = (0, 0)
            try await waitUntil(5) { try abs(shown.frame(ofPage: 0).minY - before.minY) < 1 }
            let after = try shown.frame(ofPage: 0)
            XCTAssertEqual(after.minY, before.minY, accuracy: 1, "\(next), \(drop) lower")
            XCTAssertEqual(after.width, before.width, accuracy: 1, "\(next), \(drop) lower: the page is as large as before")
        }
    }
}
