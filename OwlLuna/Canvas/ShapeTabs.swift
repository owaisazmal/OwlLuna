import UIKit
import PencilKit

/// A point of a held shape as the lasso's overlay shows it: the handle in its page's points, where it stands in the
/// stack, and what VoiceOver says of it.
struct ShapeTab: Equatable {
    let handle: ShapeHandle
    /// In stack points.
    let at: CGPoint
    let label: String
    let value: String?
    let adjustable: Bool

    /// The tabs of `shape`, on a page whose top left corner stands at `origin` in the stack.
    static func tabs(of shape: SnappedShape, origin: CGPoint, locale: Locale = .current) -> [ShapeTab] {
        ShapeGeometry.handles(of: shape).map { handle in
            ShapeTab(handle: handle, at: CGPoint(x: handle.point.x + origin.x, y: handle.point.y + origin.y), label: ShapeReadout.label(of: handle),
                     value: ShapeReadout.spoken(shape, handle: handle, locale: locale), adjustable: ShapeGeometry.stepped(handle, of: shape, up: true) != nil)
        }
    }
}

/// What the tag beside a dragged point and VoiceOver say of a shape. Page points are 1/72 inch, shown in centimetres,
/// or in inches where the region measures in them.
enum ShapeReadout {
    static func length(_ points: CGFloat, locale: Locale = .current) -> String {
        let inches = Double(points) / 72
        let imperial = locale.measurementSystem == .us
        let measure = imperial ? Measurement(value: inches, unit: UnitLength.inches) : Measurement(value: inches * 2.54, unit: UnitLength.centimeters)
        return measure.formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(imperial ? 2 : 1))).locale(locale))
    }

    static func angle(_ degrees: CGFloat, locale: Locale = .current) -> String {
        let whole = Int(degrees.rounded()) % 360
        return Measurement(value: Double(whole), unit: UnitAngle.degrees)
            .formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(0))).locale(locale))
    }

    /// The tag's words, or nil for a shape with nothing simple to measure.
    static func tag(_ shape: SnappedShape, locale: Locale = .current) -> String? {
        switch ShapeGeometry.measure(shape) {
        case .line(let length, let degrees): String(localized: "\(Self.length(length, locale: locale)) · \(angle(degrees, locale: locale))")
        case .rectangle(let width, let height): String(localized: "\(length(width, locale: locale)) × \(length(height, locale: locale))")
        case .circle(let radius): String(localized: "Radius \(length(radius, locale: locale))")
        case .ellipse(let radii): String(localized: "Radii \(length(radii.width, locale: locale)) × \(length(radii.height, locale: locale))")
        case nil: nil
        }
    }

    /// What VoiceOver says of a handle's shape: a line's length and angle, a rectangle's size, a circle's radius, the
    /// radius an ellipse's handle sets.
    static func spoken(_ shape: SnappedShape, handle: ShapeHandle, locale: Locale = .current) -> String? {
        switch ShapeGeometry.measure(shape) {
        case .line(let length, let degrees): String(localized: "\(Self.length(length, locale: locale)), \(angle(degrees, locale: locale))")
        case .rectangle(let width, let height): String(localized: "\(length(width, locale: locale)) by \(length(height, locale: locale))")
        case .circle(let radius): length(radius, locale: locale)
        case .ellipse(let radii): length(handle.index == 0 ? radii.width : radii.height, locale: locale)
        case nil: nil
        }
    }

    static func label(of handle: ShapeHandle) -> String {
        switch handle.kind {
        case .end: handle.index == 0 ? String(localized: "Start") : String(localized: "End")
        case .corner: String(localized: "Corner \(handle.index + 1)")
        case .radius: String(localized: "Radius")
        case .axis: handle.index == 0 ? String(localized: "shape.width", defaultValue: "Width") : String(localized: "shape.height", defaultValue: "Height")
        }
    }
}

/// A square tab on a point of a held shape, in the middle of a fingertip's room. The overlay takes its touches; an
/// assistive technology steps it up or down.
final class ShapeGrip: UIView {
    var onStep: ((_ up: Bool) -> Void)?
    private let tab = UIView()

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: InkBoxLayout.reach * 2, height: InkBoxLayout.reach * 2))
        tab.frame = CGRect(x: bounds.midX - Grip.tab / 2, y: bounds.midY - Grip.tab / 2, width: Grip.tab, height: Grip.tab)
        tab.backgroundColor = Grip.fill
        tab.layer.cornerRadius = 2
        tab.layer.borderWidth = 1
        tab.isUserInteractionEnabled = false
        addSubview(tab)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func colour(_ traits: UITraitCollection) {
        tab.layer.borderColor = Grip.edge(traits)
    }

    func show(_ shown: ShapeTab) {
        let kind = switch shown.handle.kind {
        case .end: "end"
        case .corner: "corner"
        case .radius: "radius"
        case .axis: "axis"
        }
        accessibilityIdentifier = "page.shape.\(kind).\(shown.handle.index)"
        accessibilityLabel = shown.label
        accessibilityValue = shown.value
        accessibilityTraits = shown.adjustable ? .adjustable : []
    }

    override func accessibilityIncrement() { onStep?(true) }
    override func accessibilityDecrement() { onStep?(false) }
}

/// The small ink plate beside a dragged point that says how long, how large or how far turned the shape is.
final class MeasureTag: UIView {
    private let label = UILabel()
    private static let padding = CGSize(width: 8, height: 4)
    /// How far from the dragged point's middle the tag keeps, so the finger on it doesn't cover the tag.
    private static let clearance: CGFloat = 34

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .labelInk
        layer.cornerRadius = Radius.plate
        layer.borderWidth = 1
        label.textColor = .labelCream
        label.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold), maximumPointSize: 20)
        label.adjustsFontForContentSizeCategory = true
        addSubview(label)
        isUserInteractionEnabled = false
        // VoiceOver hears the same on the tab's value.
        accessibilityElementsHidden = true
        colour()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.colour() }
    }

    required init?(coder: NSCoder) { fatalError() }

    private func colour() {
        layer.borderColor = UIColor.labelCream.resolvedColor(with: traitCollection).withAlphaComponent(0.4).cgColor
    }

    /// Shows `text` over `point`, or under it where there is no room above, kept inside `area`.
    func show(_ text: String?, near point: CGPoint, in area: CGRect) {
        guard let text else { isHidden = true; return }
        isHidden = false
        label.text = text
        let fit = label.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        let size = CGSize(width: ceil(fit.width) + Self.padding.width * 2, height: ceil(fit.height) + Self.padding.height * 2)
        var y = point.y - Self.clearance - size.height / 2
        if y - size.height / 2 < area.minY + 4 { y = point.y + Self.clearance + size.height / 2 }
        let x = min(max(point.x, area.minX + 4 + size.width / 2), max(area.maxX - 4 - size.width / 2, area.minX + 4 + size.width / 2))
        bounds = CGRect(origin: .zero, size: size)
        center = CGPoint(x: x, y: y)
        label.frame = bounds.insetBy(dx: Self.padding.width, dy: Self.padding.height)
    }
}

/// A tab of a held shape being dragged: the handle in its page's points, the shape as it was when the drag began, and
/// where in the stack the touch came down. The shape follows the touch, a line's end snapping level, upright or diagonal.
struct ShapeReshaping {
    let handle: ShapeHandle
    let shape: SnappedShape
    let page: UUID
    let index: Int
    let stroke: PKStroke
    let start: CGPoint
    /// The ink's colour as the page shows it.
    let color: UIColor
    /// The page, in its own points: the dragged point stays on it.
    let bounds: CGRect
    private(set) var latest: SnappedShape
    private(set) var snapped = false

    init(handle: ShapeHandle, shape: SnappedShape, page: UUID, index: Int, stroke: PKStroke, start: CGPoint, color: UIColor, bounds: CGRect) {
        self.handle = handle
        self.shape = shape
        self.page = page
        self.index = index
        self.stroke = stroke
        self.start = start
        self.color = color
        self.bounds = bounds
        latest = shape
    }

    /// Follows the touch, now at `point` in stack points. True when a line's end has just settled on a snapped direction.
    /// The point is kept on the page; where snapping or a shortest side would take it off, it isn't snapped, or stays put.
    mutating func follow(_ point: CGPoint) -> Bool {
        let target = CGPoint(x: min(max(handle.point.x + point.x - start.x, bounds.minX), bounds.maxX),
                             y: min(max(handle.point.y + point.y - start.y, bounds.minY), bounds.maxY))
        for snapping in [true, false] {
            let moved = ShapeGeometry.moving(handle, of: shape, to: target, rectangle: .keepsRectangle, snapsAngle: snapping)
            guard Self.keeps(handle, of: moved, on: bounds) else { continue }
            latest = moved
            let now = snapping && ShapeGeometry.snaps(handle, of: shape, to: target)
            defer { snapped = now }
            return now && !snapped
        }
        return false
    }

    /// Whether the handle of the shape lies on the page, give or take half a point.
    static func keeps(_ handle: ShapeHandle, of shape: SnappedShape, on bounds: CGRect) -> Bool {
        ShapeGeometry.point(of: handle, in: shape).map { bounds.insetBy(dx: -0.5, dy: -0.5).contains($0) } ?? true
    }

    /// A highlighter's outline is drawn see-through, as the page shows it; on a dark page the colour turns as PencilKit turns it.
    static func color(of stroke: PKStroke, dark: Bool) -> UIColor {
        let color = dark ? PKInkingTool.convertColor(stroke.ink.color, from: .light, to: .dark) : stroke.ink.color
        return stroke.ink.inkType == .marker ? color.withAlphaComponent(0.5) : color
    }

    /// About as broad as the stroke is drawn, in stack points: the nibs `ShapeSnap.pointSize` widens are taken back.
    static func width(of stroke: PKStroke) -> CGFloat {
        let size = stroke.path.first?.size.width ?? 2
        let drawn: CGFloat = switch stroke.ink.inkType {
        case .pen, .monoline, .fountainPen: max(2 * (size - 2), 1)
        default: max(size, 1)
        }
        let own = stroke.transform
        return drawn * abs(own.a * own.d - own.b * own.c).squareRoot()
    }
}
