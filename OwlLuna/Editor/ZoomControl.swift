import SwiftUI

extension ZoomLevels {
    /// What the zoom is called wherever it is named.
    static var name: String { String(localized: "zoom.level", defaultValue: "Zoom") }

    /// "100%", with the space before the sign that German and French put there.
    static func text(_ percent: Int, locale: Locale = .autoupdatingCurrent) -> String {
        percent.formatted(.percent.locale(locale))
    }

    /// Where the blind opens, as a share of its length, for the level in force to be in sight, or the next one up.
    static func start(at percent: Int) -> CGFloat {
        CGFloat(all.firstIndex { $0 >= percent } ?? all.count - 1) / CGFloat(all.count - 1)
    }
}

extension EditorSession {
    fileprivate func pickZoom(_ percent: Int) {
        canvas?.zoom(to: CGFloat(percent) / 100)
        AccessibilityNotification.Announcement(String(localized: "Zoom \(ZoomLevels.text(percent))")).post()
    }
}

/// The zoom after the editor's title: the percentage, which rolls down a blind of values, and the lock.
struct ZoomControl: View {
    let session: EditorSession
    /// How tall the plates beside it are drawn. The blind hangs from their foot.
    let plate: CGFloat
    /// The blind's, which the bar's own text size stops short of.
    let textSize: DynamicTypeSize
    @State private var isOpen = false
    @State private var width: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let locked = session.isZoomLocked, foot = (44 + plate) / 2, lockFont = Font.subheadline.weight(.medium)
        HStack(spacing: 0) {
            Rectangle().fill(Color.hairline).frame(width: 1, height: plate)
            ZoomFigure(session: session) { isOpen = true }
            // The closed lock is the narrower. It keeps its place, and the open one's shackle reaches past it.
            Image(systemName: "lock.fill").font(lockFont).imageScale(.large)
                .barSlot {
                    Button { session.setZoomLocked(!locked) } label: {
                        Label(locked ? "Unlock Zoom" : "Lock Zoom", systemImage: locked ? "lock.fill" : "lock.open")
                            .font(lockFont)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("editor.zoom.lock")
                }
        }
        .overlay(alignment: .top) {
            if locked {
                Rectangle().fill(Color.mustard).frame(height: 3)
                    .padding(.leading, Space.x3)
                    .padding(.trailing, Space.x4)
                    .padding(.top, foot - 5)
                    .allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // A card hangs 2 points below what it opens from, which brings the blind's top edge to the plates' foot.
        .modifier(PanelPresenter(isPresented: $isOpen, within: CGRect(x: 0, y: 0, width: width, height: foot - 2), fades: reduceMotion) {
            ZoomBlind(session: session, width: width).dynamicTypeSize(textSize)
        })
    }
}

/// The percentage. Only this reads it, so a pinch redraws this alone.
private struct ZoomFigure: View {
    let session: EditorSession
    let open: () -> Void

    var body: some View {
        let percent = ZoomLevels.text(session.zoomPercent), font = Font.callout.monospacedDigit()
        Text(ZoomLevels.text(ZoomLevels.all.max() ?? 100)).font(font)
            .barSlot {
                // Digits that aren't Latin can be wider than the room, which is a Latin figure's.
                Button(action: open) { Text(percent).font(font).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .trailing) }
                    .accessibilityLabel(Text(ZoomLevels.name))
                    .accessibilityValue(Text(percent))
                    .accessibilityInputLabels([Text(ZoomLevels.name), Text(percent)])
                    .accessibilityIdentifier("editor.zoom")
            }
    }
}

private extension View {
    /// A bar button in the room this takes, the widest it can show, so nothing beside it moves as it changes.
    func barSlot(@ViewBuilder button: () -> some View) -> some View {
        padding(.horizontal, 10)
            .frame(minWidth: 44, minHeight: 44)
            .hidden()
            .overlay { button().buttonStyle(BarIconButtonStyle(spread: true)) }
    }
}

/// The values under the percentage, rolling down from its foot, with the one in force on mustard.
struct ZoomBlind: View {
    /// How much mustard lies over the board behind the level in force.
    static let tint = 0.3

    let session: EditorSession
    let width: CGFloat
    @State private var isDown = false
    @Environment(\.panelClose) private var close
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let current = session.zoomPercent, outline = RolledPlate(share: isDown || reduceMotion ? 1 : 0)
        ScrollView {
            VStack(spacing: 0) {
                ForEach(ZoomLevels.all, id: \.self) { level in
                    Button { close?(then: { session.pickZoom(level) }) } label: { Text(ZoomLevels.text(level)) }
                        .buttonStyle(ZoomLevelStyle(isCurrent: level == current))
                        .accessibilityIdentifier("editor.zoom.\(level)")
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
        .defaultScrollAnchor(UnitPoint(x: 0.5, y: ZoomLevels.start(at: current)), for: .initialOffset)
        .frame(minWidth: width)
        .clipShape(outline)
        .plate(in: outline, fill: .board)
        .onAppear { withAnimation(Motion.standard) { isDown = true } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(ZoomLevels.name))
    }
}

/// A plate as far as it has rolled down, its foot moving with it.
private struct RolledPlate: InsettableShape {
    var share: CGFloat
    var inset: CGFloat = 0

    var animatableData: CGFloat {
        get { share }
        set { share = newValue }
    }

    func path(in rect: CGRect) -> Path {
        RoundedRectangle.plate.inset(by: inset).path(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * share))
    }

    func inset(by amount: CGFloat) -> RolledPlate { RolledPlate(share: share, inset: inset + amount) }
}

private struct ZoomLevelStyle: AppButtonStyle {
    let isCurrent: Bool

    func look(_ configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .font(.callout.weight(isCurrent ? .semibold : .regular).monospacedDigit())
            .lineLimit(1)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, Space.x2)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background { if isCurrent { Color.mustard.opacity(ZoomBlind.tint) } }
            .background { if configuration.isPressed { Color.well } }
            .contentShape(Rectangle())
            .hoverEffect(.highlight)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

/// The zoom and its lock as rows of More, for where the bar has no room for the control.
struct ZoomRows: View {
    let session: EditorSession
    /// Has the open card of values made again when the text size changes.
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let locked = session.isZoomLocked, percent = ZoomLevels.text(session.zoomPercent)
        OwlLunaMenu {
            ForEach(ZoomLevels.all, id: \.self) { level in
                Button { session.pickZoom(level) } label: { Text(ZoomLevels.text(level)) }
                    .menuChosen(level == session.zoomPercent)
                    .accessibilityIdentifier("editor.more.zoom.\(level)")
            }
        } label: { Label("Zoom \(percent)", systemImage: "percent") }
            .accessibilityLabel(Text(ZoomLevels.name))
            .accessibilityValue(Text(percent))
            .accessibilityIdentifier("editor.more.zoom")
        Button { session.setZoomLocked(!locked) } label: {
            Label(locked ? "Unlock Zoom" : "Lock Zoom", systemImage: locked ? "lock.open" : "lock")
        }
        .accessibilityIdentifier("editor.more.zoom.lock")
    }
}
