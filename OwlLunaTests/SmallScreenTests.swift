import SwiftData
import SwiftUI
import XCTest
@testable import OwlLuna

/// The editor where there is little room: on an iPhone, and on an iPhone Duo that is folded.
@MainActor
final class SmallScreenTests: XCTestCase {
    /// The column a folded iPhone Duo keeps for the bar, which goes and comes back as the phone is turned.
    @Observable
    final class Column {
        var bar: VerticalBar?

        init(_ bar: VerticalBar? = nil) { self.bar = bar }
    }

    private struct Screen: View {
        let column: Column
        let editor: EditorView

        var body: some View { editor.environment(\.verticalBar, column.bar) }
    }

    private static let upright = VerticalBar(edge: .trailing, width: 84, margin: 24, top: 174, bottom: 34)
    /// On its side the camera is above the column, or below it.
    private static let turnedLeft = VerticalBar(edge: .leading, width: 84, margin: 24, top: 82, bottom: 34)
    private static let turnedRight = VerticalBar(edge: .trailing, width: 84, margin: 24, top: 3, bottom: 82)

    private func showEditor(_ size: CGSize, board: Bool = false, textSize: UIContentSizeCategory = .large,
                            column: Column = Column(), language: Locale = .current, editors: EditorWindow = EditorWindow()) async throws -> (window: UIWindow, session: EditorSession) {
        let root = temporaryRoot(self), paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), schema = LibraryIndex.schema
        var manifest = NotebookManifest(title: "Small", defaults: paper, pages: [board ? .board(template: .dotted, color: .white) : paper.newPage()])
        manifest.cover.cloth = .tomato
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let document = try await NotebookDocument.open(manifest.id, root: root)
        var session: EditorSession?
        let screen = Screen(column: column, editor: EditorView(document: document, shown: { session = $0 }) {})
        let host = UIHostingController(rootView: screen
            .environment(LibraryStore(root: root, context: container.mainContext)).environment(FlashcardLibrary(root: root)).environment(editors)
            .environment(\.editorPaneWidth, size.width).environment(\.locale, language))
        let window = try PagesOnScreen.window(self, host, size: size)
        window.traitOverrides.preferredContentSizeCategory = textSize
        // An iPhone on its side.
        if size.height < 420 { window.traitOverrides.verticalSizeClass = .compact }
        // The pages keep out of the column by the window's safe area, which only an iPhone Duo has there.
        if let bar = column.bar {
            let safe = window.safeAreaInsets, isLeft = bar.edge == .leading
            host.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: isLeft ? max(bar.width - safe.left, 0) : 0, bottom: 0, right: isLeft ? 0 : max(bar.width - safe.right, 0))
        }
        addTeardownBlock { @MainActor in
            window.rootViewController = nil
            _ = container
        }
        await waitUntil { document.inkObserver != nil && (session?.openBoard != nil) == board }
        return (window, try XCTUnwrap(session, "the editor is on screen"))
    }

    /// An editor on a folded iPhone Duo has that phone's own column beside it whatever its size, and its screen can't be turned from here.
    private func skipOnAFoldedDuo() throws {
        try XCTSkipIf(isAFoldedDuo, "a folded iPhone Duo can't stand in for other phones, nor for itself on its side")
    }

    /// What an iPhone Duo leaves the page of its width: folded beside the system's column, and opened beside the editor's pages.
    private static let folded: CGFloat = 382, opened: CGFloat = 537

    /// The editor on an upright phone with this much room across.
    private func showPhone(_ room: CGFloat, textSize: UIContentSizeCategory, language: Locale = .current,
                           editors: EditorWindow = EditorWindow()) async throws -> (window: UIWindow, session: EditorSession) {
        let size = room == Self.folded ? CGSize(width: 466, height: 678) : room == Self.opened ? CGSize(width: 669, height: 951) : CGSize(width: room, height: 780)
        let shown = try await showEditor(size, textSize: textSize, column: Column(room == Self.folded ? Self.upright : nil), language: language, editors: editors)
        if room == Self.opened { shown.window.traitOverrides.horizontalSizeClass = .regular }
        return shown
    }

    /// The phones a test can play where it runs. Only an iPhone has the column of pages.
    private func phones<T>(_ ordinary: [(CGFloat, T)], onADuo: [T]) -> [(CGFloat, T)] {
        let folded = onADuo.map { (Self.folded, $0) }
        return isAFoldedDuo ? folded : ordinary + folded + (Device.isPhone ? onADuo.map { (Self.opened, $0) } : [])
    }

    /// The system's column is beside whatever a test shows there.
    private var isAFoldedDuo: Bool {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first.flatMap(VerticalBarReader.bar(in:)) != nil
    }

    /// A window or a view as it is drawn.
    private struct Picture {
        let width: Int, height: Int
        private var pixels: [UInt8]

        init(_ image: CGImage) {
            (width, height) = (image.width, image.height)
            pixels = [UInt8](repeating: 0, count: width * height * 4)
            CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        /// A pixel to the point.
        @MainActor
        init?(_ window: UIWindow) {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            guard let image = image.cgImage else { return nil }
            self.init(image)
        }

        private func value(_ x: Int, _ y: Int, _ channel: Int) -> Int { Int(pixels[(y * width + x) * 4 + channel]) }

        func isBlue(_ x: Int, _ y: Int) -> Bool { value(x, y, 2) > value(x, y, 0) + 60 && value(x, y, 2) > value(x, y, 1) + 40 }
        func isRed(_ x: Int, _ y: Int) -> Bool { value(x, y, 0) > 200 && value(x, y, 1) < 90 && value(x, y, 2) < 90 }
        func isInk(_ x: Int, _ y: Int) -> Bool { value(x, y, 3) > 100 && value(x, y, 0) < 130 && value(x, y, 1) < 130 && value(x, y, 2) < 130 }

        func isLike(_ x: Int, _ y: Int, _ otherX: Int, _ otherY: Int) -> Bool {
            (0..<3).allSatisfy { abs(value(x, y, $0) - value(otherX, otherY, $0)) <= 24 }
        }
    }

    private func naturalSize(_ view: some View, _ textSize: UIContentSizeCategory) -> CGSize {
        UIHostingController(rootView: view.dynamicTypeSize(DynamicTypeSize(textSize) ?? .large)).sizeThatFits(in: CGSize(width: 2000, height: 2000))
    }

    // MARK: The whiteboard's tip

    /// Where the tip's Got It is drawn, by its blue, and how wide the words of the button beside it are.
    private func tipButtons(in picture: Picture) -> (done: CGRect, words: CGFloat) {
        var done = CGRect.zero
        for y in 0..<picture.height {
            var start: Int?
            for x in 0...picture.width {
                if x < picture.width, picture.isBlue(x, y) {
                    start = start ?? x
                } else if let from = start {
                    if CGFloat(x - from) > done.width { done = CGRect(x: from, y: y, width: x - from, height: 1) }
                    start = nil
                }
            }
        }
        // Down its edge, where its words don't break the blue.
        while Int(done.maxY) < picture.height, picture.isBlue(Int(done.minX) + 5, Int(done.maxY)) { done.size.height += 1 }
        var words: ClosedRange<Int>?
        for y in Int(done.minY)..<Int(done.maxY) {
            for x in 0..<max(Int(done.minX) - 4, 0) where picture.isInk(x, y) { words = min(words?.lowerBound ?? x, x)...max(words?.upperBound ?? x, x) }
        }
        return (done, words.map { CGFloat($0.upperBound - $0.lowerBound + 1) } ?? 0)
    }

    /// Kept clear of the ribbons at both sides, the tip was once so narrow on an iPhone that its two buttons read "…".
    func testTheFirstWhiteboardsTipShowsItsButtonsWhole() async throws {
        try skipOnAFoldedDuo()
        let seen = UserDefaults.standard.object(forKey: SettingsKey.whiteboardTipSeen)
        UserDefaults.standard.set(false, forKey: SettingsKey.whiteboardTipSeen)
        addTeardownBlock { UserDefaults.standard.set(seen, forKey: SettingsKey.whiteboardTipSeen) }
        let english = Locale(identifier: "en"), french = Locale(identifier: "fr")
        let screens: [(size: CGSize, column: VerticalBar?)] = [(CGSize(width: 375, height: 667), nil), (CGSize(width: 402, height: 874), nil), (CGSize(width: 440, height: 956), nil),
                                                              (CGSize(width: 667, height: 375), nil), (CGSize(width: 466, height: 678), Self.upright), (CGSize(width: 678, height: 466), Self.turnedLeft),
                                                              // Half of a 13-inch iPad and less, with the ribbons at both sides.
                                                              (CGSize(width: 640, height: 834), nil)]
        // At the largest text size the longer words of French had too little room even on a whole iPad.
        let wide: [(size: CGSize, column: VerticalBar?)] = [(CGSize(width: 834, height: 1194), nil), (CGSize(width: 700, height: 834), nil)]
        for (textSize, language, screens) in [(UIContentSizeCategory.large, english, screens), (.accessibilityExtraExtraExtraLarge, english, screens),
                                              (.accessibilityExtraExtraExtraLarge, french, wide)] {
            for screen in screens {
                // An iPhone on its side has its text no larger than a bar's.
                let isLargest = textSize.isAccessibilityCategory, drawn = isLargest && screen.size.height < 420 ? .extraExtraExtraLarge : textSize
                // Its cloth is 10 points less tall than the button, and has round corners.
                let done = naturalSize(Button("Got It") {}.buttonStyle(.owlLuna(.primary, compact: true)).environment(\.locale, language), drawn)
                let words = naturalSize(Text("What the Buttons Do").font(.system(.subheadline, weight: .medium)).environment(\.locale, language), drawn).width
                let window = try await showEditor(screen.size, board: true, textSize: textSize, column: Column(screen.column), language: language).window
                var shown = (done: CGRect.zero, words: CGFloat(0))
                func isWhole() -> Bool {
                    // At the largest sizes the buttons stand one above the other.
                    shown.done.width >= done.width - 2 && shown.done.height >= done.height - 16 && (isLargest || shown.words >= words * 0.9)
                }
                await waitUntil(20, every: 0.2) {
                    if let picture = Picture(window) { shown = tipButtons(in: picture) }
                    return isWhole()
                }
                XCTAssertTrue(isWhole(), "\(Int(screen.size.width)) points wide at \(textSize.rawValue) in \(language.identifier): Got It is \(shown.done) of \(done), the words beside it \(shown.words) of \(words)")
            }
        }
    }

    // MARK: The bar over something selected

    /// The bar stands in the middle, and in a narrow pane it once covered the bookmark and part of the page number.
    func testTheRibbonsGiveWayToTheBarOverSomethingSelectedWhereItReachesThem() async throws {
        let largest = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        // On its side an iPhone has room for both, but not at the largest text size. An iPad's pane that wide stays as it is.
        let screens: [(size: CGSize, textSize: UIContentSizeCategory, givesWay: Bool)] = [
            (CGSize(width: 375, height: 780), .large, true), (CGSize(width: 402, height: 780), .large, true), (CGSize(width: 440, height: 780), .large, true),
            (CGSize(width: 667, height: 375), .large, false), (CGSize(width: 667, height: 375), largest, Device.isPhone), (CGSize(width: 834, height: 780), .large, false),
        ]
        for (size, textSize, givesWay) in screens {
            let (window, session) = try await showEditor(size, textSize: textSize), name = "\(Int(size.width)) points wide at \(textSize.rawValue)"
            // The tray's hold is for sliding it, and Undo's follows the finger.
            func holds(_ view: UIView) -> [HoldProbe.HoldView] { ((view as? HoldProbe.HoldView).map { [$0] } ?? []) + view.subviews.flatMap(holds) }
            func showsRibbons() -> Bool { holds(window).contains { !$0.draggable && $0.followed == nil && $0.window === window } }
            await waitUntil { showsRibbons() }
            XCTAssertTrue(showsRibbons(), name)
            for (item, content) in [("a text box", PageItem.Content.text(TextBox(string: "Mitochondria"))), ("a sticker", .sticker(Sticker.noteYellow.rawValue))] {
                session.addItem(content, size: CGSize(width: 200, height: 40))
                XCTAssertNotNil(session.selection)
                await waitUntil(givesWay ? 20 : 1) { !showsRibbons() }
                XCTAssertEqual(showsRibbons(), !givesWay, "\(name) with \(item) selected")
                session.canvas?.select(nil)
                await waitUntil { showsRibbons() }
                XCTAssertTrue(showsRibbons(), "\(name) once nothing is selected")
            }
        }
    }

    /// At the largest text size Done alone made them wider than an iPhone. Select Ink's words did at the usual size, in French and Spanish.
    func testTheBarsOverThePageFitAnIPhonesScreen() async throws {
        try OnScreen.read(self)
        let picture = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30)).image { UIColor.red.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 40, height: 30)) }
        let kinds: [(name: String, content: PageItem.Content)] = [
            ("a text box", .text(TextBox(string: "Mitochondria"))), ("a sticker", .sticker(Sticker.noteYellow.rawValue)),
            ("tape", .tape(TapeColor.allCases[0])), ("a voice note", .voice(VoiceNote(file: "missing.m4a", duration: 3))),
        ]
        // These two have the longest words in the bars.
        for (width, language) in phones([(375, "fr"), (402, "fr"), (402, "de")], onADuo: ["fr"]) {
            for textSize in [UIContentSizeCategory.extraExtraExtraLarge, .accessibilityExtraExtraExtraLarge] {
                let (window, session) = try await showPhone(width, textSize: textSize, language: Locale(identifier: language))
                // Outside Writing the column of pages goes, and the page has an opened Duo's whole width.
                func check(_ bar: String, _ done: String, over what: String, writing: Bool = true) async throws {
                    let name = "over \(what) in \(language), \(Int(width)) points wide at \(textSize.rawValue)", room = writing || width != Self.opened ? width : window.bounds.width
                    await waitUntil(10) { OnScreen.places(in: window)[bar] != nil }
                    await PagesOnScreen.pass(0.3)
                    let places = OnScreen.places(in: window), whole = try XCTUnwrap(places[bar], name), out = try XCTUnwrap(places[done], name)
                    XCTAssertGreaterThanOrEqual(whole.minX, 4, name)
                    XCTAssertLessThanOrEqual(whole.maxX, room - 4, name)
                    XCTAssertGreaterThanOrEqual(out.height, 43.5, "\(name): Done is as easy to hit")
                    XCTAssertLessThanOrEqual(out.maxX, whole.maxX + 0.5, name)
                }
                for (what, content) in kinds {
                    session.addItem(content, size: CGSize(width: 200, height: 40))
                    try await check("editor.arrange.bar", "editor.arrange.done", over: what)
                    session.canvas?.select(nil)
                    await waitUntil(10) { OnScreen.places(in: window)["editor.arrange.bar"] == nil }
                }
                try await session.addPicture(picture)
                session.canvas?.beginCrop()
                try await check("editor.crop.bar", "editor.crop.done", over: "a picture being cropped")
                session.canvas?.endCrop(keeping: false)
                session.canvas?.select(nil)
                session.canKeepHeldLoop = true
                session.inkSelectionCount = 12
                try await check("editor.ink.bar", "editor.ink.done", over: "ink with a circle held round it")
                session.canKeepHeldLoop = false
                session.inkSelectionCount = 0
                session.enter(.selecting)
                try await check("editor.ink.bar", "editor.ink.done", over: "a page with no ink selected", writing: false)
                let package = session.document.package, talk = RecordingEntry(id: UUID(), file: "talk.wav", createdAt: .now, duration: 4)
                try FileManager.default.createDirectory(at: package.assetsDirectory, withIntermediateDirectories: true)
                try ReplaySeed.silence(seconds: 4).write(to: package.assetURL(talk.file))
                session.document.addRecording(talk)
                let began = await session.beginReplay(talk)
                XCTAssertTrue(began)
                try await check("editor.replay.bar", "editor.replay.done", over: "a recording being replayed", writing: false)
                session.enter(.presenting)
                try await check("editor.present.bar", "editor.present.done", over: "a page being presented", writing: false)
                window.rootViewController = nil
            }
        }
    }

    /// A tray at a side of an upright iPhone leaves tape's bar too little room beside it, and Done stood half past the edge of the screen.
    func testABarWithNoRoomBesideATrayAtASideLeansOverItsLane() async throws {
        try skipOnAFoldedDuo()
        try OnScreen.read(self)
        let was = Toolbox.shared.edge
        addTeardownBlock { @MainActor in Toolbox.shared.setEdge(was) }
        for (edge, textSize) in [(TrayEdge.leading, UIContentSizeCategory.large), (.trailing, .accessibilityExtraExtraExtraLarge)] {
            Toolbox.shared.setEdge(edge)
            for width in [375, 402] as [CGFloat] {
                let (window, session) = try await showEditor(CGSize(width: width, height: 780), textSize: textSize, language: Locale(identifier: "fr"))
                session.addItem(.tape(TapeColor.allCases[0]), size: CGSize(width: 200, height: 40))
                await waitUntil(10) { OnScreen.places(in: window)["editor.arrange.done"] != nil }
                await PagesOnScreen.pass(0.3)
                let name = "\(Int(width)) points wide, the tray \(edge.rawValue)", bar = try XCTUnwrap(OnScreen.places(in: window)["editor.arrange.bar"], name)
                XCTAssertGreaterThan(bar.width, width - ToolTray.lane, "\(name): it has no room beside the tray")
                XCTAssertGreaterThanOrEqual(bar.minX, 4, name)
                XCTAssertLessThanOrEqual(bar.maxX, width - 4, name)
                XCTAssertLessThanOrEqual(edge == .leading ? width - bar.maxX : bar.minX, 9, "\(name): it leans no further than it has to")
                window.rootViewController = nil
            }
        }
    }

    /// A turn of the phone gives the bar another size, and what was open on it stays as it was.
    func testANameBeingTypedStaysAsAnIPhoneIsTurned() async throws {
        try OnScreen.read(self)
        let (window, session) = try await showEditor(CGSize(width: 402, height: 780), textSize: .accessibilityExtraExtraExtraLarge, language: Locale(identifier: "fr"))
        func bar() -> CGFloat { OnScreen.places(in: window)["editor.arrange.bar"]?.width ?? 0 }
        func field(in root: UIView) -> UITextField? { root as? UITextField ?? root.subviews.lazy.compactMap { field(in: $0) }.first }
        func notice() -> UITextField? { window.rootViewController?.presentedViewController?.viewIfLoaded.flatMap(field(in:)) }
        session.addItem(.voice(VoiceNote(file: "missing.m4a", duration: 3)), size: CGSize(width: 200, height: 40))
        await waitUntil(10) { bar() > 0 }
        await PagesOnScreen.pass(0.4)
        let upright = bar()
        XCTAssertTrue(OnScreen.press("editor.arrange.rename", in: window))
        await waitUntil(10) { notice() != nil }
        let name = try XCTUnwrap(notice(), "its name is asked for")
        name.text = "Lecture"
        name.sendActions(for: .editingChanged)
        for (size, turned) in [(CGSize(width: 780, height: 402), true), (CGSize(width: 402, height: 780), false)] {
            window.frame.size = size
            await PagesOnScreen.pass(0.8)
            XCTAssertTrue(notice() === name, "it is still asked for, \(turned ? "on its side" : "upright again")")
            XCTAssertEqual(notice()?.text, "Lecture")
            if turned { XCTAssertGreaterThan(bar(), upright + 10, "the bar behind it is as large as it wants to be") } else { XCTAssertEqual(bar(), upright, accuracy: 1) }
        }
    }

    /// The bars covered it on an iPhone.
    func testTheWayOutOfFocusModeStaysClearOfTheBars() async throws {
        try OnScreen.read(self)
        let largest = UIContentSizeCategory.accessibilityExtraExtraExtraLarge, exit = "editor.focus.exit"
        for (width, textSize) in [(375, .large), (402, .large), (440, .large), (402, largest), (834, .large)] as [(CGFloat, UIContentSizeCategory)] {
            let (window, session) = try await showEditor(CGSize(width: width, height: 780), textSize: textSize)
            session.enter(.focus)
            await waitUntil(10) { OnScreen.places(in: window)[exit] != nil }
            await PagesOnScreen.pass(0.4)
            let before = try XCTUnwrap(OnScreen.places(in: window)[exit])
            for bar in ["editor.arrange.bar", "editor.ink.bar"] {
                let name = "\(bar), \(Int(width)) points wide at \(textSize.rawValue)"
                if bar == "editor.ink.bar" { session.inkSelectionCount = 2 } else { session.addItem(.text(TextBox(string: "Mitochondria")), size: CGSize(width: 200, height: 40)) }
                await waitUntil(10) { OnScreen.places(in: window)[bar] != nil }
                await PagesOnScreen.pass(0.4)
                let places = OnScreen.places(in: window), shown = try XCTUnwrap(places[bar], name), out = try XCTUnwrap(places[exit], "\(name): it stays in reach")
                XCTAssertFalse(out.insetBy(dx: -4, dy: -4).intersects(shown), "\(name): \(out) and \(shown)")
                XCTAssertTrue(window.bounds.contains(out), name)
                if width > 800 { XCTAssertEqual(out, before, "\(name): with room for both it stays where it is") }
                session.canvas?.select(nil)
                session.inkSelectionCount = 0
                await waitUntil(10) { OnScreen.places(in: window)[exit] == before }
                XCTAssertEqual(OnScreen.places(in: window)[exit], before, "\(name): afterwards it is back in its corner")
            }
            window.rootViewController = nil
        }
    }

    // MARK: The way back after a link

    /// On an iPhone it covered the bookmark, and with a long title it ran off both sides of the screen.
    func testTheWayBackAfterALinkKeepsClearOfTheCorner() async throws {
        try OnScreen.read(self)
        let largest = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        for (width, textSize) in phones([(375, .large), (402, .large), (402, largest), (834, .large)], onADuo: [UIContentSizeCategory.large, largest]) {
            let editors = EditorWindow(), (window, session) = try await showPhone(width, textSize: textSize, editors: editors)
            let document = session.document, first = document.pages[0].id
            func check(_ what: String, clearOf corner: [String]) async throws {
                let name = "\(what), \(Int(width)) points wide at \(textSize.rawValue)"
                await waitUntil(10) { OnScreen.places(in: window)["editor.link.back"] != nil && OnScreen.places(in: window)[corner[0]] != nil }
                await PagesOnScreen.pass(0.4)
                let places = OnScreen.places(in: window), back = try XCTUnwrap(places["editor.link.back"], name).union(try XCTUnwrap(places["Dismiss"], name))
                for thing in corner {
                    let place = try XCTUnwrap(places[thing], "\(name): \(thing)")
                    XCTAssertFalse(back.intersects(place), "\(name): \(back) and \(thing) at \(place)")
                }
                XCTAssertGreaterThanOrEqual(back.minX, 4, name)
                XCTAssertLessThanOrEqual(back.maxX, width - 4, name)
                XCTAssertGreaterThanOrEqual(back.height, 43.5, name)
                if width > 800 { XCTAssertEqual(back.midX, width / 2, accuracy: 1, "\(name): with room it stays in the middle") }
            }
            // An iPhone Duo has the page number over the page and no bookmark.
            let corner = [Self.folded, Self.opened].contains(width) ? ["editor.ribbon"] : ["editor.ribbon", "editor.bookmark"]
            session.addPage(after: 0)
            session.follow(PageLink(.page(first)), from: document.pages[1].id)
            try await check("to a page", clearOf: corner)
            session.enter(.focus)
            try await check("in Focus Mode", clearOf: ["editor.focus.exit"])
            session.enter(.writing)
            session.dismissLinkReturn()
            editors.linkReturn = NotebookReturn(origin: UUID(), page: first, title: "Organic Chemistry, Spring Term, Professor Lindqvist", destination: document.id)
            try await check("to a notebook with a long title", clearOf: corner)
            window.rootViewController = nil
        }
    }

    // MARK: The zoom window's title

    /// Beside its seven buttons an iPhone has little room for a title, which once took four lines there.
    func testTheZoomWindowsTitleTakesOneLineInANarrowPane() async throws {
        try skipOnAFoldedDuo()
        let document = try await PagesOnScreen.document(self, (0..<12).map { _ in PagesOnScreen.letter })
        PagesOnScreen.keepSettings(self)
        for (width, page) in [(375, 0), (402, 0), (402, 11), (440, 0), (440, 11), (834, 11)] as [(CGFloat, Int)] {
            let shown = try await PagesOnScreen.show(self, document, at: page, size: CGSize(width: width, height: 780))
            shown.session.setZoomWindow(true)
            let panel = try XCTUnwrap(shown.controller.view.subviews.lazy.compactMap { $0 as? ZoomWindowPanel }.first)
            panel.layoutIfNeeded()
            func labels(_ view: UIView) -> [UILabel] { ((view as? UILabel).map { [$0] } ?? []) + view.subviews.flatMap(labels) }
            let title = try XCTUnwrap(labels(panel).first { $0.accessibilityIdentifier == "zoom.title" }), name = "\(Int(width)), page \(page + 1)"
            let full = String(localized: "Zoom Window · Page \(page + 1)"), text = try XCTUnwrap(title.text)
            XCTAssertEqual(panel.barHeight(forWidth: width), ZoomWindowPanel.minimumBarHeight, "\(name): the row of buttons is no taller for it")
            XCTAssertLessThanOrEqual(text.size(withAttributes: [.font: title.font as Any]).width, title.bounds.width + 1, "\(name): \(text) fits on one line")
            XCTAssertTrue(full.hasSuffix(text) && text.contains((page + 1).formatted()), "\(name): \(text)")
            XCTAssertEqual(title.accessibilityLabel ?? text, full, "\(name): VoiceOver reads the whole title")
            if width > 620 { XCTAssertEqual(text, full, "with room it is shown whole") }
            // A long number at the largest text size is drawn smaller, not cut short.
            if width < 620 {
                shown.window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
                for number in [page + 1, 48, 148] {
                    let words = number.formatted()
                    panel.setTitle(full, shorter: [words])
                    panel.setNeedsLayout()
                    shown.window.layoutIfNeeded()
                    XCTAssertEqual(title.text, words, name)
                    XCTAssertGreaterThan(title.font.pointSize, 30, "\(name): the text has grown")
                    XCTAssertLessThanOrEqual(words.size(withAttributes: [.font: title.font as Any]).width * title.minimumScaleFactor, title.bounds.width + 1, "\(name): \(words) at the largest text size")
                }
            }
            shown.window.rootViewController = nil
        }
    }

    /// The window's height is taken before its title is set, so a taller row of buttons once cut the foot off the strip that is written in.
    func testTheZoomWindowsStripIsWholeAtTheLargestTextSize() async throws {
        let document = try await PagesOnScreen.document(self, [PagesOnScreen.letter])
        PagesOnScreen.keepSettings(self)
        // The last two are an iPhone on its side and one that is opened out.
        let sizes = [CGSize(width: 375, height: 603), CGSize(width: 402, height: 780), CGSize(width: 440, height: 860)]
            + (Device.isPhone ? [CGSize(width: 750, height: 340), CGSize(width: 669, height: 860)] : [])
        for textSize in [UIContentSizeCategory.large, .accessibilityLarge, .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge] {
            for size in sizes {
                let shown = try await PagesOnScreen.show(self, document, size: size)
                shown.window.traitOverrides.preferredContentSizeCategory = textSize
                shown.window.layoutIfNeeded()
                shown.session.setZoomWindow(true)
                let panel = try XCTUnwrap(shown.controller.view.subviews.lazy.compactMap { $0 as? ZoomWindowPanel }.first)
                shown.window.layoutIfNeeded()
                let canvas = try XCTUnwrap(panel.canvasArea.subviews.lazy.compactMap { $0 as? PageCanvasView }.first), name = "\(Int(size.width)) by \(Int(size.height)) at \(textSize.rawValue)"
                XCTAssertEqual(panel.canvasArea.frame.minY, ZoomWindowPanel.minimumBarHeight, accuracy: 0.5, "\(name): the row of buttons is no taller for its title")
                XCTAssertGreaterThan(canvas.frame.height, 100, name)
                XCTAssertLessThanOrEqual(canvas.frame.maxY, panel.canvasArea.bounds.maxY + 0.5, "\(name): the strip is whole")
                shown.window.rootViewController = nil
            }
        }
    }

    /// On an iPad the title can take several lines. The strip's foot was cut off for it as the window opened, and as it went on to a page whose number made another.
    func testTheZoomWindowsStripIsWholeUnderATitleOfSeveralLines() async throws {
        try XCTSkipIf(Device.isPhone, "an iPhone's is on one line")
        let document = try await PagesOnScreen.document(self, (0..<12).map { _ in PagesOnScreen.letter })
        PagesOnScreen.keepSettings(self)
        func title(_ page: Int) -> String { String(localized: "Zoom Window · Page \(page)") }
        func open(_ size: CGSize, _ textSize: UIContentSizeCategory, page: Int = 0) async throws -> (shown: PagesOnScreen, panel: ZoomWindowPanel) {
            let shown = try await PagesOnScreen.show(self, document, at: page, size: size)
            shown.window.traitOverrides.preferredContentSizeCategory = textSize
            shown.window.layoutIfNeeded()
            // As in the app, where the text size is the same for everything that is made.
            shown.controller.traitCollection.performAsCurrent { shown.session.setZoomWindow(true) }
            shown.window.layoutIfNeeded()
            return (shown, try XCTUnwrap(shown.controller.view.subviews.lazy.compactMap { $0 as? ZoomWindowPanel }.first))
        }
        func check(_ shown: PagesOnScreen, _ panel: ZoomWindowPanel, _ name: String) throws {
            let strip = min(max(shown.controller.view.bounds.height * 0.26, 170), 280) - ZoomWindowPanel.minimumBarHeight
            let canvas = try XCTUnwrap(panel.canvasArea.subviews.lazy.compactMap { $0 as? PageCanvasView }.first)
            XCTAssertEqual(panel.canvasArea.bounds.height, strip, accuracy: 1, name)
            XCTAssertLessThanOrEqual(canvas.frame.maxY, panel.canvasArea.bounds.maxY + 0.5, name)
            XCTAssertEqual(panel.frame.maxY, shown.controller.view.bounds.maxY, accuracy: 1, name)
            let pages = try XCTUnwrap(shown.controller.view.subviews.lazy.compactMap { $0 as? UIScrollView }.first)
            XCTAssertGreaterThanOrEqual(pages.contentInset.bottom, panel.frame.height - 1, "\(name): the last page can be read above it")
        }
        let largest = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        var lines = 0
        for (size, textSize) in [(CGSize(width: 744, height: 1133), largest), (PagesOnScreen.portrait, .accessibilityExtraExtraLarge), (PagesOnScreen.portrait, largest), (PagesOnScreen.landscape, largest)] {
            let (shown, panel) = try await open(size, textSize)
            try check(shown, panel, "\(Int(size.width)) by \(Int(size.height)) at \(textSize.rawValue)")
            for other in [UIContentSizeCategory.large, textSize] {
                shown.window.traitOverrides.preferredContentSizeCategory = other
                shown.window.layoutIfNeeded()
                try check(shown, panel, "\(Int(size.width)) by \(Int(size.height)), changed to \(other.rawValue) while it is open")
            }
            if panel.canvasArea.frame.minY > ZoomWindowPanel.minimumBarHeight + 1 { lines += 1 }
            // A width at which the tenth page's title takes a line more than the ninth's.
            guard size == PagesOnScreen.landscape else { shown.window.rootViewController = nil; continue }
            let width = stride(from: CGFloat(620), through: 1100, by: 4).first { width in
                let heights = [9, 10].map { page -> CGFloat in
                    panel.setTitle(title(page))
                    return panel.barHeight(forWidth: width)
                }
                return heights[0] < heights[1]
            }
            shown.window.rootViewController = nil
            let (next, other) = try await open(CGSize(width: try XCTUnwrap(width, "there is such a width"), height: 1100), textSize, page: 8)
            try check(next, other, "on the ninth page")
            let before = other.frame.height
            for _ in 0..<400 where other.accessibilityTitle != title(10) { other.onAction?(.newLine) }
            next.window.layoutIfNeeded()
            XCTAssertGreaterThan(other.frame.height, before, "the title has taken another line")
            try check(next, other, "on the tenth page")
            next.window.rootViewController = nil
        }
        XCTAssertGreaterThan(lines, 0, "titles of several lines were seen")
    }

    // MARK: A menu's icons

    /// They grow with the text, and from the larger sizes on the widest once ran into the words.
    func testAMenusIconsStayClearOfItsWords() throws {
        for size in DynamicTypeSize.allCases {
            for symbol in ["eye", "graduationcap", "waveform", "trash"] {
                let row = Label { Color(red: 1, green: 0, blue: 0).frame(width: 40, height: 20) } icon: { Image(systemName: symbol) }
                    .labelStyle(MenuRowLabelStyle()).font(.callout).foregroundStyle(.black).padding(60).dynamicTypeSize(size)
                let renderer = ImageRenderer(content: row)
                renderer.scale = 2
                let picture = Picture(try XCTUnwrap(renderer.cgImage)), columns = 0..<picture.width, rows = 0..<picture.height
                let words = try XCTUnwrap(columns.first { x in rows.contains { picture.isRed(x, $0) } })
                let icon = try XCTUnwrap(columns.last { x in rows.contains { picture.isInk(x, $0) } })
                XCTAssertGreaterThan(CGFloat(words - icon) / 2, Space.x1, "\(symbol) at \(size)")
            }
        }
    }

    // MARK: A folded iPhone Duo

    /// On its side the column has little height: the rail once ran on under the camera, and left its pens too little room to be reached.
    func testTheRailOfAFoldedDuoOnItsSideKeepsClearOfTheCamera() async throws {
        try skipOnAFoldedDuo()
        let tools = Toolbox.shared, inHand = tools.choice, size = CGSize(width: 678, height: 466)
        addTeardownBlock { @MainActor in tools.take(inHand) }
        // The first and the last of what scrolls there.
        for (bar, tool) in [(Self.turnedLeft, ToolChoice.pen(try XCTUnwrap(tools.shelf.usable.first).id)), (Self.turnedLeft, .lasso), (Self.turnedRight, .lasso)] {
            tools.take(tool)
            let (window, session) = try await showEditor(size, column: Column(bar)), left = bar.edge == .leading, rail = left ? 24..<84 : 594..<654
            session.recorder.recordsSilence = true
            addTeardownBlock { @MainActor in session.recorder.shutdown() }
            for records in [false, true] {
                // A recording has its Stop button in the rail.
                if records { session.recorder.startRecording() }
                await waitUntil { session.recorder.isRecording == records }
                var drawn: [Int] = [], frame = 0
                func isInPlace() -> Bool {
                    guard let first = drawn.first, let last = drawn.last else { return false }
                    return abs(CGFloat(first) - bar.top) <= 2 && CGFloat(last) <= size.height - bar.bottom + 1
                }
                await waitUntil(20, every: 0.2) {
                    guard let picture = Picture(window) else { return false }
                    let rows = 0..<picture.height
                    drawn = rows.filter { y in rail.contains { !picture.isLike($0, y, left ? 4 : 673, 233) } }
                    frame = rows.count { y in rail.contains { picture.isBlue($0, y) } }
                    return isInPlace() && frame >= 26
                }
                let name = "turned \(left ? "left" : "right") with \(tool == .lasso ? "the lasso" : "a pen")\(records ? ", recording" : "")"
                XCTAssertTrue(isInPlace(), "\(name): the rail is drawn from \(drawn.first ?? -1) to \(drawn.last ?? -1), its room is \(bar.top) to \(size.height - bar.bottom)")
                XCTAssertGreaterThanOrEqual(frame, 26, "\(name): the tool in hand shows with its frame")
            }
            // Taken up with a key, a tool comes into sight, once the rail is at rest: right after it appears nobody is that quick.
            await PagesOnScreen.pass(0.6)
            for next in [ToolChoice.lasso, .pen(try XCTUnwrap(tools.shelf.usable.first).id), .eraser] {
                tools.take(next)
                // A picture taken as the scroll begins would stop it.
                await PagesOnScreen.pass(0.6)
                var frame = 0
                await waitUntil(5, every: 0.2) {
                    guard let picture = Picture(window) else { return false }
                    frame = (0..<picture.height).count { y in rail.contains { picture.isBlue($0, y) } }
                    return frame >= 26
                }
                XCTAssertGreaterThanOrEqual(frame, 26, "\(next) taken up after \(tool)")
            }
        }
    }

    /// The column goes and comes back in a turn, and the pages once took the keys as it did.
    func testFindsFieldKeepsTheKeysWhileAFoldedDuoIsTurned() async throws {
        let column = Column(Self.upright), (window, session) = try await showEditor(CGSize(width: 466, height: 678), column: column)
        func holder(_ view: UIView) -> UIView? {
            if view.isFirstResponder { return view }
            for subview in view.subviews { if let found = holder(subview) { return found } }
            return nil
        }
        func fields(_ view: UIView) -> [UITextField] { ((view as? UITextField).map { [$0] } ?? []) + view.subviews.flatMap(fields) }
        session.enter(.finding)
        await waitUntil { !fields(window).isEmpty }
        let field = try XCTUnwrap(fields(window).first, "Find has its field")
        // With the simulator's own keyboard, typing ends when that stops.
        field.inputView = UIView()
        await waitUntil(1) { field.isFirstResponder }
        field.becomeFirstResponder()
        XCTAssertTrue(field.isFirstResponder, "the field is typed in")
        for bar in [nil, Self.turnedLeft, nil, Self.upright, nil, Self.turnedRight] {
            column.bar = bar
            await waitUntil { session.toolsInRail == (bar != nil) }
            XCTAssertEqual(session.toolsInRail, bar != nil)
            await waitUntil(0.5) { !field.isFirstResponder }
            XCTAssertTrue(field.isFirstResponder, bar == nil ? "the column has gone" : "the column is back")
        }
        session.enter(.writing)
        await waitUntil { holder(window) is ResponderAnchor }
        XCTAssertTrue(holder(window) is ResponderAnchor, "once Find is done the pages have the keys")
    }
}

private extension ZoomWindowPanel {
    var accessibilityTitle: String? {
        func labels(_ view: UIView) -> [UILabel] { ((view as? UILabel).map { [$0] } ?? []) + view.subviews.flatMap(labels) }
        return labels(self).first { $0.accessibilityIdentifier == "zoom.title" }?.accessibilityLabel
    }
}
