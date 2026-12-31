import XCTest
import SwiftUI
import SwiftData
@testable import OwlLuna

/// The editor's bar stays as it is while the pages scroll under it, and shows its buttons in a pane of any width.
@MainActor
final class EditorBarTests: XCTestCase {
    private var containers: [ModelContainer] = []

    /// A notebook open in the editor, in a window the size of the screen or `width` wide. With a whiteboard, that is the last page and open.
    private func showEditor(pages: Int = 3, whiteboard: Bool = false, textSize: UIContentSizeCategory? = nil, recording: Bool = false, width: CGFloat? = nil) async throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        if let width { window.frame.size = CGSize(width: width, height: 400) }
        if let textSize { window.traitOverrides.preferredContentSizeCategory = textSize }
        window.isHidden = false
        addTeardownBlock { @MainActor in
            window.rootViewController = nil
            window.isHidden = true
        }
        let root = temporaryRoot(self)
        let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
        let board = NotebookPage.board(template: .dotted, color: .white)
        let manifest = NotebookManifest(title: "A Notebook with a Long Title", defaults: paper, pages: (0..<pages).map { _ in paper.newPage() } + (whiteboard ? [board] : []))
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        containers.append(container)
        let store = LibraryStore(root: root, context: container.mainContext), flashcards = FlashcardLibrary(root: root)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        var session: EditorSession?
        window.rootViewController = UIHostingController(rootView: EditorView(document: document, initialPageID: whiteboard ? board.id : nil, shown: { session = $0 }) {}
            .environment(store).environment(flashcards).environment(EditorWindow()).environment(\.editorPaneWidth, width))
        await waitUntil { document.inkObserver != nil && (session?.openBoard != nil) == whiteboard }
        XCTAssertNotNil(document.inkObserver, "the editor's pages are on screen")
        XCTAssertEqual(session?.openBoard != nil, whiteboard)
        if recording {
            let recorder = try XCTUnwrap(session?.recorder)
            recorder.recordsSilence = true
            recorder.startRecording()
            await waitUntil { recorder.isRecording }
            XCTAssertTrue(recorder.isRecording)
            addTeardownBlock { @MainActor in recorder.shutdown() }
        }
        return window
    }

    private func navigationControllers(under controller: UIViewController?) -> [UINavigationController] {
        guard let controller else { return [] }
        return ((controller as? UINavigationController).map { [$0] } ?? []) + controller.children.flatMap { navigationControllers(under: $0) }
    }

    func testTheBarNeverShrinksAsThePagesScroll() async throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Bars shrink as what is under them scrolls from iOS 27") }
        let window = try await showEditor()
        var bar: UINavigationItem?
        await waitUntil {
            bar = navigationControllers(under: window.rootViewController).first?.navigationBar.topItem
            return bar?.navigationBarMinimization.minimizationBehavior == .never
        }
        let item = try XCTUnwrap(bar, "the editor has a bar")
        XCTAssertEqual(item.navigationBarMinimization.minimizationBehavior, .never,
                       "the pages answer a shrinking bar by scrolling back, which brings it back: on an iPhone Duo the two took turns until the app froze")
    }

    /// Where the bar's items stand, from its leading end. One without a place is behind the system's own button, which opens nothing here.
    private struct Bar: Equatable {
        var leading: [ClosedRange<CGFloat>?] = [], title: ClosedRange<CGFloat>?, trailing: [ClosedRange<CGFloat>?] = []
        /// What the title asks for. The system squeezes one that asks for more than its slot, or leaves it out.
        var asked: CGFloat = 0

        /// Its set of buttons: the essentials are one group, and Back to Pages is 44 points wide without its words.
        var buttons: [Int] { [leading.count, trailing.count, leading.contains { $0.map { $0.upperBound - $0.lowerBound > 50 } ?? false } ? 1 : 0] }

        func faults(in pane: CGFloat) -> [String] {
            let shown = (leading + [title] + trailing).compactMap { $0 }
            var faults = (leading + trailing).contains(nil) ? ["buttons lost"] : []
            for (item, next) in zip(shown, shown.dropFirst()) where next.lowerBound < item.upperBound { faults.append("\(next) lies over \(item)") }
            if (shown.last?.upperBound ?? 0) > pane { faults.append("runs off the bar") }
            if (title.map { $0.upperBound - $0.lowerBound } ?? 0) < 44 { faults.append("a title at \(title.map { "\($0)" } ?? "no place")") }
            return faults
        }
    }

    private func bar(in window: UIWindow) -> Bar {
        guard let item = navigationControllers(under: window.rootViewController).first?.navigationBar.topItem else { return Bar() }
        func place(_ view: UIView?) -> ClosedRange<CGFloat>? {
            guard let view, view.window === window else { return nil }
            let frame = view.convert(view.bounds, to: window)
            return frame.minX.rounded()...frame.maxX.rounded()
        }
        return Bar(leading: item.leadingItemGroups.flatMap(\.barButtonItems).map { place($0.customView) }, title: place(item.titleView),
                   trailing: item.trailingItemGroups.flatMap(\.barButtonItems).map { place($0.customView) },
                   asked: item.titleView?.sizeThatFits(CGSize(width: 1000, height: 44)).width.rounded() ?? 0)
    }

    /// The bar once it keeps still. One with a fault gets a little longer to right itself.
    private func settledBar(in window: UIWindow) async -> Bar {
        var seen = Bar(), looks = 0
        await waitUntil {
            let now = bar(in: window)
            looks = now == seen ? looks + 1 : 0
            seen = now
            return looks == 40 || looks >= 4 && seen.faults(in: window.frame.width).isEmpty
        }
        return seen
    }

    /// Drags a pane out to the width of the largest iPad and back in.
    private func dragPane(_ window: UIWindow, _ name: String, from least: CGFloat = 320, changes: Int) async {
        let out: [CGFloat] = [least, 344, 375, 480, 619, 620, 640, 660, 700, 744, 760, 800, 834, 880, 920, 1376]
        var sets: [[Int]] = []
        for width in out + out.reversed() {
            window.frame.size = CGSize(width: width, height: 400)
            window.layoutIfNeeded()
            let bar = await settledBar(in: window)
            XCTAssertEqual(bar.faults(in: width), [], "\(name), \(Int(width)) points wide")
            sets.append(bar.buttons)
        }
        let outward = Array(sets.prefix(out.count))
        XCTAssertEqual(sets.suffix(out.count).reversed(), outward, "\(name): a width has the same buttons whichever way it is reached")
        XCTAssertEqual(zip(outward, outward.dropFirst()).count { $0 != $1 }, changes, "\(name): the bar doesn't go back and forth, \(outward)")
    }

    func testEveryButtonShowsInAPaneOfAnyWidth() async throws {
        try XCTSkipIf(Device.isPhone, "only an iPad has panes and windows of any width")
        let large = UIContentSizeCategory.extraExtraExtraLarge
        let runs = [
            Task { await dragPane(try await showEditor(pages: 1), "a page", changes: 1) },
            Task { await dragPane(try await showEditor(pages: 1, textSize: large), "a page in larger text", changes: 1) },
            Task { await dragPane(try await showEditor(pages: 0, whiteboard: true), "a whiteboard", changes: 1) },
            // Back to Pages loses its words first, then the bar keeps the essentials.
            Task { await dragPane(try await showEditor(pages: 1, whiteboard: true), "a whiteboard after a page", changes: 2) },
            Task { await dragPane(try await showEditor(pages: 1, whiteboard: true, textSize: large), "a whiteboard after a page in larger text", changes: 2) },
            // In a pane of 320 the stop button leaves the title 3 points short of its chip.
            Task { await dragPane(try await showEditor(pages: 1, whiteboard: true, textSize: large, recording: true), "recording on a whiteboard in larger text", from: 324, changes: 2) },
        ]
        for run in runs { try await run.value }
    }

    func testTheTitleShowsInAPaneThatOpensWithLittleRoomForIt() async throws {
        try XCTSkipIf(Device.isPhone, "only an iPad has panes and windows of any width")
        // Just wide enough for Back to Pages as a symbol, and then in words: first without a camera's button in the bar, then with it.
        let narrowest: [(UIContentSizeCategory, [CGFloat])] = [(.large, [650, 770, 700, 820]), (.extraExtraExtraLarge, [700, 845, 760, 905])]
        let runs = narrowest.flatMap { size, widths in
            widths.map { width in
                Task {
                    let bar = await settledBar(in: try await showEditor(pages: 1, whiteboard: true, textSize: size, width: width))
                    XCTAssertEqual(bar.faults(in: width), [], "\(Int(width)) points wide, \(size.rawValue): a title too wide at first was left out for good")
                }
            }
        }
        for run in runs { try await run.value }
    }

    func testTheTitleShowsOnAnIPhoneOfAnyWidth() async throws {
        try XCTSkipUnless(Device.isPhone, "an iPad's bar has narrower margins")
        let app = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first
        try XCTSkipIf(app.flatMap(VerticalBarReader.bar(in:)) != nil, "a folded iPhone Duo keeps these buttons in its column")
        for textSize in [UIContentSizeCategory.large, .extraLarge, .extraExtraExtraLarge] {
            for recording in [false, true] {
                // The last is an iPhone SE on its side.
                let runs = ([375, 390, 393, 402, 420, 430, 440, 667] as [CGFloat]).map { width in
                    Task {
                        let window = try await showEditor(pages: 1, textSize: textSize, recording: recording, width: width)
                        let bar = await settledBar(in: window), name = "\(Int(width)) points wide, \(textSize.rawValue)\(recording ? ", recording" : "")"
                        XCTAssertEqual(bar.faults(in: width), [], name)
                        XCTAssertEqual(bar.asked, bar.title.map { $0.upperBound - $0.lowerBound } ?? 0, accuracy: 1, "\(name): the title asks for no more than its slot")
                        window.rootViewController = nil
                    }
                }
                for run in runs { try await run.value }
            }
        }
    }

    func testTheTitleGivesWayToTheTrafficLights() {
        let pane: CGFloat = 555, trailing: CGFloat = 200
        XCTAssertEqual(BarRoom.title(pane: pane, trailing: trailing), 265, "with no traffic lights, as on an iPad whose screen the app fills, the room is as before")
        XCTAssertEqual(BarRoom.title(pane: pane, trailing: trailing, lights: 79), 178,
                       "on a small Mac window the title ran under Undo: the traffic lights' gap and the space after it come off")
        XCTAssertNil(BarRoom.title(pane: pane, trailing: trailing, leading: 158, lights: 79), "with no room for even the chip, the title goes rather than run under the buttons")
        XCTAssertEqual(BarRoom.title(pane: 640, trailing: 440, leading: 138), 44, "on an iPad with a board open the chip keeps its 44 pt, as before")
    }
}
