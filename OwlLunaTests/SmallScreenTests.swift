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
                            column: Column = Column(), language: Locale = .current) async throws -> (window: UIWindow, session: EditorSession) {
        let root = temporaryRoot(self), paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter), schema = LibraryIndex.schema
        var manifest = NotebookManifest(title: "Small", defaults: paper, pages: [board ? .board(template: .dotted, color: .white) : paper.newPage()])
        manifest.cover.cloth = .tomato
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let document = try await NotebookDocument.open(manifest.id, root: root)
        var session: EditorSession?
        let screen = Screen(column: column, editor: EditorView(document: document, shown: { session = $0 }) {})
        let host = UIHostingController(rootView: screen
            .environment(LibraryStore(root: root, context: container.mainContext)).environment(FlashcardLibrary(root: root)).environment(EditorWindow())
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
        let app = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first
        try XCTSkipIf(app.flatMap(VerticalBarReader.bar(in:)) != nil, "a folded iPhone Duo can't stand in for other phones, nor for itself on its side")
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
