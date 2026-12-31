import SwiftUI
import XCTest
@testable import OwlLuna

@MainActor
@Observable
private final class Stand {
    var isOpen = true
    var isShown = true
    var direction = LayoutDirection.leftToRight
    var textSize = DynamicTypeSize.large
    var isStill = false
}

/// Counts how often a pointer's highlight would be taken down.
private final class Highlight: UIPointerInteraction {
    private(set) var cleared = 0
    override var isEnabled: Bool { didSet { if !isEnabled { cleared += 1 } } }
}

private struct DockView: View {
    let session: EditorSession
    let stand: Stand

    var body: some View {
        if stand.isOpen {
            TrayDock(session: session, room: 2000, isShown: stand.isShown) { _ in }
                .environment(\.layoutDirection, stand.direction)
                .environment(\.dynamicTypeSize, stand.textSize)
                .environment(\._accessibilityReduceMotion, stand.isStill)
        }
    }
}

/// A finger or the Pencil at one point of the window.
private final class StandInTouch: UITouch {
    private let place: CGPoint
    private let landed: UIView?
    private let kind: UITouch.TouchType
    private let gestures: [UIGestureRecognizer]

    init(at place: CGPoint, on landed: UIView? = nil, isPencil: Bool, over gestures: [UIGestureRecognizer] = []) {
        (self.place, self.landed, kind, self.gestures) = (place, landed, isPencil ? .pencil : .direct, gestures)
        super.init()
    }

    override var view: UIView? { landed }
    override var type: UITouch.TouchType { kind }
    override var timestamp: TimeInterval { ProcessInfo.processInfo.systemUptime }
    override var gestureRecognizers: [UIGestureRecognizer]? { gestures }
    override func location(in view: UIView?) -> CGPoint { view?.convert(place, from: nil) ?? place }
}

private final class ButtonPress: UITapGestureRecognizer {
    private(set) var hasLostTouch = false
    override var isEnabled: Bool { didSet { if !isEnabled { hasLostTouch = true } } }
}

private final class ScrollPan: UIPanGestureRecognizer {
    private(set) var hasLostTouch = false
    override var isEnabled: Bool { didSet { if !isEnabled { hasLostTouch = true } } }
}

/// A touch on the tray, told as the tray's own press tells it, with a button and a scroll under it.
@MainActor
private final class Hold {
    private let button = ButtonPress(), scroll = ScrollPan()
    private let probe: HoldProbe.HoldView
    private let touch: StandInTouch
    private var last: CGPoint

    init(_ probe: HoldProbe.HoldView, at place: CGPoint, isPencil: Bool, in screen: UIView) {
        for gesture in [button, scroll] { screen.addGestureRecognizer(gesture) }
        self.probe = probe
        touch = StandInTouch(at: place, on: screen, isPencil: isPencil, over: [button, scroll])
        last = place
    }

    /// Whether what is under the touch still has it, to work as it lifts.
    var isLeftToButton: Bool { !button.hasLostTouch }
    var isLeftToScroll: Bool { !scroll.hasLostTouch }

    /// Whether the tray hears the touch land.
    func lands() -> Bool { probe.gestureRecognizer(button, shouldReceive: touch) }
    func begin() { probe.hold(.began, at: last) }

    func move(to point: CGPoint) {
        last = point
        probe.hold(.changed, at: point)
    }

    func lift() { probe.hold(.ended, at: last) }
    func cancel() { probe.hold(.cancelled, at: last) }
}

/// The tool tray at the edges of the pages: how an upright one is shared out, where it can land, and what a hold does with it.
@MainActor
final class TrayPlaceTests: XCTestCase {
    private let fixed: CGFloat = 3 * ToolTray.button + 34 + 16

    private func places(_ area: CGRect, pens: Int = 4, extras: Int = 2, kept: Int = 0, isRightToLeft: Bool = false) -> TrayPlaces {
        TrayPlaces(area: area, room: area.width, pens: pens, extras: extras, kept: kept, isRightToLeft: isRightToLeft)
    }

    /// An iPad held upright, under the bar and over the home indicator.
    private let tablet = CGRect(x: 0, y: 86, width: 820, height: 1074)
    /// An iPhone on its side.
    private let phone = CGRect(x: 62, y: 78, width: 750, height: 304)
    private let uprightPhone = CGRect(x: 0, y: 116, width: 402, height: 724)

    // MARK: Shared out

    func testAnUprightTrayGivesUpItsShortcutsAndThenItsPens() {
        let all = 5 * ToolTray.slot
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 2, room: 460), ToolTray.Plan(pens: all, extras: 2), "four pens and the empty label, to the point")
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 2, room: 459), ToolTray.Plan(pens: all, extras: 1), "the last shortcut goes first")
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 2, room: fixed + all), ToolTray.Plan(pens: all, extras: 0))
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 2, room: fixed + 3 * ToolTray.slot), ToolTray.Plan(pens: 3 * ToolTray.slot, extras: 0), "then the pens scroll")
        XCTAssertEqual(ToolTray.uprightPlan(pens: 8, extras: 0, room: fixed + ToolTray.slot), ToolTray.Plan(pens: ToolTray.slot, extras: 0), "down to one")
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 2, room: fixed + ToolTray.slot - 1), ToolTray.Plan(pens: all, extras: 2, scrolls: true),
                       "with no room for one, everything scrolls and nothing is given up")
    }

    func testAnUprightTrayKeepsWithinAnyHeight() {
        for pens in 1...ToolShelf.limit {
            for extras in 0...ToolExtra.allCases.count {
                let need = CGFloat(pens == ToolShelf.limit ? pens : pens + 1) * ToolTray.slot
                var before = ToolTray.Plan(pens: 0, extras: 0)
                for room in stride(from: CGFloat(0), through: 1200, by: 7) {
                    let plan = ToolTray.uprightPlan(pens: pens, extras: extras, room: room), what = "\(pens) pens, \(extras) shortcuts, \(room) high"
                    XCTAssertEqual(plan.scrolls, room < fixed + ToolTray.slot, what)
                    guard !plan.scrolls else { continue }
                    XCTAssertLessThanOrEqual(ToolTray.length(plan), room, what)
                    XCTAssertGreaterThanOrEqual(plan.pens, ToolTray.slot, what)
                    if plan.extras > 0 { XCTAssertEqual(plan.pens, need, "\(what): every pen shows before a shortcut does") }
                    if plan.pens == need, plan.extras < extras { XCTAssertGreaterThan(ToolTray.length(plan) + ToolTray.button, room, "\(what): one more would fit") }
                    XCTAssertGreaterThanOrEqual(plan.pens, before.pens, what)
                    XCTAssertGreaterThanOrEqual(plan.extras, before.extras, what)
                    before = plan
                }
                XCTAssertEqual(before, ToolTray.Plan(pens: need, extras: extras), "with room enough everything shows")
            }
        }
    }

    func testShapesStandsInTheTrayForAsLongAsItsStripIsOut() throws {
        let toolbox = Toolbox(defaults: try freshDefaults())
        func tie(_ extras: [ToolExtra]) {
            for extra in ToolExtra.allCases { toolbox.setExtra(extra, shown: extras.contains(extra)) }
            toolbox.setShapesOut(false)
        }
        tie([.picture, .text, .shapes])
        XCTAssertEqual(ToolTray.shortcuts(of: toolbox, upTo: 2), [.picture, .text])
        toolbox.setShapesOut(true)
        XCTAssertEqual(ToolTray.shortcuts(of: toolbox, upTo: 2), [.picture, .shapes], "it takes the last one's place")
        XCTAssertEqual(ToolTray.shortcuts(of: toolbox), [.picture, .text, .shapes], "with room for all, none gives way")
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 1, room: fixed + 114), ToolTray.Plan(pens: 114, extras: 0))
        XCTAssertEqual(ToolTray.uprightPlan(pens: 4, extras: 1, kept: 1, room: fixed + 114), ToolTray.Plan(pens: 70, extras: 1), "where none shows, the pens give it room")
        XCTAssertEqual(ToolTray.plan(pens: 8, extras: 1, room: 320), ToolTray.Plan(pens: 106, extras: 0))
        XCTAssertEqual(ToolTray.plan(pens: 8, extras: 1, kept: 1, room: 320), ToolTray.Plan(pens: 62, extras: 1))

        for extras in [[], [.shapes], ToolExtra.starters, ToolExtra.allCases] {
            tie(extras)
            XCTAssertEqual(ToolTray.shortcuts(of: toolbox), extras)
            toolbox.setShapesOut(true)
            let all = ToolTray.shortcuts(of: toolbox)
            for pens in 1...ToolShelf.limit {
                for (width, height) in [(320, 420), (402, 724), (750, 304), (750, 230), (520, 1074), (1180, 714)] as [(CGFloat, CGFloat)] {
                    let places = places(CGRect(x: 0, y: 86, width: width, height: height), pens: pens, extras: all.count, kept: 1)
                    for edge in TrayEdge.allCases {
                        let plan = places.plan(at: edge), shown = ToolTray.shortcuts(of: toolbox, upTo: plan.extras), what = "\(edge), \(pens) pens, \(extras.count) shortcuts, \(width) by \(height)"
                        XCTAssertTrue(shown.contains(.shapes), what)
                        XCTAssertEqual(shown.count, plan.extras, what)
                    }
                }
            }
        }
    }

    // MARK: Places

    func testThePlacesStandInTheMiddleOfTheirEdges() {
        let places = places(tablet)
        XCTAssertEqual(places.frame(at: .bottom), CGRect(x: 180, y: 1074 - 56, width: 460, height: 48))
        XCTAssertEqual(places.frame(at: .top), CGRect(x: 180, y: 8, width: 460, height: 48))
        XCTAssertEqual(places.frame(at: .leading), CGRect(x: 8, y: 307, width: 48, height: 460))
        XCTAssertEqual(places.frame(at: .trailing), CGRect(x: 820 - 56, y: 307, width: 48, height: 460))
    }

    func testEveryPlaceIsWhollyOnThePages() {
        let areas = [tablet, phone, uprightPhone,
                     CGRect(x: 0, y: 86, width: 1180, height: 714),
                     CGRect(x: 0, y: 86, width: 820, height: 492),
                     CGRect(x: 62, y: 78, width: 750, height: 154)]
        for area in areas {
            for pens in 1...ToolShelf.limit {
                for (extras, kept) in [(0, 0), (2, 0), (1, 1), (ToolExtra.allCases.count, 0), (ToolExtra.allCases.count, 1)] {
                    let places = places(area, pens: pens, extras: extras, kept: kept), whole = CGRect(origin: .zero, size: area.size)
                    for edge in TrayEdge.allCases {
                        let frame = places.frame(at: edge)
                        XCTAssertTrue(whole.insetBy(dx: 7.9, dy: 7.9).contains(frame), "\(edge) in \(area.size), \(pens) pens, \(extras) shortcuts, \(kept) kept: \(frame)")
                    }
                }
            }
        }
    }

    func testWithTheZoomWindowUpTheTrayKeepsToWhatIsLeft() {
        let whole = places(tablet), left = places(CGRect(x: 0, y: 86, width: 820, height: 1074 - 300))
        XCTAssertEqual(left.frame(at: .bottom), whole.frame(at: .bottom).offsetBy(dx: 0, dy: -300), "on top of it")
        XCTAssertEqual(left.frame(at: .leading).midY, 387, "in the middle of the height that is left")
        XCTAssertEqual(left.frame(at: .top), whole.frame(at: .top))

        let short = places(CGRect(x: 62, y: 78, width: 750, height: 154))
        XCTAssertTrue(short.plan(at: .trailing).scrolls)
        XCTAssertEqual(short.frame(at: .trailing), CGRect(x: 694, y: 8, width: 48, height: 138), "all of a short height is the tray's")
    }

    func testWithTheBarAwayOnlyThePlaceAtTheTopIsLower() {
        let usual = places(tablet)
        var lower = usual
        lower.drop = 40
        for edge in TrayEdge.allCases {
            XCTAssertEqual(lower.frame(at: edge), usual.frame(at: edge).offsetBy(dx: 0, dy: edge == .top ? 40 : 0), "\(edge)")
        }
    }

    func testTheNearestPlaceIsToldByTheDiagonals() {
        for area in [tablet, phone] {
            let places = places(area)
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: area.minX + area.width * x, y: area.minY + area.height * y) }
            XCTAssertEqual(places.nearest(to: point(0.1, 0.5)), .leading)
            XCTAssertEqual(places.nearest(to: point(0.9, 0.5)), .trailing)
            XCTAssertEqual(places.nearest(to: point(0.5, 0.1)), .top)
            XCTAssertEqual(places.nearest(to: point(0.5, 0.9)), .bottom)
            XCTAssertEqual(places.nearest(to: point(0.2, 0.21)), .leading, "a little to the side of a corner's diagonal")
            XCTAssertEqual(places.nearest(to: point(0.21, 0.2)), .top)
            XCTAssertEqual(places.nearest(to: point(0.8, 0.79)), .trailing)
            XCTAssertEqual(places.nearest(to: point(0.79, 0.8)), .bottom)
            XCTAssertEqual(places.nearest(to: point(0.5, -0.4)), .top, "over the bar")
            XCTAssertEqual(places.nearest(to: point(-0.2, 0.6)), .leading, "off the pages")
        }
        let mirrored = places(tablet, isRightToLeft: true)
        XCTAssertEqual(mirrored.nearest(to: CGPoint(x: 10, y: 600)), .trailing, "right to left the left is the far side")
        XCTAssertEqual(mirrored.nearest(to: CGPoint(x: 810, y: 600)), .leading)
        XCTAssertEqual(mirrored.nearest(to: CGPoint(x: 410, y: 100)), .top)
        XCTAssertEqual(places(.zero).nearest(to: .zero), .bottom, "an area not laid out yet")
    }

    /// The ends of a long tray are nearer to another edge.
    func testATrayStaysWhereItIsWhileTheFingerIsStillInItsPlace() {
        for area in [tablet, phone, uprightPhone, CGRect(x: 0, y: 86, width: 1024, height: 520)] {
            for (pens, extras) in [(4, 2), (6, 4), (ToolShelf.limit, 4), (ToolShelf.limit, ToolExtra.allCases.count)] {
                for isRightToLeft in [false, true] {
                    let places = places(area, pens: pens, extras: extras, isRightToLeft: isRightToLeft)
                    for edge in TrayEdge.allCases {
                        let frame = places.frame(at: edge), left = isRightToLeft ? area.maxX - frame.maxX : area.minX + frame.minX
                        for step in 1..<50 {
                            let along = CGFloat(step) / 50, x = edge.isSide ? 0.5 : along, y = edge.isSide ? along : 0.5
                            let point = CGPoint(x: left + frame.width * x, y: area.minY + frame.minY + frame.height * y)
                            XCTAssertEqual(places.landing(from: edge, at: point), edge, "\(pens) pens, \(extras) shortcuts in \(area.size), right to left \(isRightToLeft): \(point)")
                        }
                    }
                }
            }
        }
        for isRightToLeft in [false, true] {
            let places = places(uprightPhone, pens: ToolShelf.limit, extras: 4, isRightToLeft: isRightToLeft), end = places.frame(at: .leading).minY + uprightPhone.minY + 4
            let inside = CGPoint(x: isRightToLeft ? 370 : 32, y: end), outside = CGPoint(x: isRightToLeft ? 340 : 62, y: end)
            XCTAssertEqual(places.nearest(to: inside), .top)
            XCTAssertEqual(places.landing(from: .leading, at: inside), .leading)
            XCTAssertEqual(places.landing(from: .leading, at: outside), .top, "out of it, the nearest")
            XCTAssertEqual(places.landing(from: .trailing, at: inside), .top, "and another's place is no place of its own")
        }
    }

    func testAPlaceIsNamedForTheSideItIsSeenOn() {
        XCTAssertEqual(TrayEdge.allCases.map { $0.name(.leftToRight) }, ["Left", "Top", "Bottom", "Right"])
        XCTAssertEqual(TrayEdge.allCases.map { $0.name(.rightToLeft) }, ["Right", "Top", "Bottom", "Left"])
    }

    func testTheTurnBeginsWithTheTrayAsItLay() {
        let size = CGSize(width: 48, height: 460)
        var turn = QuarterTurn(isUpright: true, by: .pi / 2)
        XCTAssertTrue(turn.effectValue(size: size).isIdentity, "it ends as it is laid out")
        turn.animatableData = 0
        let first = CGPoint(x: 24, y: 0).applying(turn.effectValue(size: size)), last = CGPoint(x: 24, y: 460).applying(turn.effectValue(size: size))
        XCTAssertEqual(first.x, -206, accuracy: 0.01, "the pens come first, from the left")
        XCTAssertEqual(last.x, 254, accuracy: 0.01)
        XCTAssertEqual(first.y, 230, accuracy: 0.01)
        XCTAssertEqual(last.y, 230, accuracy: 0.01)
    }

    // MARK: Carried

    private func touch(at point: CGPoint) -> HeldTouch { HeldTouch(stage: .began, from: point, to: point, isPencil: false, view: UIView()) }

    func testTheTrayGoesWithTheFingerAndLandsWhereItIsNearest() {
        let lift = TrayLift(), places = places(tablet), start = CGPoint(x: 400, y: 1130)
        func carry(_ x: CGFloat, _ y: CGFloat) -> Bool { lift.carry(from: start, to: CGPoint(x: x, y: y), over: places, standingAt: .bottom) }
        XCTAssertFalse(carry(100, 600), "not held yet")
        XCTAssertNil(lift.way)

        lift.pickUp(by: touch(at: start), from: [])
        XCTAssertEqual(lift.way, .zero)
        XCTAssertFalse(carry(405, 1120))
        XCTAssertEqual(lift.way, CGSize(width: 5, height: -10), "it follows from the first point")
        XCTAssertNil(lift.landing, "but the places wait until it has gone some way")
        XCTAssertFalse(carry(400, 1110), "the place it came from is the first")
        XCTAssertEqual(lift.landing, .bottom)
        XCTAssertTrue(carry(100, 600))
        XCTAssertEqual(lift.landing, .leading)
        XCTAssertFalse(carry(90, 600), "the same place again")
        XCTAssertTrue(carry(start.x, start.y))
        XCTAssertEqual(lift.landing, .bottom, "brought back, it is still carried")

        XCTAssertEqual(lift.putDown(), .bottom)
        XCTAssertNil(lift.way)
        XCTAssertNil(lift.landing)
        XCTAssertFalse(carry(100, 600), "put down, it no longer follows")
        XCTAssertNil(lift.way)

        lift.pickUp(by: touch(at: start), from: [])
        XCTAssertNil(lift.putDown(), "never carried, it lands nowhere")
        lift.pickUp(by: touch(at: start), from: [])
        lift.carry(from: start, to: CGPoint(x: 430, y: 1110), over: self.places(tablet, isRightToLeft: true), standingAt: .bottom)
        XCTAssertEqual(lift.way, CGSize(width: -30, height: -20), "counted the way the words run")
    }

    func testAHoldKnowsThePenItBeganOn() {
        let lift = TrayLift(), pens = ToolShelf.starters, first = CGRect(x: 100, y: 1100, width: 38, height: 44)
        for (index, pen) in pens.enumerated() { lift.pens[pen.id] = first.offsetBy(dx: CGFloat(index) * 38, dy: 0) }
        lift.run = CGRect(x: 100, y: 1100, width: 100, height: 44)
        lift.pickUp(by: touch(at: CGPoint(x: 150, y: 1120)), from: pens)
        XCTAssertEqual(lift.pen, pens[1].id)
        lift.pickUp(by: touch(at: CGPoint(x: 220, y: 1120)), from: pens)
        XCTAssertNil(lift.pen, "the fourth pen is scrolled out of sight under what is there")
        lift.pickUp(by: touch(at: CGPoint(x: 150, y: 1160)), from: pens)
        XCTAssertNil(lift.pen)

        lift.pens[pens[2].id] = lift.pens[pens[1].id]
        lift.pickUp(by: touch(at: CGPoint(x: 150, y: 1120)), from: [pens[0], pens[2], pens[3]])
        XCTAssertEqual(lift.pen, pens[2].id, "a pen taken off the tray gives its place to the next")
    }

    // MARK: Kept

    private func freshDefaults() throws -> UserDefaults {
        let suite = "TrayPlaceTests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    func testTheEdgeIsKept() throws {
        let defaults = try freshDefaults(), toolbox = Toolbox(defaults: defaults)
        XCTAssertEqual(toolbox.edge, .bottom, "a new tray stands at the foot")
        toolbox.setExtra(.sticker, shown: true)
        for edge in TrayEdge.allCases {
            toolbox.setEdge(edge)
            let again = Toolbox(defaults: defaults)
            XCTAssertEqual(again.edge, edge)
            XCTAssertTrue(again.extras.contains(.sticker), "and nothing else is lost")
        }
    }

    func testAToolboxFromAnotherBuildStandsAtTheFoot() throws {
        for stored in [#"{"extras":["sticker"]}"#, #"{"extras":["sticker"],"edge":"corner"}"#, #"{"extras":["sticker"],"edge":null}"#] {
            let defaults = try freshDefaults()
            defaults.set(Data(stored.utf8), forKey: SettingsKey.toolbox)
            let toolbox = Toolbox(defaults: defaults)
            XCTAssertEqual(toolbox.edge, .bottom, stored)
            XCTAssertEqual(toolbox.extras, [.sticker], stored)
        }
    }

    // MARK: The dish

    func testTheDishKeepsOutOfTheTraysLane() {
        let size = CGSize(width: 834, height: 1100), reach = InkDish.diameter / 2 + Space.x2, lane = ToolTray.lane
        func centre(_ x: CGFloat, _ y: CGFloat, _ edge: TrayEdge?) -> CGPoint { InkDish.centre(for: CGPoint(x: x, y: y), in: size, lane: edge) }
        XCTAssertEqual(centre(4, 500, .leading), CGPoint(x: reach + lane, y: 500))
        XCTAssertEqual(centre(4, 500, .trailing), CGPoint(x: reach, y: 500), "the other side is free")
        XCTAssertEqual(centre(830, 500, .trailing), CGPoint(x: 834 - reach - lane, y: 500))
        XCTAssertEqual(centre(400, 4, .top), CGPoint(x: 400, y: reach + lane))
        XCTAssertEqual(centre(400, 500, .top), CGPoint(x: 400, y: 500), "at the Pencil's tip where there is room")
        XCTAssertEqual(centre(400, 1096, nil), CGPoint(x: 400, y: 1100 - reach))
    }

    // MARK: In a window

    private func dock() async throws -> (window: UIWindow, stand: Stand, session: EditorSession) {
        let root = temporaryRoot(self), paper = PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter)
        let manifest = NotebookManifest(title: "Tray", defaults: paper, pages: [paper.newPage()])
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let session = EditorSession(document: try await NotebookDocument.open(manifest.id, root: root)), stand = Stand()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: DockView(session: session, stand: stand))
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            window.rootViewController?.dismiss(animated: false)
            window.isHidden = true
            Toolbox.shared.setEdge(.bottom)
        }
        await waitUntil { self.probe(in: window) != nil }
        return (window, stand, session)
    }

    /// The view behind the tray that hears it held. It is as large as the board.
    private func probe(in view: UIView) -> HoldProbe.HoldView? {
        (view as? HoldProbe.HoldView) ?? view.subviews.lazy.compactMap { self.probe(in: $0) }.first
    }

    private func frame(in window: UIWindow) -> CGRect? { probe(in: window).map { $0.convert($0.bounds, to: nil) } }

    private func places(in window: UIWindow) -> TrayPlaces {
        let toolbox = Toolbox.shared
        return places(window.safeAreaLayoutGuide.layoutFrame, pens: toolbox.shelf.usable.count, extras: ToolTray.shortcuts(of: toolbox).count,
                      kept: toolbox.shape == nil ? 0 : 1)
    }

    /// Where the tray should stand in the window.
    private func place(_ edge: TrayEdge, in window: UIWindow, isRightToLeft: Bool = false) -> CGRect {
        let area = window.safeAreaLayoutGuide.layoutFrame, frame = places(in: window).frame(at: edge)
        return CGRect(x: isRightToLeft ? area.maxX - frame.maxX : area.minX + frame.minX, y: area.minY + frame.minY, width: frame.width, height: frame.height)
    }

    private func isAt(_ place: CGRect, _ window: UIWindow) -> Bool {
        guard let frame = frame(in: window) else { return false }
        return abs(frame.minX - place.minX) < 0.6 && abs(frame.minY - place.minY) < 0.6 && abs(frame.width - place.width) < 0.6 && abs(frame.height - place.height) < 0.6
    }

    /// Whether the tray comes to rest there. Its spring first carries it a little past.
    private func rests(at place: CGRect, _ window: UIWindow) async -> Bool {
        var looks = 0
        await waitUntil(10) {
            looks = isAt(place, window) ? looks + 1 : 0
            return looks == 10
        }
        return looks == 10
    }

    private func touch(at place: CGPoint, isPencil: Bool = false, in window: UIWindow) throws -> Hold {
        Hold(try XCTUnwrap(probe(in: window)), at: place, isPencil: isPencil, in: try XCTUnwrap(window.rootViewController?.view))
    }

    /// Holds the tray at a point of the window for as long as a hold takes.
    private func hold(at place: CGPoint, isPencil: Bool = false, in window: UIWindow) throws -> Hold {
        let hold = try touch(at: place, isPencil: isPencil, in: window)
        XCTAssertTrue(hold.lands(), "\(place) is on the tray")
        hold.begin()
        return hold
    }

    /// Whether the tray, last at rest at the foot, is well up the pages.
    private func isAway(from foot: CGRect, _ window: UIWindow) -> Bool { (frame(in: window)?.midY ?? foot.midY) < foot.midY - 200 }

    /// Whether a card opens, for which it has a second.
    private func opens(_ window: UIWindow) async -> Bool {
        await waitUntil(1) { window.rootViewController?.presentedViewController != nil }
        return window.rootViewController?.presentedViewController != nil
    }

    /// Fills the shelf, with the last pen in hand, until the test is over.
    private func fillShelf() {
        let toolbox = Toolbox.shared, added = (toolbox.shelf.usable.count..<ToolShelf.limit).compactMap { _ in toolbox.addPen() }
        addTeardownBlock { @MainActor in
            for pen in added { toolbox.removePen(pen) }
            toolbox.take(.pen(toolbox.shelf.usable[0].id))
        }
        XCTAssertTrue(toolbox.shelf.isFull)
        XCTAssertEqual(toolbox.choice, .pen(toolbox.shelf.usable[ToolShelf.limit - 1].id), "the last one is in hand")
    }

    func testTheTrayIsAsLargeAsItsPlaceAtEveryEdge() async throws {
        let (window, stand, _) = try await dock()
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            stand.direction = direction
            for edge in TrayEdge.allCases {
                Toolbox.shared.setEdge(edge)
                let place = place(edge, in: window, isRightToLeft: direction == .rightToLeft)
                let rests = await rests(at: place, window)
                XCTAssertTrue(rests, "\(edge), \(direction): \(String(describing: frame(in: window))) for \(place)")
            }
        }
    }

    func testThePenInHandStaysInSight() async throws {
        fillShelf()
        let (window, _, _) = try await dock(), toolbox = Toolbox.shared
        toolbox.setEdge(.leading)
        _ = await rests(at: place(.leading, in: window), window)
        // The height is halved, as it is when the zoom window comes up.
        window.frame.size = CGSize(width: 480, height: 420)
        for edge in [TrayEdge.leading, .top, .trailing, .bottom] {
            toolbox.setEdge(edge)
            // How far the pens run on past what shows of them, and how far they have been scrolled.
            func overrun() -> (length: CGFloat, offset: CGFloat)? {
                guard let run = scroller(in: window), (run.bounds.height > run.bounds.width) == edge.isSide else { return nil }
                return edge.isSide ? (run.contentSize.height - run.bounds.height, run.contentOffset.y) : (run.contentSize.width - run.bounds.width, run.contentOffset.x)
            }
            await waitUntil(10) { overrun().map { $0.length > 50 && abs($0.offset - $0.length) < 1 } ?? false }
            let now = try XCTUnwrap(overrun(), "\(edge)")
            XCTAssertGreaterThan(now.length, 50, "\(edge): not all of them show")
            XCTAssertEqual(now.offset, now.length, accuracy: 1, "\(edge): the last pen does")
        }
    }

    private func scroller(in view: UIView) -> UIScrollView? {
        (view as? UIScrollView) ?? view.subviews.lazy.compactMap { self.scroller(in: $0) }.first
    }

    /// Only an upright tray brings the pen in hand into view when its room changes.
    func testAtTheFootThePensStayAsTheyWereScrolled() async throws {
        fillShelf()
        let (window, _, _) = try await dock()
        window.frame.size = CGSize(width: 480, height: 800)
        await waitUntil(10) { abs((frame(in: window)?.midX ?? 0) - 240) < 1 }
        let run = try XCTUnwrap(scroller(in: window))
        run.contentOffset.x = 0
        window.frame.size.width = 440
        await waitUntil(10) { abs((frame(in: window)?.midX ?? 0) - 220) < 1 }
        XCTAssertGreaterThan(run.contentSize.width, run.bounds.width + 50, "the pen in hand is out of sight")
        await waitUntil(0.5) { run.contentOffset.x > 1 }
        XCTAssertEqual(run.contentOffset.x, 0, accuracy: 1)
    }

    /// On its side the smallest iPhone has no room for Shapes beside a pen, and everything in the tray scrolls.
    func testShapesIsInSightWhereEverythingScrolls() async throws {
        let (window, _, _) = try await dock(), toolbox = Toolbox.shared
        addTeardownBlock { @MainActor in toolbox.setShapesOut(false) }
        window.frame.size = CGSize(width: 480, height: ToolTray.gap * 2 + fixed + ToolTray.slot + 20)
        window.layoutIfNeeded()
        window.frame.size.height += window.safeAreaInsets.top + window.safeAreaInsets.bottom
        window.layoutIfNeeded()
        for edge in [TrayEdge.leading, .trailing] {
            toolbox.setEdge(edge)
            XCTAssertFalse(places(in: window).plan(at: edge).scrolls)
            toolbox.setShapesOut(true)
            XCTAssertTrue(places(in: window).plan(at: edge).scrolls)
            /// What everything scrolls in. The pens' own is never so long.
            func all() -> UIScrollView? { scroller(in: window).flatMap { $0.contentSize.height > CGFloat(ToolShelf.limit) * ToolTray.slot ? $0 : nil } }
            // Customise Tools is the last of it, and Shapes stands before that.
            func isInSight() -> Bool {
                guard let run = all() else { return false }
                let end = run.contentSize.height - ToolTray.button
                return run.contentOffset.y < end - ToolTray.button + 1 && run.contentOffset.y + run.bounds.height > end - 1
            }
            await waitUntil(10) { isInSight() }
            XCTAssertTrue(isInSight(), "\(edge): \(String(describing: all()))")
            toolbox.setShapesOut(false)
            await waitUntil(10) { all() == nil }
        }
    }

    func testAHeldTrayIsCarriedToAnotherEdge() async throws {
        let (window, _, _) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), far = CGPoint(x: 40, y: window.bounds.midY)
        let highlight = Highlight(delegate: nil)
        window.rootViewController?.view.addInteraction(highlight)
        _ = await rests(at: foot, window)
        let hold = try hold(at: start, in: window)
        XCTAssertFalse(hold.isLeftToScroll, "nothing scrolls under a tray that is held")
        hold.move(to: CGPoint(x: start.x, y: start.y - 8))
        XCTAssertTrue(hold.isLeftToButton)
        hold.move(to: far)
        XCTAssertFalse(hold.isLeftToButton, "a tray carried away presses nothing")
        await waitUntil(10) { isAway(from: foot, window) }
        XCTAssertEqual(Toolbox.shared.edge, .bottom, "it turns and lands only when it is let go of")
        XCTAssertEqual(highlight.cleared, 0)
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .leading)
        XCTAssertEqual(highlight.cleared, 1, "a pointer resting there keeps no highlight of the tool it held")
        let landed = await rests(at: place(.leading, in: window), window)
        XCTAssertTrue(landed, "\(String(describing: frame(in: window)))")
        let opened = await opens(window)
        XCTAssertFalse(opened)
    }

    /// The end of a long tray at a side is nearer the top.
    func testATrayNudgedByItsEndStaysAtItsEdge() async throws {
        fillShelf()
        let (window, _, _) = try await dock()
        // Short enough for the tray to fill the side.
        window.frame.size = CGSize(width: 420, height: 520)
        window.layoutIfNeeded()
        Toolbox.shared.setEdge(.leading)
        let place = place(.leading, in: window), end = CGPoint(x: place.midX, y: place.minY + 4), further = CGPoint(x: end.x, y: end.y + TrayLift.slack + 2)
        _ = await rests(at: place, window)
        XCTAssertEqual(places(in: window).nearest(to: further), .top)
        let hold = try hold(at: end, in: window)
        hold.move(to: further)
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .leading)
    }

    func testATouchThatIsTakenAwayLeavesTheTrayWhereItWas() async throws {
        let (window, stand, _) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), far = CGPoint(x: 40, y: window.bounds.midY)
        _ = await rests(at: foot, window)

        var hold = try hold(at: start, in: window)
        hold.move(to: far)
        await waitUntil(10) { isAway(from: foot, window) }
        hold.cancel()
        var back = await rests(at: foot, window)
        XCTAssertTrue(back, "a cancelled touch")

        hold = try self.hold(at: start, in: window)
        hold.move(to: far)
        await waitUntil(10) { isAway(from: foot, window) }
        window.rootViewController?.additionalSafeAreaInsets.top = 60
        back = await rests(at: foot, window)
        XCTAssertTrue(back, "a window that changes under it")
        hold.move(to: far)
        await waitUntil(0.5) { isAway(from: foot, window) }
        XCTAssertFalse(isAway(from: foot, window), "and the finger still down no longer has it")
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .bottom)

        hold = try self.hold(at: start, in: window)
        hold.move(to: far)
        stand.isShown = false
        await waitUntil(10) { probe(in: window) == nil }
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .bottom, "a tray put away in the middle of it")
        stand.isShown = true
        back = await rests(at: foot, window)
        XCTAssertTrue(back)

        hold = try self.hold(at: start, in: window)
        hold.move(to: far)
        stand.isOpen = false
        await waitUntil(10) { probe(in: window) == nil }
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .bottom, "a notebook closed in the middle of it")
    }

    func testAnotherWindowMovesTheTrayOutOfTheFingersHold() async throws {
        let (window, _, _) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), top = place(.top, in: window)
        _ = await rests(at: foot, window)
        let hold = try hold(at: start, in: window)
        hold.move(to: CGPoint(x: start.x, y: top.maxY + 40))
        await waitUntil(10) { isAway(from: foot, window) }
        Toolbox.shared.setEdge(.top)
        let stands = await rests(at: top, window)
        XCTAssertTrue(stands, "\(String(describing: frame(in: window)))")
        hold.move(to: CGPoint(x: 40, y: window.bounds.midY))
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .top)
    }

    func testASecondTouchLeavesAHeldTrayAlone() async throws {
        let (window, _, _) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY)
        _ = await rests(at: foot, window)
        let first = try hold(at: start, in: window), second = try touch(at: CGPoint(x: foot.minX + 20, y: foot.midY), in: window)
        XCTAssertFalse(second.lands())
        first.lift()
        XCTAssertTrue(second.lands(), "until the first has lifted")
    }

    func testNothingOfTheTrayIsHeldUnderTheInkDishOrTheUndoWheel() async throws {
        let (window, _, session) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), far = CGPoint(x: 40, y: window.bounds.midY)
        _ = await rests(at: foot, window)
        let comes: [(name: String, out: () -> Void, away: () -> Void)] = [
            ("the dish", { session.dish = CGPoint(x: foot.midX, y: foot.minY - 60) }, { session.dish = nil }),
            ("the wheel", { session.undoTurn = UndoTurn(session: session) }, { session.undoTurn = nil }),
        ]
        for (name, out, away) in comes {
            let carried = try hold(at: start, in: window)
            carried.move(to: far)
            await waitUntil(10) { isAway(from: foot, window) }
            out()
            await waitUntil(10) { probe(in: window) == nil }
            XCTAssertNil(probe(in: window), "\(name): a hold there is its own")
            carried.lift()
            XCTAssertEqual(Toolbox.shared.edge, .bottom, "\(name): it takes the tray from a finger that carries it")
            away()
            var back = await rests(at: foot, window)
            XCTAssertTrue(back, "\(name): \(String(describing: frame(in: window)))")

            let held = try hold(at: start, in: window)
            out()
            await waitUntil(10) { !held.isLeftToButton }
            XCTAssertFalse(held.isLeftToButton, "\(name): nor does the finger press the tool under it as it lifts")
            held.lift()
            away()
            back = await rests(at: foot, window)
            XCTAssertTrue(back, name)
        }
    }

    func testTheHandThatWritesDoesNotHoldTheTray() async throws {
        for key in [SettingsKey.pencilSeen, SettingsKey.fingerDrawHintSeen, SettingsKey.twoFingerScrollHintSeen] {
            let saved = UserDefaults.standard.object(forKey: key)
            addTeardownBlock { UserDefaults.standard.set(saved, forKey: key) }
        }
        let (window, _, session) = try await dock(), pages = PageStackController(session: session)
        window.rootViewController?.addChild(pages)
        pages.loadViewIfNeeded()
        session.canvas = pages
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), far = CGPoint(x: 40, y: window.bounds.midY)
        let pencil = StandInTouch(at: CGPoint(x: 200, y: 300), isPencil: true), pen = CGPoint(x: foot.minX + 8 + ToolTray.slot * 1.5, y: foot.midY)
        _ = await rests(at: foot, window)

        var palm = try hold(at: start, in: window)
        pages.strokeHold.touchesBegan([pencil], with: UIEvent())
        XCTAssertFalse(palm.isLeftToButton, "the Pencil lands: the tray goes back, and the palm presses nothing as it lifts")
        palm.move(to: far)
        await waitUntil(0.5) { isAway(from: foot, window) }
        XCTAssertFalse(isAway(from: foot, window))
        palm.lift()

        for place in [start, pen] {
            palm = try hold(at: place, in: window)
            XCTAssertFalse(palm.isLeftToButton, "while the Pencil writes nothing is held")
            palm.move(to: far)
            await waitUntil(0.5) { isAway(from: foot, window) }
            XCTAssertFalse(isAway(from: foot, window))
            palm.lift()
            XCTAssertEqual(Toolbox.shared.edge, .bottom)
        }
        palm = try hold(at: pen, in: window)
        palm.lift()
        let opened = await opens(window)
        XCTAssertFalse(opened, "nor does a pen it rested on open")

        pages.strokeHold.touchesEnded([pencil], with: UIEvent())
        let tip = try hold(at: start, isPencil: true, in: window)
        tip.move(to: far)
        await waitUntil(10) { isAway(from: foot, window) }
        XCTAssertTrue(isAway(from: foot, window), "the Pencil itself carries the tray, however lately it wrote")
        tip.cancel()
        _ = await rests(at: foot, window)

        await waitUntil(10) { !pages.pencilIsNear }
        let finger = try hold(at: start, in: window)
        finger.move(to: far)
        await waitUntil(10) { isAway(from: foot, window) }
        XCTAssertTrue(isAway(from: foot, window), "and a finger does, once it has been gone a while")
        pages.strokeHold.touchesBegan([pencil], with: UIEvent())
        let back = await rests(at: foot, window)
        XCTAssertTrue(back, "until it lands again")
        finger.lift()
        XCTAssertEqual(Toolbox.shared.edge, .bottom)
    }

    /// Every frame the tray is seen in until it has come to rest at `place`.
    private func way(to place: CGRect, _ window: UIWindow) async -> [CGRect] {
        var seen: [CGRect] = [], looks = 0
        await waitUntil(10, every: 0.005) {
            if let now = frame(in: window) { seen.append(now) }
            looks = isAt(place, window) ? looks + 1 : 0
            return looks == 20
        }
        XCTAssertEqual(looks, 20, "\(place)")
        return seen
    }

    func testTheTrayLandsWithoutSwingingPastItsPlace() async throws {
        let (window, _, _) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), top = place(.top, in: window)
        _ = await rests(at: foot, window)
        let hold = try hold(at: start, in: window)
        hold.move(to: CGPoint(x: window.bounds.midX, y: window.bounds.midY - 200))
        await waitUntil(10) { isAway(from: foot, window) }
        hold.lift()
        XCTAssertEqual(Toolbox.shared.edge, .top)
        let highest = await way(to: top, window).map(\.minY).min() ?? 0
        XCTAssertGreaterThan(highest, top.minY - ToolTray.gap, "it would be over the bar")
    }

    /// The bar goes and comes back at once, so a tray that slid would be seen over it, or too far down.
    func testATrayAtTheTopGoesStraightToItsPlaceAsTheBarGoes() async throws {
        try XCTSkipIf(Device.isPhone, "The tray stands no lower there")
        let (window, _, session) = try await dock()
        Toolbox.shared.setEdge(.top)
        let under = place(.top, in: window), lower = under.offsetBy(dx: 0, dy: 40)
        _ = await rests(at: under, window)
        for (mode, stand) in [(EditorMode.focus, lower), (.writing, under)] {
            withAnimation(Motion.standard) { session.enter(mode) }
            let between = await way(to: stand, window).map(\.minY).filter { abs($0 - under.minY) > 1 && abs($0 - lower.minY) > 1 }
            XCTAssertEqual(between, [], "\(mode)")
        }
    }

    func testWithReduceMotionTheTrayFadesFromPlaceToPlace() async throws {
        let (window, stand, _) = try await dock()
        let foot = place(.bottom, in: window), start = CGPoint(x: foot.maxX - 20, y: foot.midY), far = CGPoint(x: 40, y: window.bounds.midY)
        /// How much of the tray shows, through everything it stands in.
        func shown() -> Float {
            var opacity: Float = 1, view: UIView? = probe(in: window)
            while let layer = view?.layer {
                opacity *= layer.presentation()?.opacity ?? layer.opacity
                view = view?.superview
            }
            return opacity
        }
        var hasFaded = false
        /// Follows the tray until it rests at `place`, and tells where it was seen in between: on the way, or where it set out once it had faded.
        func wayPoints(from: CGRect, to place: CGRect) async -> [CGPoint] {
            var points: [CGPoint] = [], wasGone = false, hasArrived = false
            await waitUntil(10, every: 0.005) {
                guard let now = frame(in: window) else { return false }
                let left = hypot(now.midX - place.midX, now.midY - place.midY), gone = hypot(now.midX - from.midX, now.midY - from.midY), shown = shown()
                if left > 1, gone > 1 || wasGone, shown > 0.5 { points.append(CGPoint(x: now.midX, y: now.midY)) }
                wasGone = wasGone || shown < 0.5
                hasArrived = left < 1 && shown == 1
                return hasArrived
            }
            hasFaded = hasFaded || wasGone
            XCTAssertTrue(hasArrived, "\(place)")
            return points
        }
        stand.isStill = true
        await waitUntil(10) { shown() == 1 }
        var last = foot
        // The pages make room for the tray as it sets out, which can hold up the frames after the first.
        for isBusy in [false, true] {
            for edge in [TrayEdge.leading, .top, .trailing, .bottom] {
                withAnimation(Motion.adaptive(Motion.landing, reduceMotion: true)) { Toolbox.shared.setEdge(edge) }
                if isBusy { DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) { Thread.sleep(forTimeInterval: 0.1) } }
                let points = await wayPoints(from: last, to: place(edge, in: window))
                XCTAssertEqual(points, [], "\(edge)\(isBusy ? ", in a busy app" : "")")
                last = place(edge, in: window)
            }
        }
        XCTAssertTrue(hasFaded)

        let carried = foot.offsetBy(dx: far.x - start.x, dy: far.y - start.y)
        for isCancelled in [true, false] {
            let hold = try hold(at: start, in: window)
            hold.move(to: far)
            _ = await rests(at: carried, window)
            hasFaded = false
            if isCancelled { hold.cancel() } else { hold.lift() }
            let points = await wayPoints(from: carried, to: isCancelled ? foot : place(.leading, in: window))
            XCTAssertEqual(points, [], "carried, and \(isCancelled ? "put back" : "let go of")")
            XCTAssertTrue(hasFaded)
        }
    }

    func testAtTheLargestTextSizesAHoldIsLeftToTheLargeNames() async throws {
        let (window, stand, _) = try await dock()
        XCTAssertNotNil(probe(in: window), "held, the tray is lifted")
        stand.textSize = .accessibility1
        await waitUntil(10) { probe(in: window) == nil }
        XCTAssertNil(probe(in: window), "a hold shows a tool's name large instead")
        XCTAssertNotNil(scroller(in: window), "and the tray still stands")
        stand.textSize = .xxxLarge
        await waitUntil(10) { probe(in: window) != nil }
        XCTAssertNotNil(probe(in: window))
    }

    func testAPenHeldAndLetGoOpensAndAnyOtherToolIsLeftToItsButton() async throws {
        let (window, _, _) = try await dock()
        let toolbox = Toolbox.shared, pens = toolbox.shelf.usable, foot = place(.bottom, in: window), highlight = Highlight(delegate: nil)
        window.rootViewController?.view.addInteraction(highlight)
        toolbox.take(.pen(pens[0].id))
        addTeardownBlock { @MainActor in toolbox.take(.pen(pens[0].id)) }
        _ = await rests(at: foot, window)

        let eraser = foot.minX + 8 + places(in: window).plan(at: .bottom).pens + 17 + 22, empty = foot.minX + 8 + ToolTray.slot * (CGFloat(pens.count) + 0.5)
        for x in [eraser, eraser + ToolTray.button, foot.maxX - 30, empty] {
            let hold = try hold(at: CGPoint(x: x, y: foot.midY), in: window)
            hold.move(to: CGPoint(x: x + 6, y: foot.midY - 6))
            hold.lift()
            XCTAssertTrue(hold.isLeftToButton, "\(x)")
            XCTAssertFalse(hold.isLeftToScroll, "\(x)")
            let back = await rests(at: foot, window)
            XCTAssertTrue(back, "\(x)")
        }
        XCTAssertEqual(toolbox.choice, .pen(pens[0].id), "the tray itself takes nothing up")
        XCTAssertEqual(highlight.cleared, 0)
        var opened = await opens(window)
        XCTAssertFalse(opened)

        let pen = try hold(at: CGPoint(x: foot.minX + 8 + ToolTray.slot * 1.5, y: foot.midY), in: window)
        XCTAssertFalse(pen.isLeftToButton, "it opens once, and not by its button too")
        opened = await opens(window)
        XCTAssertFalse(opened, "not before it is let go of")
        XCTAssertEqual(toolbox.choice, .pen(pens[0].id))
        pen.lift()
        XCTAssertEqual(toolbox.choice, .pen(pens[1].id))
        await waitUntil(10) { window.rootViewController?.presentedViewController != nil }
        XCTAssertNotNil(window.rootViewController?.presentedViewController, "its options are open")
    }
}
