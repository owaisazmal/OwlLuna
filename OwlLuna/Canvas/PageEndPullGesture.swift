import CoreGraphics

/// The rules of a pull past the last page, along the one axis it pulls on. Only a drag begun at the end pulls, and
/// only while the finger is down; letting go once it has gone `reach` past where it began adds a page.
struct PageEndPullGesture {
    /// A drag begun this close to the end counts as begun at it: easing back from a pull before letting go can leave
    /// the pages a few points short of the end.
    static let slack: CGFloat = 24
    /// A lift still moving faster than this along the pull, in points a second, is a fling rather than a pull let go:
    /// a second flick to reach the end adds no page. A pull let go mid-drag lifts near 500, a flick at 1,000 or more.
    static let flingSpeed: CGFloat = 800

    let reach: CGFloat
    /// Where the pull counts from: the end, or further on when the drag caught the pages past it in a bounce.
    private(set) var start: CGFloat?
    /// 0 at the start, 1 where letting go adds a page; it runs past 1.
    private(set) var progress: CGFloat = 0

    init(reach: CGFloat) {
        self.reach = reach
    }

    var isPulling: Bool { start != nil }
    var isArmed: Bool { isPulling && progress >= 1 }

    /// A drag began with the scroll at `offset` and its end at `end`.
    mutating func begin(at offset: CGFloat, end: CGFloat, allowed: Bool) {
        start = allowed && offset >= end - Self.slack ? max(offset, end) : nil
        progress = 0
    }

    /// Follows the drag. True the moment it arms, for the one tap of feedback.
    @discardableResult
    mutating func move(to offset: CGFloat) -> Bool {
        guard let start else { return false }
        let wasArmed = isArmed
        progress = max(0, offset - start) / max(reach, 1)
        return isArmed && !wasArmed
    }

    /// The finger lifted, moving `velocity` points a second along the pull: whether a page is added. The pull is
    /// over either way.
    mutating func end(velocity: CGFloat = 0) -> Bool {
        defer { cancel() }
        return isArmed && velocity < Self.flingSpeed
    }

    mutating func cancel() {
        start = nil
        progress = 0
    }

    /// The room a pull of `room` points opens past `edge`: under the page, as wide as it, or beside it, as tall as it.
    static func frame(_ side: PageEndPull.Side, page: CGRect, edge: CGFloat, room: CGFloat) -> CGRect {
        let room = max(room, 0)
        return switch side {
        case .below: CGRect(x: page.minX, y: edge, width: page.width, height: room)
        case .trailing: CGRect(x: edge, y: page.minY, width: room, height: page.height)
        }
    }
}
