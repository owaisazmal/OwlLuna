import SwiftUI
import PencilKit

/// The tools on one board at an edge of the pages: the pens, the eraser, the lasso and the shortcuts chosen to stand beside them.
struct ToolTray: View {
    let session: EditorSession
    /// The width of the pane the tray stands in.
    let room: CGFloat
    /// Down the vertical bar of an iPhone Duo the tray is a column of the pens, the eraser and the lasso.
    var vertical = false
    /// Along the band across the top of an opened iPhone Duo held upright it is the same, in a row.
    var inBand = false
    /// Where a tray that isn't in either stands at each edge, and the hold that carries it from one to another.
    var places: TrayPlaces?
    var lift: TrayLift?
    let use: (ToolExtra) -> Void
    @State private var toolbox = Toolbox.shared
    @State private var hidden: Edge.Set = []
    @State private var editing: UUID?
    @State private var editingEraser = false
    @State private var customising = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.layoutDirection) private var direction

    static let height: CGFloat = 48
    /// What is left under the tray, above the home indicator's margin or the zoom window.
    static let gap = Space.x2
    /// What the tray takes of the editor at the top or a side, where it has a lane of its own: itself and the gap outside it.
    static let lane = height + gap
    static let slot: CGFloat = 38
    static let button: CGFloat = 44
    private static let inset = Space.x2
    private static let rule: CGFloat = 17
    private static let margin = Space.x4
    private static let fade: CGFloat = 20
    /// The eraser, the lasso, the customise menu, the rules between them and the board's ends.
    private static let fixed: CGFloat = button * 3 + rule * 2 + inset * 2

    /// How a tray is shared out: the length its pens get, in which they scroll if it is short, and how many shortcuts show.
    struct Plan: Equatable {
        var pens: CGFloat
        var extras: Int
        /// There is no room for even one pen beside the rest, so everything scrolls together and nothing gives way.
        var scrolls = false
    }

    private static func need(_ pens: Int) -> CGFloat { CGFloat(pens + (pens < ToolShelf.limit ? 1 : 0)) * slot }

    static func length(_ plan: Plan) -> CGFloat { plan.pens + CGFloat(plan.extras) * button + fixed }

    /// The eraser, the lasso and the customise menu always show. Shortcuts give way, the last first and down to `kept`, until three pens fit.
    static func plan(pens: Int, extras: Int, kept: Int = 0, room: CGFloat) -> Plan {
        let need = need(pens)
        let space: CGFloat = room - margin * 2 - fixed
        var shown = extras
        while shown > kept, space - CGFloat(shown) * button < min(need, slot * 3) { shown -= 1 }
        return Plan(pens: max(min(need, space - CGFloat(shown) * button), slot), extras: shown)
    }

    /// Upright, every pen shows before any shortcut does but the `kept`. With no others left the pens scroll, down to one of them.
    static func uprightPlan(pens: Int, extras: Int, kept: Int = 0, room: CGFloat) -> Plan {
        let need = need(pens), space = room - fixed - CGFloat(kept) * button
        guard space >= slot else { return Plan(pens: need, extras: extras, scrolls: true) }
        return Plan(pens: min(need, space), extras: min(max(Int((space - need) / button), 0) + kept, extras))
    }

    /// The shortcuts in the tray, or the first `count` of them. While the strip of shapes is out the last place is Shapes', which puts it away.
    static func shortcuts(of toolbox: Toolbox, upTo count: Int = .max) -> [ToolExtra] {
        let isOut = toolbox.shape != nil
        let all = ToolExtra.allCases.filter { toolbox.extras.contains($0) || isOut && $0 == .shapes }
        guard isOut, all.count > count else { return Array(all.prefix(count)) }
        return all.filter { $0 != .shapes }.prefix(max(count - 1, 0)) + [.shapes]
    }

    /// The strip of shapes keeps within the pane while the tray does, its buttons narrowing as far as their wells when they must.
    static func shapeButton(room: CGFloat) -> CGFloat {
        min(button, max(ToolSwatch.side, (room - margin * 2 - rule - inset * 2) / CGFloat(ShapeKind.allCases.count + 1)))
    }

    private var isUpright: Bool { places != nil && toolbox.edge.isSide }
    /// Whether the pens run down the tray.
    private var turned: Bool { vertical || isUpright }
    /// At the largest text sizes a hold shows a tool's name large instead. With the dish or the undo wheel out, it may be theirs.
    private var isMovable: Bool { lift != nil && !textSize.isAccessibilitySize && session.dish == nil && session.undoTurn == nil }
    /// A pane too narrow for a card beside an upright tray has it under its button, as in a row.
    private var opensBeside: Bool {
        guard let places, isUpright else { return false }
        return places.area.width >= Self.lane + (textSize > .accessibility2 ? 440 : 344) + Space.x2
    }

    var body: some View {
        if vertical { column } else if inBand { row } else if let places, let lift { tray(places, lift) }
    }

    /// The pens scroll when the column is too short for them all. With no room for even one beside the rest, everything scrolls together.
    private var column: some View {
        let pens = toolbox.shelf.usable
        let need = Self.need(pens.count), rest = Space.x1 * 2 + 1 + Self.button * 3
        return GeometryReader { proxy in
            let scrolls = proxy.size.height < Self.slot + rest
            VStack(spacing: 0) {
                if scrolls {
                    penRow(pens, axis: .vertical) { columnTools }
                        .mask { edgeFade(true, axis: .vertical) }
                } else {
                    penRow(pens, axis: .vertical)
                        .frame(maxHeight: need)
                        .mask { edgeFade(true, axis: .vertical) }
                    columnTools
                }
            }
            .onChange(of: scrolls) { (editing, editingEraser) = (nil, false) }
        }
        .frame(width: Self.button)
        .frame(maxHeight: need + rest)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Tools"))
        .accessibilityIdentifier("editor.tools.tray")
    }

    /// What follows the pens in the column.
    @ViewBuilder
    private var columnTools: some View {
        Rectangle().fill(Color.hairline).frame(width: 24, height: 1).padding(.vertical, Space.x1)
        eraserButton.id(ToolChoice.eraser)
        lassoButton.id(ToolChoice.lasso)
        ToolsCard(session: session, use: use)
    }

    /// The pens scroll when the band leaves too little room for them all.
    private var row: some View {
        let pens = toolbox.shelf.usable
        let slots = CGFloat(pens.count + (toolbox.shelf.isFull ? 0 : 1))
        return HStack(spacing: 0) {
            penRow(pens)
                .frame(maxWidth: slots * Self.slot)
                .frame(height: Self.button)
                .mask { edgeFade(true) }
            rule
            eraserButton
            lassoButton
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Tools"))
        .accessibilityIdentifier("editor.tools.tray")
    }

    private func tray(_ places: TrayPlaces, _ lift: TrayLift) -> some View {
        let edge = toolbox.edge, across = !edge.isSide, axis = across ? Axis.horizontal : .vertical
        let pens = toolbox.shelf.usable
        let plan = places.plan(at: edge), extras = Self.shortcuts(of: toolbox, upTo: plan.extras)
        // Pens that all fit have no edge to fade at, whatever the scroll view last said: its word on a first
        // layout, when the tray has no width yet, isn't always taken back.
        let scrolls = plan.pens < Self.need(pens.count) - 0.5
        // While the tray is carried its strip of shapes is put away.
        let stripEdge = lift.landing == nil ? edge : nil
        return Group {
            if plan.scrolls {
                penRow(pens, axis: .vertical) { tools(extras) }
                    .mask { edgeFade(true, axis: .vertical) }
            } else {
                (across ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
                    penRow(pens, axis: axis)
                        .frame(width: across ? plan.pens : Self.button, height: across ? Self.button : plan.pens)
                        .mask { edgeFade(scrolls, axis: axis) }
                    tools(extras)
                }
            }
        }
        .padding(across ? .horizontal : .vertical, Self.inset)
        .frame(width: across ? nil : Self.height, height: across ? Self.height : places.frame(at: edge).height)
        .background { if isMovable { HoldProbe(draggable: true, followed: { follow($0, over: places, lift) }) { _ in } } }
        .board(in: RoundedRectangle.bar)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Tools"))
        .accessibilityIdentifier("editor.tools.tray")
        .overlay {
            // The strip is as thick as the tray and stands a gap from it, on the pages' side.
            ZStack {
                if toolbox.shape != nil, let stripEdge {
                    ShapeStrip(session: session, toolbox: toolbox, button: across ? Self.shapeButton(room: room) : Self.button, axis: axis, room: places.depth)
                        .offset(x: stripEdge == .leading ? Self.lane : stripEdge == .trailing ? -Self.lane : 0,
                                y: stripEdge == .top ? Self.lane : stripEdge == .bottom ? -Self.lane : 0)
                        .id(stripEdge)
                        .transition(.opacity)
                }
            }
            .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: stripEdge)
        }
        .environment(\.panelsOpenBeside, opensBeside)
        .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: toolbox.shape == nil)
        // The buttons are other views once everything scrolls, and a card can't pass from one to the other.
        .onChange(of: plan.scrolls) { (editing, editingEraser, customising) = (nil, false, false) }
    }

    /// What follows the pens.
    @ViewBuilder
    private func tools(_ extras: [ToolExtra]) -> some View {
        rule
        upright(eraserButton)
        upright(lassoButton)
        rule
        ForEach(extras) { upright(extraButton($0)) }
        upright(customiseButton)
    }

    /// A tool stays upright while the tray turns under it.
    private func upright(_ tool: some View) -> some View {
        tool.animation(Motion.trayMove(reduceMotion: reduceMotion)) { $0.modifier(QuarterTurn(isUpright: isUpright, by: -.pi / 2)) }
    }

    /// Lifts the tray when it is held, and lands it at the nearest edge. A pen held and let go of where it was opens instead.
    private func follow(_ touch: HeldTouch, over places: TrayPlaces, _ lift: TrayLift) {
        switch touch.stage {
        case .began:
            // While the Pencil writes, what rests here is the writing hand. It holds nothing, and presses nothing as it lifts.
            guard touch.isPencil || session.canvas?.pencilIsNear != true else { return touch.take() }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(Motion.adaptive(Motion.quick, reduceMotion: reduceMotion)) { lift.pickUp(by: touch, from: toolbox.shelf.usable) }
        case .changed:
            if lift.carry(from: touch.from, to: touch.to, over: places, standingAt: toolbox.edge) { UISelectionFeedbackGenerator().selectionChanged() }
        case .ended:
            guard lift.way != nil else { return }
            let landing = withAnimation(Motion.adaptive(Motion.landing, reduceMotion: reduceMotion)) {
                let landing = lift.putDown()
                if let landing, !touch.isCancelled { toolbox.setEdge(landing) }
                return landing
            }
            // The tool goes from under a pointer that rests where it let go, and would leave its highlight there.
            if landing != nil { touch.view.hostScreen.map(HoverKeeper.clear) }
            guard !touch.isCancelled else { return }
            if let landing {
                landing.announce(direction)
            } else if let pen = toolbox.shelf.usable.first(where: { $0.id == lift.pen }) {
                change(pen)
            }
        }
    }

    /// The pens fade out at an end they run on past.
    private func edgeFade(_ scrolls: Bool, axis: Axis = .horizontal) -> some View {
        let across = axis == .horizontal
        let start = scrolls && hidden.contains(across ? .leading : .top), end = scrolls && hidden.contains(across ? .trailing : .bottom)
        return (across ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
            LinearGradient(colors: [.black.opacity(start ? 0 : 1), .black], startPoint: across ? .leading : .top, endPoint: across ? .trailing : .bottom)
                .frame(width: across ? Self.fade : nil, height: across ? nil : Self.fade)
            Color.black
            LinearGradient(colors: [.black, .black.opacity(end ? 0 : 1)], startPoint: across ? .leading : .top, endPoint: across ? .trailing : .bottom)
                .frame(width: across ? Self.fade : nil, height: across ? nil : Self.fade)
        }
    }

    private var rule: some View {
        Rectangle().fill(Color.hairline)
            .frame(width: isUpright ? 24 : 1, height: isUpright ? 1 : 24)
            .padding(isUpright ? .vertical : .horizontal, Space.x2)
    }

    // MARK: Pens

    /// The pens, and `after` them whatever scrolls along with them.
    private func penRow<After: View>(_ pens: [ToolPreset], axis: Axis = .horizontal, @ViewBuilder after: () -> After = { EmptyView() }) -> some View {
        let layout = axis == .horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        let after = after()
        return ScrollViewReader { proxy in
            ScrollView(axis == .horizontal ? .horizontal : .vertical) {
                layout {
                    ForEach(Array(pens.enumerated()), id: \.element.id) { index, pen in
                        upright(penButton(pen, at: index, of: pens.count)).id(pen.id)
                    }
                    if !toolbox.shelf.isFull {
                        upright(Button(action: addPen) { Label("New Pen", systemImage: "plus") }
                            .buttonStyle(NewPenButtonStyle(turned: turned))
                            .accessibilityHint(Text("Adds a pen like the one in hand, in another colour"))
                            .accessibilityIdentifier("editor.tools.add"))
                    }
                    after
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { lift?.run = $0 }
            .scrollBounceBehavior(.basedOnSize, axes: axis == .horizontal ? .horizontal : .vertical)
            .scrollIndicators(.hidden)
            .clearUnderBars()
            .onScrollGeometryChange(for: Edge.Set.self) { geometry in
                // A tray with no width yet has no edges to report. The column and the band's row always have their room.
                guard room > 0 || inBand || vertical else { return [] }
                if axis == .vertical {
                    let y = geometry.contentOffset.y, end = geometry.contentSize.height - geometry.containerSize.height
                    return (y > 1 ? Edge.Set.top : []).union(y < end - 1 ? .bottom : [])
                }
                let x = geometry.contentOffset.x, end = geometry.contentSize.width - geometry.containerSize.width
                return (x > 1 ? Edge.Set.leading : []).union(x < end - 1 ? .trailing : [])
            } action: { _, edges in hidden = edges }
            .onChange(of: toolbox.choice) { withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { showToolInHand(proxy) } }
            .onChange(of: pens.map(\.id)) {
                guard case .pen(let id) = toolbox.choice else { return }
                withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { proxy.scrollTo(id) }
            }
            // A tray that turns starts again from its first pen, and an upright one that has less room may no longer show them all.
            .onChange(of: axis) { showPenInHand(proxy) }
            .onChange(of: places?.area.size) { if isUpright { showPenInHand(proxy) } }
            .onChange(of: toolbox.shape == nil) { if isUpright { showPenInHand(proxy) } }
            .onAppear { if isUpright { showPenInHand(proxy) } }
            // The rail of an iPhone Duo starts from the tool in hand where everything scrolls, and a recording's Stop button takes some of its room.
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in if vertical, After.self != EmptyView.self { showPenInHand(proxy) } }
        }
    }

    /// Shapes comes before it where it scrolls with the pens, for its strip to be put away.
    private func showPenInHand(_ proxy: ScrollViewProxy) {
        showToolInHand(proxy)
        if toolbox.shape != nil { proxy.scrollTo(ToolExtra.shapes.id) }
    }

    /// The eraser and the lasso scroll only down the rail of an iPhone Duo. Anywhere else nothing moves for them.
    private func showToolInHand(_ proxy: ScrollViewProxy) {
        if case .pen(let id) = toolbox.choice { proxy.scrollTo(id) } else { proxy.scrollTo(toolbox.choice) }
    }

    private func penButton(_ pen: ToolPreset, at index: Int, of count: Int) -> some View {
        let inHand = toolbox.choice == .pen(pen.id), name = pen.name(light: InkStyle.inkIsLight(session))
        // The pen in hand opens; any other is taken up.
        return Button { if inHand { editing = pen.id } else { take(.pen(pen.id), named: name) } } label: {
            ToolSwatch(preset: pen, inUse: inHand, onDark: session.inkIsLight, turned: session.paperIsNight)
        }
        .buttonStyle(ToolSwatchButtonStyle(turned: turned))
        .card("Pen Options", isPresented: Binding(get: { editing == pen.id }, set: { if !$0, editing == pen.id { editing = nil } }), beside: opensBeside) {
            PenOptions(id: pen.id, toolbox: toolbox, onDark: session.inkIsLight, turned: session.paperIsNight, upright: turned) { remove(pen) }
        }
        // In a tray that can be moved the hold is `follow`'s, which opens the pen once it is let go of.
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in change(pen) }, isEnabled: !isMovable)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { lift?.pens[pen.id] = $0 }
        .accessibilityLabel(Text(name))
        .accessibilityValue(pen.opacity < 1 ? Text("Width \(pen.width.formatted(.number.precision(.fractionLength(0...1)))), opacity \(pen.opacityName)")
                                            : Text("Width \(pen.width.formatted(.number.precision(.fractionLength(0...1))))"))
        .accessibilityAddTraits(inHand ? .isSelected : [])
        .accessibilityActions {
            Button("Change Pen") { change(pen) }
            if index > 0 { Button(turned ? "Move Up" : "Move Left") { toolbox.shelf.move(pen.id, by: -1) } }
            if index < count - 1 { Button(turned ? "Move Down" : "Move Right") { toolbox.shelf.move(pen.id, by: 1) } }
            if count > 1 { Button("Remove") { remove(pen) } }
        }
        .accessibilityShowsLargeContentViewer { Label(name, systemImage: pen.symbol) }
        .accessibilityIdentifier("editor.tools.\(index + 1)")
    }

    private func take(_ choice: ToolChoice, named name: String) {
        toolbox.take(choice)
        UISelectionFeedbackGenerator().selectionChanged()
        AccessibilityNotification.Announcement(name).post()
    }

    /// Takes a pen up and opens its options, where it is also moved along the tray or taken off it.
    private func change(_ pen: ToolPreset) {
        guard editing != pen.id else { return }
        toolbox.take(.pen(pen.id))
        UISelectionFeedbackGenerator().selectionChanged()
        editing = pen.id
    }

    /// The new pen opens, so its colour can be chosen straight away.
    private func addPen() {
        guard let id = toolbox.addPen() else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            editing = id
        }
    }

    private func remove(_ pen: ToolPreset) {
        if editing == pen.id { editing = nil }
        toolbox.removePen(pen.id)
        AccessibilityNotification.Announcement(String(localized: "\(pen.name(light: InkStyle.inkIsLight(session))) removed from the tools")).post()
    }

    // MARK: Eraser, lasso and shortcuts

    private var eraserButton: some View {
        let inHand = toolbox.choice == .eraser
        return Button { if inHand { editingEraser = true } else { take(.eraser, named: String(localized: "Eraser")) } } label: {
            Label("Eraser", systemImage: "eraser")
        }
        .buttonStyle(TrayIconStyle(isOn: inHand))
        .card("Eraser", isPresented: $editingEraser, beside: opensBeside) { EraserOptions(toolbox: toolbox) }
        .accessibilityValue(toolbox.eraser.highlighterOnly ? Text("\(toolbox.eraser.kind.displayName), Highlighter Only") : Text(toolbox.eraser.kind.displayName))
        .accessibilityAddTraits(inHand ? .isSelected : [])
        .accessibilityIdentifier("editor.tools.eraser")
    }

    private var lassoButton: some View {
        let inHand = toolbox.choice == .lasso
        return Button { take(.lasso, named: String(localized: "Lasso")) } label: { Label("Lasso", systemImage: "lasso") }
            .buttonStyle(TrayIconStyle(isOn: inHand))
            .accessibilityAddTraits(inHand ? .isSelected : [])
            .accessibilityIdentifier("editor.tools.lasso")
    }

    private func extraButton(_ extra: ToolExtra) -> some View {
        let isOn = toolbox.isOn(extra, zoomWindowOpen: session.isZoomWindowOpen, recordingNote: session.isRecordingNote)
        return Button { use(extra) } label: { Label(extra.title, systemImage: extra.symbol) }
            .buttonStyle(TrayIconStyle(isOn: isOn))
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .accessibilityIdentifier("editor.tools.extra.\(extra.rawValue)")
    }

    private var customiseButton: some View {
        Button { customising = true } label: { Label("Customise Tools", systemImage: "slider.horizontal.3") }
            .buttonStyle(TrayIconStyle(isOn: customising))
            .card("Customise Tools", isPresented: $customising, beside: opensBeside) { ShortcutOptions(toolbox: toolbox) }
            .accessibilityIdentifier("editor.tools.customise")
    }
}

private extension View {
    /// The system blurs what scrolls under a bar, and a tray carried to the top hangs over one.
    @ViewBuilder
    func clearUnderBars() -> some View {
        if #available(iOS 26, *) { scrollEdgeEffectHidden(true, for: .all) } else { self }
    }

    /// Opens a card of a tool's options from its button, or `beside` an upright tray from the edge of its board.
    func card<Options: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, beside: Bool, @ViewBuilder options: @escaping () -> Options) -> some View {
        let board = CGRect(x: 0, y: 0, width: ToolTray.button, height: ToolTray.button)
            .insetBy(dx: (ToolTray.button - ToolTray.height) / 2 - Space.x2, dy: 0)
        return modifier(PanelPresenter(isPresented: isPresented, within: beside ? board : nil) {
            PanelChrome { Text(title) } content: { ScrollView { options() }.scrollBounceBehavior(.basedOnSize) }
        })
    }
}

/// The shapes a drag on the page draws, on a strip beside the tray, with Undo at its end.
struct ShapeStrip: View {
    let session: EditorSession
    let toolbox: Toolbox
    var button = ToolTray.button
    var axis = Axis.horizontal
    /// The height a column of them has. A longer one scrolls.
    var room = CGFloat.infinity

    var body: some View {
        let across = axis == .horizontal, scrolls = !across && Self.length() > room
        Group {
            if scrolls { ScrollView { buttons }.scrollIndicators(.hidden) } else { buttons }
        }
        .frame(width: across ? nil : ToolTray.height, height: across ? ToolTray.height : scrolls ? room : nil)
        .board(in: RoundedRectangle.bar)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Shapes"))
        .accessibilityIdentifier("editor.tools.shapes")
    }

    private var buttons: some View {
        let across = axis == .horizontal
        return (across ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))) {
            ForEach(ShapeKind.allCases) { kind in
                let chosen = toolbox.shape == kind
                Button { pick(kind) } label: { Label(kind.title, systemImage: kind.symbol) }
                    .buttonStyle(TrayIconStyle(isOn: chosen, width: button))
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityIdentifier("editor.tools.shape.\(kind.rawValue)")
            }
            Rectangle().fill(Color.hairline).frame(width: across ? 1 : 24, height: across ? 24 : 1).padding(across ? .horizontal : .vertical, Space.x2)
            Button { session.document.undoManager.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                .buttonStyle(TrayIconStyle(width: button))
                .disabled(!session.canUndo)
                .undoHold(session, beside: !across)
                .accessibilityIdentifier("editor.tools.shapes.undo")
        }
        .padding(across ? .horizontal : .vertical, Space.x2)
    }

    private func pick(_ kind: ShapeKind) {
        guard toolbox.shape != kind else { return }
        toolbox.pick(kind)
        UISelectionFeedbackGenerator().selectionChanged()
        AccessibilityNotification.Announcement(kind.title).post()
    }
}

private struct NewPenButtonStyle: ButtonStyle {
    var turned = false

    func makeBody(configuration: Configuration) -> some View {
        Icon(configuration: configuration, turned: turned)
    }

    private struct Icon: View {
        let configuration: Configuration
        let turned: Bool
        @Environment(\.accessibilityShowBorders) private var showBorders

        /// An empty label waiting for a pen, so it isn't taken for the bar's Add.
        var body: some View {
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: ToolSwatch.side, height: ToolSwatch.side)
                .background { if configuration.isPressed || showBorders { ToolSwatch.shape.fill(Color.well) } }
                .overlay {
                    ToolSwatch.shape.strokeBorder(Color.ink.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                .frame(width: turned ? ToolTray.button : ToolTray.slot, height: turned ? ToolTray.slot : ToolTray.button)
                .contentShape(Rectangle())
                .contentShape(.hoverEffect, RoundedRectangle.plate.inset(by: 1))
                .hoverEffect(.highlight)
                .accessibilityShowsLargeContentViewer { configuration.label.labelStyle(.titleAndIcon) }
        }
    }
}
