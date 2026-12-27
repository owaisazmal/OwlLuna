import SwiftUI

/// The wheel a held Undo or Redo brings out: ribs seen edge on, one for each step, that turn under a fixed pointer.
/// Dragged left it goes back through the steps and right it goes forward, the pages following. The mustard rib is
/// where it began. It stays out once let go of, to be turned again, until the page is tapped or written on.
struct UndoWheel: View {
    let session: EditorSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let size = CGSize(width: 244, height: 116)
    /// How far a drag goes for a step: as far as a rib moves in the middle of the wheel.
    static let rib: CGFloat = 12

    /// Where the wheel's middle goes in `area` to stand clear of the button that brought it out: under it, or over it in
    /// the lower half, or to its side where the buttons run down a rail. With no button to stand by it is in the middle.
    static func centre(by button: CGRect?, beside: Bool, in area: CGRect, gap: CGFloat = Space.x3) -> CGPoint {
        guard let button else { return CGPoint(x: area.midX, y: area.midY) }
        let reach = CGSize(width: size.width / 2 + gap, height: size.height / 2 + gap)
        let x = !beside ? button.midX : button.midX > area.midX ? button.minX - reach.width : button.maxX + reach.width
        let y = beside ? button.midY : button.midY > area.midY ? button.minY - reach.height : button.maxY + reach.height
        return CGPoint(x: min(max(x, area.minX + reach.width), max(area.maxX - reach.width, area.minX + reach.width)),
                       y: min(max(y, area.minY + reach.height), max(area.maxY - reach.height, area.minY + reach.height)))
    }

    var body: some View {
        GeometryReader { proxy in
            if let turn = session.undoTurn {
                let area = proxy.frame(in: .global), centre = Self.centre(by: turn.button, beside: turn.isBeside, in: area)
                ZStack {
                    // Where a finger draws, a tap that puts the wheel away must not leave a dot and end what could be redone.
                    if session.dish == nil, session.canvas?.fingersDraw == true {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { session.undoTurn = nil }
                            .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in session.undoTurn = nil })
                            .accessibilityHidden(true)
                    }
                    WheelBoard(session: session, turn: turn)
                        .position(x: centre.x - area.minX, y: centre.y - area.minY)
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .animation(Motion.adaptive(Motion.quick, reduceMotion: reduceMotion), value: session.undoTurn == nil)
        .onChange(of: session.mode) { _, mode in
            if ![.writing, .focus, .selecting].contains(mode) { session.undoTurn = nil }
        }
        .onChange(of: session.isEditingText) { _, editing in if editing { session.undoTurn = nil } }
    }
}

private struct WheelBoard: View {
    let session: EditorSession
    let turn: UndoTurn
    @AccessibilityFocusState private var isRead: Bool
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            WheelRibs(place: turn.place, start: turn.start, total: turn.total, strong: contrast == .increased)
                .animation(turn.isHeld || reduceMotion ? nil : Motion.quick, value: turn.place)
                .frame(height: 44)
                .clipShape(RoundedRectangle.plate)
                .well(in: RoundedRectangle.plate)
                .overlay { RoundedRectangle(cornerRadius: 1).fill(Color.accentColor).frame(width: 4, height: 52) }
                .scaleEffect(x: direction == .rightToLeft ? -1 : 1)
            HStack {
                Image(systemName: "arrow.uturn.backward").opacity(turn.wanted > 0 ? 1 : 0.35)
                Spacer()
                Image(systemName: "arrow.uturn.forward").opacity(turn.wanted < turn.total ? 1 : 0.35)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.ink)
        }
        .dynamicTypeSize(...barTextLimit)
        .padding(.horizontal, Space.x3)
        .frame(width: UndoWheel.size.width, height: UndoWheel.size.height)
        .board(in: RoundedRectangle.bar)
        .overlay { WheelTouch(turn: turn) }
        .accessibilityElement()
        .accessibilityLabel(Text("Undo and Redo"))
        .accessibilityValue(Text(spoken))
        .accessibilityAdjustableAction { way in
            switch way {
            case .increment: turn.turn(to: turn.wanted + 1)
            case .decrement: turn.turn(to: turn.wanted - 1)
            @unknown default: break
            }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { session.undoTurn = nil }
        .accessibilityFocused($isRead)
        .accessibilityIdentifier("editor.undo.wheel")
        .onAppear { isRead = true }
    }

    private var title: String {
        switch turn.offset {
        case 0: turn.name.isEmpty ? String(localized: "Undo and Redo") : turn.name
        case ..<0: String(localized: "\(-turn.offset) back")
        default: String(localized: "\(turn.offset) forward")
        }
    }

    private var spoken: String {
        switch turn.offset {
        case 0: String(localized: "Where you began")
        case ..<0: String(localized: "\(-turn.offset) steps back")
        default: String(localized: "\(turn.offset) steps forward")
        }
    }
}

/// The ribs round the near side of the wheel, thinner and closer together towards its edges.
private struct WheelRibs: View, Animatable {
    var place: Double
    let start: Int
    let total: Int
    let strong: Bool

    nonisolated var animatableData: Double {
        get { place }
        set { place = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let radius = size.width / 2 - 8, apart = Double(UndoWheel.rib / radius), seen = Int(1.45 / apart) + 1
            let middle = Int(place.rounded())
            for rib in max(middle - seen, 0)...max(min(middle + seen, total), max(middle - seen, 0)) {
                let angle = (place - Double(rib)) * apart
                guard abs(angle) < 1.45 else { continue }
                let facing = cos(angle), began = rib == start
                let width = max(0.6, 2.4 * facing) + (began ? 1.6 : 0), height = size.height - (began ? 4 : 14)
                let bar = CGRect(x: size.width / 2 + radius * sin(angle) - width / 2, y: (size.height - height) / 2, width: width, height: height)
                context.fill(Path(bar), with: .color(began ? .mustard : .ink.opacity(strong ? 0.6 + 0.4 * facing : 0.25 + 0.5 * facing)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Takes a finger or the Pencil anywhere on the wheel's board and turns the wheel with it.
private struct WheelTouch: UIViewRepresentable {
    let turn: UndoTurn

    func makeUIView(context: Context) -> TouchView { TouchView() }
    func updateUIView(_ view: TouchView, context: Context) { view.turn = turn }

    final class TouchView: UIView {
        var turn: UndoTurn?
        private var start: CGPoint?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard start == nil, let touch = touches.first else { return }
            start = touch.location(in: nil)
            follow(touch, .began)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let touch = touches.first { follow(touch, .changed) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }

        private func end(_ touches: Set<UITouch>) {
            if let touch = touches.first { follow(touch, .ended) }
            start = nil
        }

        private func follow(_ touch: UITouch, _ stage: HeldTouch.Stage) {
            guard let start else { return }
            turn?.follow(HeldTouch(stage: stage, from: start, to: touch.location(in: nil), isPencil: touch.type == .pencil, view: self))
        }
    }
}

/// A tick for each rib that goes by: in the Pencil when the Pencil turns the wheel, and otherwise in the device.
@MainActor
final class WheelTicks {
    private let finger = UISelectionFeedbackGenerator()
    private var pencil: UICanvasFeedbackGenerator?

    func tick(under touch: HeldTouch) {
        guard touch.isPencil else { return finger.selectionChanged() }
        let generator = pencil.flatMap { $0.view === touch.view ? $0 : nil } ?? UICanvasFeedbackGenerator(view: touch.view)
        pencil = generator
        generator.alignmentOccurred(at: touch.view.convert(touch.to, from: nil))
    }
}

private struct UndoHold: ViewModifier {
    let session: EditorSession
    let beside: Bool
    let clearing: CGRect?

    func body(content: Content) -> some View {
        content
            .background {
                if session.canTurnUndo {
                    HoldProbe(draggable: false, followed: { session.undoTurn?.follow($0) }) { button in
                        session.beginUndoTurn(by: clearing ?? button.convert(button.bounds, to: nil), beside: beside)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                }
            }
            .accessibilityAction(named: Text("Open Undo Wheel")) { session.beginUndoTurn(by: clearing, beside: beside) }
    }
}

extension View {
    /// Undo or Redo, held, brings out the wheel, and the same touch turns it. The wheel stands clear of the button, or of
    /// `clearing`, in the window's points, and to its `beside` where the buttons run down a rail.
    func undoHold(_ session: EditorSession, beside: Bool = false, clearing: CGRect? = nil) -> some View {
        modifier(UndoHold(session: session, beside: beside, clearing: clearing))
    }
}
