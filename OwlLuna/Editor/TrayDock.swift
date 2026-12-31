import SwiftUI

/// Stands the tool tray at its edge of the pages, and stitches out where it can land while it is carried to another.
struct TrayDock: View {
    let session: EditorSession
    /// The width of the pane.
    let room: CGFloat
    let isShown: Bool
    let use: (ToolExtra) -> Void
    @State private var toolbox = Toolbox.shared
    @State private var lift = TrayLift()
    @Environment(\.layoutDirection) private var direction
    @Environment(\.scenePhase) private var phase

    var body: some View {
        // Only the tray takes touches here, so the pages under the rest do.
        GeometryReader { proxy in
            let size = CGSize(width: proxy.size.width, height: max(proxy.size.height - session.zoomPanelLift, 0))
            let places = TrayPlaces(area: CGRect(origin: proxy.frame(in: .global).origin, size: size), room: min(room, size.width),
                                    pens: toolbox.shelf.usable.count, extras: ToolTray.shortcuts(of: toolbox).count, kept: toolbox.shape == nil ? 0 : 1,
                                    isRightToLeft: direction == .rightToLeft, drop: session.trayDrop)
            let edge = toolbox.edge, stand = places.frame(at: edge)
            ZStack {
                LandingPlaces(places: places, lift: lift)
                // The first layout comes with no size yet; the tray would be built for no room at all and then again.
                if isShown, proxy.size.width > 0 {
                    // It is laid out in the middle of the pages, at once for its edge, and only moved and turned from there.
                    ToolTray(session: session, room: places.room, places: places, lift: lift, use: use)
                        .background { LiftedShade(lift: lift) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transaction(value: edge) { $0.animation = nil }
                        .modifier(Carried(lift: lift, edge: edge, stand: CGSize(width: stand.midX - size.width / 2, height: stand.midY - size.height / 2)))
                        // The bar above it goes or comes back at once, and so does a tray at the top.
                        .transaction(value: places.drop) { $0.animation = nil }
                        .transition(.move(edge: edge.side).combined(with: .opacity))
                }
            }
            .frame(width: size.width, height: size.height)
            .onChange(of: places) { lift.putBack() }
        }
        // The tray keeps its place when a keyboard comes up; it is put away while a text box is typed in.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .onChange(of: isShown) { lift.putBack() }
        .onChange(of: phase) { lift.putBack() }
        // The edge is every window's, so another one can move the tray.
        .onChange(of: toolbox.edge) { lift.putBack() }
        .onChange(of: session.dish == nil && session.undoTurn == nil) { lift.putBack() }
        .onAppear { [lift] in session.onPencilDown = { [weak lift] in lift?.putBack() } }
        .onDisappear { _ = lift.putDown() }
    }
}

/// Where the tray stands at each edge of the pages, for one size of the pane and one set of tools.
@MainActor
struct TrayPlaces: Equatable {
    /// The pages' part of the window: under the bar, and clear of the home indicator and the zoom window.
    let area: CGRect
    /// The width a tray along the top or the foot is planned for.
    let room: CGFloat
    let pens: Int
    let extras: Int
    /// How many of the shortcuts never give way.
    var kept = 0
    var isRightToLeft = false
    /// How much lower than the others the place at the top is.
    var drop: CGFloat = 0

    /// The height an upright tray has, and the column of shapes beside it.
    var depth: CGFloat { max(area.height - ToolTray.gap * 2, 0) }

    func plan(at edge: TrayEdge) -> ToolTray.Plan {
        edge.isSide ? ToolTray.uprightPlan(pens: pens, extras: extras, kept: kept, room: depth)
            : ToolTray.plan(pens: pens, extras: extras, kept: kept, room: room)
    }

    /// The tray's frame, counted from the area's top leading corner.
    func frame(at edge: TrayEdge) -> CGRect {
        let plan = plan(at: edge), length = plan.scrolls ? depth : ToolTray.length(plan)
        let near = ToolTray.gap, far = near + ToolTray.height
        return switch edge {
        case .leading: CGRect(x: near, y: (area.height - length) / 2, width: ToolTray.height, height: length)
        case .trailing: CGRect(x: area.width - far, y: (area.height - length) / 2, width: ToolTray.height, height: length)
        case .top: CGRect(x: (area.width - length) / 2, y: near + drop, width: length, height: ToolTray.height)
        case .bottom: CGRect(x: (area.width - length) / 2, y: area.height - far, width: length, height: ToolTray.height)
        }
    }

    /// The place nearest a point of the window. The area's diagonals part one from the next.
    func nearest(to point: CGPoint) -> TrayEdge {
        let x = (point.x - area.midX) / max(area.width, 1), y = (point.y - area.midY) / max(area.height, 1)
        guard abs(x) > abs(y) else { return y < 0 ? .top : .bottom }
        return (x < 0) != isRightToLeft ? .leading : .trailing
    }

    /// Where a tray at `edge` lands from a point of the window: there while the finger is still in its place, or else at the nearest.
    func landing(from edge: TrayEdge, at point: CGPoint) -> TrayEdge {
        let inArea = CGPoint(x: isRightToLeft ? area.maxX - point.x : point.x - area.minX, y: point.y - area.minY)
        return frame(at: edge).contains(inArea) ? edge : nearest(to: point)
    }
}

/// The tray in a hold: how far the finger has carried it, and the place it would land at.
@MainActor
@Observable
final class TrayLift {
    /// How far it is from where it stands, the way the words run; nil while it isn't held.
    private(set) var way: CGSize?
    /// The place it would land at, once it has been carried far enough for the places to show.
    private(set) var landing: TrayEdge?
    /// How often it has come down from having been carried.
    private(set) var landings = 0
    /// The pen the hold began on.
    @ObservationIgnored private(set) var pen: UUID?
    /// The touch that holds it.
    @ObservationIgnored private var touch: HeldTouch?
    /// Where each pen last was in the window, and the part of it they show in when they scroll.
    @ObservationIgnored var pens: [UUID: CGRect] = [:]
    @ObservationIgnored var run = CGRect.zero

    /// A hold that goes no further than this was a hold on what is under it.
    static let slack = Space.x3

    /// Lifts the tray by a touch. A held pen opens once it is let go of, so its touch is taken; any other tool keeps its own.
    func pickUp(by touch: HeldTouch, from shelf: [ToolPreset]) {
        pen = run.contains(touch.from) ? shelf.first { pens[$0.id]?.contains(touch.from) == true }?.id : nil
        way = .zero
        landing = nil
        self.touch = touch
        touch.take(fromScrollOnly: pen == nil)
    }

    /// Goes with the finger, taken from the tool under it once the tray is carried off. True when it would land at another place than before.
    @discardableResult
    func carry(from start: CGPoint, to point: CGPoint, over places: TrayPlaces, standingAt edge: TrayEdge) -> Bool {
        guard way != nil else { return false }
        let x = point.x - start.x, y = point.y - start.y
        way = CGSize(width: places.isRightToLeft ? -x : x, height: y)
        guard landing != nil || hypot(x, y) >= Self.slack else { return false }
        let next = places.landing(from: edge, at: point), before = landing
        guard next != before else { return false }
        landing = next
        if before == nil { touch?.take() }
        return before != nil
    }

    /// Lets go of the tray. The place it lands at, or nil if it was never carried away.
    func putDown() -> TrayEdge? {
        defer { (way, landing, touch) = (nil, nil, nil) }
        if landing != nil { landings += 1 }
        return landing
    }

    /// Whatever ends a hold before the finger does leaves the tray where it was, and the finger presses nothing as it lifts.
    func putBack() {
        guard way != nil else { return }
        touch?.take()
        withAnimation(Motion.adaptive(Motion.landing, reduceMotion: UIAccessibility.isReduceMotionEnabled)) { _ = putDown() }
    }
}

extension TrayEdge {
    var side: Edge {
        switch self {
        case .leading: .leading
        case .top: .top
        case .bottom: .bottom
        case .trailing: .trailing
        }
    }

    /// Its name on the screen, where the leading edge is the left one unless the words run from the right.
    func name(_ direction: LayoutDirection) -> String {
        switch seen(direction) {
        case .leading: String(localized: "tray.place.left", defaultValue: "Left")
        case .top: String(localized: "tray.place.top", defaultValue: "Top")
        case .bottom: String(localized: "tray.place.bottom", defaultValue: "Bottom")
        case .trailing: String(localized: "tray.place.right", defaultValue: "Right")
        }
    }

    /// Has VoiceOver say that the tray stands there, before whatever it says as a card closes.
    func announce(_ direction: LayoutDirection) {
        var words = switch seen(direction) {
        case .leading: AttributedString(localized: "Tools on the left")
        case .top: AttributedString(localized: "Tools at the top")
        case .bottom: AttributedString(localized: "Tools at the bottom")
        case .trailing: AttributedString(localized: "Tools on the right")
        }
        words.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(words).post()
    }

    private func seen(_ direction: LayoutDirection) -> TrayEdge {
        guard direction == .rightToLeft, isSide else { return self }
        return self == .leading ? .trailing : .leading
    }
}

extension Motion {
    /// With Reduce Motion the tray fades out where it is, is gone for a moment, and fades in at its place.
    fileprivate static let trayFade: TimeInterval = 0.1, trayGone: TimeInterval = 0.04, trayBlink = trayFade * 2 + trayGone

    /// The tray's move to its place. With Reduce Motion it is made all at once, while the tray is gone.
    static func trayMove(reduceMotion: Bool) -> Animation { reduceMotion ? .linear(duration: 0.01).delay(trayFade + 0.01) : landing }
}

/// Moves the tray from the middle of the pages to its place, or with the finger that carries it, and turns it as it lands.
private struct Carried: ViewModifier {
    let lift: TrayLift
    let edge: TrayEdge
    let stand: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Move: Equatable { let edge: TrayEdge, landings: Int }

    func body(content: Content) -> some View {
        let way = lift.way ?? .zero, fades = reduceMotion ? Move(edge: edge, landings: lift.landings) : nil
        content
            .scaleEffect(lift.way == nil || reduceMotion ? 1 : 1.03)
            .modifier(QuarterTurn(isUpright: edge.isSide, by: .pi / 2))
            .offset(x: stand.width + way.width, y: stand.height + way.height)
            .transaction(value: fades) { if reduceMotion { $0.animation = Motion.trayMove(reduceMotion: true) } }
            .modifier(TrayFade(edge: edge, landings: lift.landings, isOn: reduceMotion))
            .animation(.linear(duration: Motion.trayBlink), value: fades)
    }
}

/// Hides the tray while it moves with Reduce Motion. An animation like the move, it keeps step with it in a busy app, which keyframes don't.
private struct TrayFade: ViewModifier, Animatable {
    let isOn: Bool
    /// Each is 0 or 1: two tell the edges apart and one turns over with every landing, so a move turns at least one and all it turns are in step.
    private var ends: AnimatablePair<AnimatablePair<Double, Double>, Double>

    init(edge: TrayEdge, landings: Int, isOn: Bool) {
        self.isOn = isOn
        ends = AnimatablePair(AnimatablePair(edge.isSide ? 1 : 0, edge == .trailing || edge == .bottom ? 1 : 0), Double(landings % 2))
    }

    nonisolated var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { ends }
        set { ends = newValue }
    }

    func body(content: Content) -> some View {
        // The time since the tray set out or, past the middle, until it is there.
        let time = ([ends.first.first, ends.first.second, ends.second].map { min($0, 1 - $0) }.max() ?? 0) * Motion.trayBlink
        content.opacity(isOn ? max(1 - time / Motion.trayFade, 0) : 1)
    }
}

/// A quarter turn of something already laid out as it will stand, so it begins a quarter back, where it looks as it did.
struct QuarterTurn: GeometryEffect {
    let isUpright: Bool
    let angle: Double
    private var turned: Double

    init(isUpright: Bool, by angle: Double) {
        self.isUpright = isUpright
        self.angle = angle
        turned = isUpright ? 1 : 0
    }

    nonisolated var animatableData: Double {
        get { turned }
        set { turned = newValue }
    }

    nonisolated func effectValue(size: CGSize) -> ProjectionTransform {
        let left = CGAffineTransform(translationX: size.width / 2, y: size.height / 2).rotated(by: (turned - (isUpright ? 1 : 0)) * angle)
        return ProjectionTransform(left.translatedBy(x: -size.width / 2, y: -size.height / 2))
    }
}

/// The deeper shade a tray casts while it is off the page.
private struct LiftedShade: View {
    let lift: TrayLift
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        RoundedRectangle.bar.fill(Color.board)
            .shadow(color: Elevation.shade(dark).opacity(dark ? 0.5 : 0.2), radius: 14, y: 8)
            .animation(Motion.quick) { $0.opacity(lift.way == nil ? 0 : 1) }
    }
}

/// The places the tray can land at, stitched out while it is carried. The nearest is mustard, in a heavier thread.
private struct LandingPlaces: View {
    let places: TrayPlaces
    let lift: TrayLift
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        ZStack {
            if let landing = lift.landing {
                ForEach(TrayEdge.allCases) { edge in
                    let stand = places.frame(at: edge)
                    place(isNearest: edge == landing)
                        .frame(width: stand.width, height: stand.height)
                        .position(x: stand.midX, y: stand.midY)
                }
                .transition(.opacity)
            }
        }
        .animation(Motion.quick, value: lift.landing)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The board is under the mustard too, so that it is seen on dark paper by day and on white paper at night.
    private func place(isNearest: Bool) -> some View {
        let shape = RoundedRectangle.bar
        let thread = contrast == .increased ? Color.ink : isNearest ? Color.mustard.mix(with: .ink, by: 0.5) : Color.ink.opacity(0.7)
        return shape
            .fill(Color.board.opacity(0.7))
            .overlay { if isNearest { shape.fill(Color.mustard.opacity(0.45)) } }
            .overlay { shape.strokeBorder(thread, style: StrokeStyle(lineWidth: isNearest ? 2 : 1.5, dash: [4, 3])) }
    }
}
