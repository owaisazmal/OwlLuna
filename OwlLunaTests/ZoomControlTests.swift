import XCTest
import SwiftUI
@testable import OwlLuna

/// The zoom after the title: where the bar has room for it, how it is written, and what its blind marks.
@MainActor
final class ZoomControlTests: XCTestCase {
    /// The control at the default text size, and the gap before it in the bar.
    private let control: CGFloat = 109, gap: CGFloat = 12
    private var zoom: CGFloat { control + gap }

    /// What a title too long for any bar, or as long as it says, may take beside the zoom.
    private func title(_ room: CGFloat?, zoom: CGFloat? = nil, long: CGFloat = 1000, _ textSize: DynamicTypeSize = .large) -> CGFloat? {
        BarRoom.titleBesideZoom(room, zoom: zoom ?? self.zoom, title: long, textSize: textSize)
    }

    func testTheZoomIsInTheBarWhileTheTitleKeeps120Points() {
        XCTAssertEqual(title(241), 120, "the least that holds both")
        XCTAssertNil(title(240), "a point less, and the title has the room to itself")
        XCTAssertNil(title(241, zoom: zoom + 10), "larger text makes the control wider")
        XCTAssertNil(title(nil), "no title, no zoom")
    }

    func testWithLargerTextTheZoomIsInTheBarOnlyBesideAWholeTitle() {
        for size in DynamicTypeSize.allCases {
            XCTAssertEqual(title(363, long: 242, size), 363, "\(size): one that fits whole has all the room to grow into")
            XCTAssertEqual(title(363, long: 243, size), size > .large ? nil : 242, "\(size): one that is a point too long")
            XCTAssertNil(title(240, long: 60, size), "\(size): a short title in a narrow bar")
        }
    }

    /// The buttons as they measure on an iPad with a camera, whose button is among them.
    func testWhichPanesHaveTheZoomInTheirBar() {
        let wide: CGFloat = 435, narrow: CGFloat = 184, clock: CGFloat = 51, boardMenu: CGFloat = 68, backToPages: CGFloat = 170
        let panes: [(name: String, room: CGFloat?, title: CGFloat?)] = [
            ("a 13-inch iPad upright", BarRoom.title(pane: 1032, trailing: wide), 386),
            ("an 11-inch iPad upright", BarRoom.title(pane: 834, trailing: wide), 188),
            ("an 11-inch iPad upright, recording", BarRoom.title(pane: 834, trailing: wide + clock), 137),
            ("an 11-inch iPad upright, a whiteboard open", BarRoom.title(pane: 834, trailing: wide + boardMenu, leading: backToPages), nil),
            ("an 11-inch iPad on its side, a whiteboard open", BarRoom.title(pane: 1210, trailing: wide + boardMenu, leading: backToPages), 326),
            ("an iPad mini upright", BarRoom.title(pane: 744, trailing: wide), nil),
            ("an iPad mini on its side", BarRoom.title(pane: 1133, trailing: wide), 487),
            ("half of a 13-inch iPad on its side", BarRoom.title(pane: 688, trailing: wide), nil),
            ("half of an 11-inch iPad on its side, in the narrow bar", BarRoom.title(pane: 597, trailing: narrow), 202),
            ("a window on an iPad, with its traffic lights", BarRoom.title(pane: 834, trailing: wide, lights: 66), nil),
            ("a larger window on an iPad", BarRoom.title(pane: 900, trailing: wide, lights: 66), 180),
            ("an iPhone upright", BarRoom.title(pane: 440, trailing: narrow), nil),
            ("a small Mac window", BarRoom.title(pane: 834, trailing: wide, lights: 79), nil),
            ("a larger Mac window", BarRoom.title(pane: 1000, trailing: wide, lights: 79), 267),
        ]
        for pane in panes { XCTAssertEqual(title(pane.room), pane.title, pane.name) }
        XCTAssertEqual(title(232, zoom: control), 123, "the head of a folded iPhone Duo, whose plate has no gap before the zoom")
    }

    func testThePercentageIsWrittenAsTheLanguageHasIt() {
        XCTAssertEqual(ZoomLevels.text(100, locale: Locale(identifier: "en_GB")), "100%")
        XCTAssertEqual(ZoomLevels.text(100, locale: Locale(identifier: "de_DE")), "100\u{a0}%")
        XCTAssertEqual(ZoomLevels.text(100, locale: Locale(identifier: "tr_TR")), "%100")
    }

    func testTheBlindOpensWithTheZoomInForceInSight() {
        XCTAssertEqual(ZoomLevels.start(at: 25), 0)
        XCTAssertEqual(ZoomLevels.start(at: 100), 0.4)
        XCTAssertEqual(ZoomLevels.start(at: 110), 0.5, "between two values, at the next one up")
        XCTAssertEqual(ZoomLevels.start(at: 500), 1)
        XCTAssertEqual(ZoomLevels.start(at: 15), 0, "a whiteboard goes below the first value")
    }

    private func session() async throws -> EditorSession {
        let root = temporaryRoot(self)
        let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
        let manifest = NotebookManifest(title: "Zoom", defaults: paper, pages: [paper.newPage()])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        return EditorSession(document: try await NotebookDocument.open(manifest.id, root: root))
    }

    func testTheControlIsAsWideAsThePanesWereWorkedOutWithWhateverItShows() async throws {
        let session = try await session()
        for percent in [10, 100, 500] {
            session.zoomPercent = percent
            for locked in [false, true] {
                session.setZoomLocked(locked)
                let host = UIHostingController(rootView: ZoomControl(session: session, plate: BarMetrics.height, textSize: .large).dynamicTypeSize(.large).fixedSize())
                XCTAssertEqual(host.sizeThatFits(in: CGSize(width: 1000, height: 1000)).width, control, accuracy: 1, "\(percent)%, \(locked ? "locked" : "unlocked")")
            }
        }
    }

    func testTheBlindMarksTheZoomInForceAndNoOther() async throws {
        let session = try await session()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 320, height: 640)
        window.overrideUserInterfaceStyle = .light
        window.isHidden = false
        addTeardownBlock { @MainActor in window.isHidden = true }

        // Clear of the status bar, under which iOS fades whatever scrolls.
        let top: CGFloat = 100, row: CGFloat = 40, height = row * CGFloat(ZoomLevels.all.count)
        for (percent, marked) in [(100, [100]), (110, []), (25, [25]), (500, [500])] {
            session.zoomPercent = percent
            let blind = UIHostingController(rootView: ZoomBlind(session: session, width: control).fixedSize(horizontal: true, vertical: false))
            blind.view.frame = CGRect(x: 0, y: top, width: control, height: height)
            blind.safeAreaRegions = []
            window.rootViewController = UIViewController()
            window.rootViewController?.view.backgroundColor = .black
            window.rootViewController?.view.addSubview(blind.view)
            let board = UIColor.board.resolvedColor(with: window.traitCollection), tinted = blend(.mustard, ZoomBlind.tint, over: board, in: window)
            var found: [Int] = []
            await waitUntil(5) {
                let screen = Screen(window)
                let grounds = ZoomLevels.all.indices.map { screen.color(at: CGPoint(x: 10, y: top + row * (CGFloat($0) + 0.5))) }
                found = zip(ZoomLevels.all, grounds).filter { isClose($1, to: tinted) }.map(\.0)
                return grounds.allSatisfy { isClose($0, to: tinted) || isClose($0, to: rgb(board)) }
            }
            XCTAssertEqual(found, marked, "at \(percent) per cent")
        }
    }

    private func rgb(_ color: UIColor) -> [Int] {
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].map { Int(($0 * 255).rounded()) }
    }

    private func blend(_ top: UIColor, _ share: CGFloat, over ground: UIColor, in window: UIWindow) -> [Int] {
        zip(rgb(top.resolvedColor(with: window.traitCollection)), rgb(ground)).map { Int((CGFloat($0) * share + CGFloat($1) * (1 - share)).rounded()) }
    }

    private func isClose(_ a: [Int], to b: [Int]) -> Bool { zip(a, b).allSatisfy { abs($0 - $1) <= 4 } }
}
