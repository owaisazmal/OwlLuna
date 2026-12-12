import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// A Settings strip of a few named stops: the title and what is chosen, a word at each end, and a square knob that
/// settles on a stop. The strip says the title and the stop to VoiceOver itself.
struct StopStrip<Stop: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var selection: Stop
    let stops: [Stop]
    let name: (Stop) -> String
    let low: LocalizedStringKey
    let high: LocalizedStringKey
    let identifier: String
    @Environment(\.layoutDirection) private var direction
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.x2) {
            heading
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 0) {
                    track
                    HStack {
                        end(low)
                        Spacer(minLength: Space.x3)
                        end(high)
                    }
                }
            } else {
                HStack(spacing: Space.x3) {
                    end(low)
                    track
                    end(high)
                }
            }
        }
    }

    private var heading: some View {
        let label = Text(title), readout = Text(name(selection)).foregroundStyle(Color.textSecondary)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.x3) {
                label.lineLimit(1)
                Spacer(minLength: Space.x2)
                readout.lineLimit(1)
            }
            VStack(alignment: .leading, spacing: 2) {
                label
                readout
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityHidden(true)
    }

    private var track: some View {
        StopTrack(level: $selection, stops: stops, label: Text(title), value: Text(name(selection)),
                  identifier: identifier, flipped: direction == .rightToLeft)
    }

    private func end(_ word: LocalizedStringKey) -> some View {
        Text(word)
            .font(.footnote)
            .foregroundStyle(Color.textSecondary)
            .fixedSize()
            .accessibilityHidden(true)
    }
}

/// The well the knob slides in, a mustard mark at each stop. The knob follows a sideways slide and settles on the nearest stop.
private struct StopTrack<Stop: Hashable>: View {
    @Binding var level: Stop
    let stops: [Stop]
    let label: Text
    let value: Text
    let identifier: String
    let flipped: Bool
    /// Where the knob's middle is while it is slid, and how far from it the touch took hold.
    @State private var slide: (x: CGFloat, grip: CGFloat)?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let travel = max(proxy.size.width - StripKnob.width, 1), middle = proxy.size.height / 2
            let x = { (stop: Stop) in StripKnob.width / 2 + travel * along(place(of: stop)) }
            ZStack {
                Color.clear
                    .well(in: RoundedRectangle.thumb)
                    .frame(height: 16)
                ForEach(stops, id: \.self) { stop in
                    Rectangle()
                        .fill(Color.mustard)
                        .overlay { if contrast == .increased { Rectangle().strokeBorder(plateEdge(contrast), lineWidth: 0.5) } }
                        .frame(width: 3, height: 20)
                        .position(x: x(stop), y: middle)
                }
                StripKnob()
                    .position(x: slide?.x ?? x(level), y: middle)
                    .animation(slide == nil && !reduceMotion ? Motion.quick : nil, value: level)
            }
            .contentShape(Rectangle())
            .gesture(StripHold { location, phase in
                let knob = x(level)
                switch phase {
                case .tap:
                    choose(nearest(to: location.x, travel: travel))
                case .began:
                    slide = (knob, abs(location.x - knob) <= 22 ? location.x - knob : 0)
                    fallthrough
                case .moved:
                    guard let held = slide else { return }
                    let moved = min(max(location.x - held.grip, StripKnob.width / 2), StripKnob.width / 2 + travel)
                    slide = (moved, held.grip)
                    choose(nearest(to: moved, travel: travel))
                case .ended:
                    withAnimation(reduceMotion ? nil : Motion.quick) { slide = nil }
                }
            })
            .focusable()
            .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                switch press.key {
                case .leftArrow: step(flipped ? 1 : -1)
                case .rightArrow: step(flipped ? -1 : 1)
                case .upArrow: step(1)
                default: step(-1)
                }
                return .handled
            }
            .sensoryFeedback(.selection, trigger: level)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(value)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
            // A tap from Voice Control or VoiceOver lands on the knob, which leaves the stop as it is.
            .accessibilityActivationPoint(UnitPoint(x: x(level) / max(proxy.size.width, 1), y: 0.5))
            .accessibilityIdentifier(identifier)
        }
        .frame(height: 44)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func place(of stop: Stop) -> CGFloat {
        guard stops.count > 1, let index = stops.firstIndex(of: stop) else { return 0 }
        return CGFloat(index) / CGFloat(stops.count - 1)
    }

    private func along(_ place: CGFloat) -> CGFloat {
        flipped ? 1 - place : place
    }

    /// The stop whose mark is nearest a point across the strip.
    private func nearest(to x: CGFloat, travel: CGFloat) -> Stop {
        let place = along(min(max((x - StripKnob.width / 2) / travel, 0), 1))
        let index = Int((place * CGFloat(stops.count - 1)).rounded())
        return stops[min(max(index, 0), stops.count - 1)]
    }

    private func step(_ by: Int) {
        guard let index = stops.firstIndex(of: level) else { return }
        choose(stops[min(max(index + by, 0), stops.count - 1)])
    }

    private func choose(_ stop: Stop) {
        if stop != level { level = stop }
    }
}

/// A tap, or a slide that starts sideways, on the strip. A slide that starts up or down is left to whatever scrolls.
private struct StripHold: UIGestureRecognizerRepresentable {
    enum Phase { case tap, began, moved, ended }

    let changed: (CGPoint, Phase) -> Void

    func makeUIGestureRecognizer(context: Context) -> StripHoldRecognizer { StripHoldRecognizer() }

    func handleUIGestureRecognizerAction(_ recognizer: StripHoldRecognizer, context: Context) {
        let location = context.converter.localLocation
        switch recognizer.state {
        case .began: changed(location, .began)
        case .changed: changed(location, .moved)
        case .ended: changed(location, recognizer.isTap ? .tap : .ended)
        case .cancelled: changed(location, .ended)
        default: break
        }
    }
}

/// Waits until the touch has moved a few points: across, it is a slide and the page around it must not scroll; up or
/// down, it gives way. Lifted before that, it is a tap.
private final class StripHoldRecognizer: UIGestureRecognizer {
    private(set) var isTap = false
    private var touch: UITouch?
    private var start = CGPoint.zero
    private var last = CGPoint.zero

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard touch == nil, let first = touches.first else {
            touches.forEach { ignore($0, for: event) }
            return
        }
        touch = first
        start = first.location(in: nil)
        last = start
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch, touches.contains(touch) else { return }
        last = touch.location(in: nil)
        switch state {
        case .possible:
            let dx = last.x - start.x, dy = last.y - start.y
            guard hypot(dx, dy) >= 6 else { return }
            state = abs(dx) >= abs(dy) ? .began : .failed
        case .began, .changed:
            state = .changed
        default:
            break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch, touches.contains(touch) else { return }
        last = touch.location(in: nil)
        if state == .possible { isTap = true }
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch, touches.contains(touch) else { return }
        state = state == .possible ? .failed : .cancelled
    }

    override func reset() {
        touch = nil
        isTap = false
    }

    override func location(in view: UIView?) -> CGPoint {
        view?.convert(last, from: nil) ?? last
    }

    override func shouldBeRequiredToFail(by other: UIGestureRecognizer) -> Bool {
        other is UIPanGestureRecognizer
    }
}
