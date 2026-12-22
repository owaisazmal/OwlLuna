import SwiftUI

/// The plate after the lasso on an iPhone Duo's rail or band. Its card holds every shortcut the iPad's tray can: the
/// helpers first, checked while on, then what is put on the page. It is mustard while a helper changes what the pen does.
struct ToolsCard: View {
    let session: EditorSession
    let use: (ToolExtra) -> Void
    @State private var toolbox = Toolbox.shared

    static let symbol = "pencil.and.ruler"

    var body: some View {
        let changing = toolbox.penHelpersOn
        OwlLunaMenu(Text("Tools")) {
            ForEach(ToolExtra.helpers) { row($0) }
            MenuBreak()
            ForEach(ToolExtra.additions) { row($0) }
        } label: {
            Label("Tools", systemImage: Self.symbol)
        }
        .buttonStyle(TrayIconStyle(mustard: !changing.isEmpty))
        .accessibilityValue(Text(changing.map(\.title).formatted(.list(type: .and))))
        .accessibilityHint(Text("Opens the ruler, shapes, Handwriting to Text and things to add to the page"))
        .accessibilityAddTraits(changing.isEmpty ? [] : .isSelected)
        .accessibilityIdentifier("editor.tools.card")
        .anchorPreference(key: ToolsPlateKey.self, value: .bounds) { $0 }
    }

    private func row(_ extra: ToolExtra) -> some View {
        Button { use(extra) } label: { Label(extra.title, systemImage: extra.symbol) }
            .menuChosen(toolbox.isOn(extra, zoomWindowOpen: session.isZoomWindowOpen, recordingNote: session.isRecordingNote))
            .accessibilityIdentifier("editor.tools.card.\(extra.rawValue)")
    }
}

/// Where the Tools plate stands, for the strip of shapes to stand level with it.
struct ToolsPlateKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

extension ShapeStrip {
    /// What is left between the strip and the rail or the band.
    static let gap = Space.x2

    /// How long the strip is along its buttons: the shapes, a rule and Undo.
    static func length(button: CGFloat = ToolTray.button) -> CGFloat {
        CGFloat(ShapeKind.allCases.count + 1) * button + 1 + Space.x2 * 4
    }

    /// Where a strip of `length` starts so that it is centred on `mid`, kept within `extent` where it fits.
    static func start(at mid: CGFloat, length: CGFloat, within extent: CGFloat) -> CGFloat {
        min(max(mid - length / 2, 0), max(extent - length, 0))
    }
}

extension View {
    /// While Shapes is out, stands its strip as a column on the page beside the rail, level with the Tools plate, or as a
    /// row hanging under the band, past the `clearing` points that the Pages column or the running head takes.
    func shapeStripBeside(session: EditorSession, rail: VerticalBar?, band: TopBand?, clearing: CGFloat = 0) -> some View {
        modifier(ShapeStripBeside(session: session, rail: rail, band: band, clearing: clearing))
    }
}

private struct ShapeStripBeside: ViewModifier {
    let session: EditorSession
    let rail: VerticalBar?
    let band: TopBand?
    let clearing: CGFloat
    @State private var toolbox = Toolbox.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let out = toolbox.shape != nil
        content.overlayPreferenceValue(ToolsPlateKey.self) { anchor in
            GeometryReader { proxy in
                if out, let anchor { strip(plate: proxy[anchor], in: proxy.size).transition(.opacity) }
            }
            .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: out)
        }
    }

    @ViewBuilder
    private func strip(plate: CGRect, in size: CGSize) -> some View {
        let length = ShapeStrip.length()
        if let rail {
            let top = ShapeStrip.start(at: plate.midY, length: length, within: size.height)
            let away = ToolTray.height + ShapeStrip.gap + clearing
            ShapeStrip(session: session, toolbox: toolbox, axis: .vertical)
                .offset(x: rail.edge == .trailing ? -away : away, y: top)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: rail.edge == .trailing ? .topLeading : .topTrailing)
        } else if let band {
            // The row stands in the middle of the band's region, so what is under it is what is over it.
            let drop = max(band.height - band.top - ToolTray.button, 0) / 2
            ShapeStrip(session: session, toolbox: toolbox)
                .offset(x: ShapeStrip.start(at: plate.midX, length: length, within: size.width), y: plate.maxY + drop + clearing + ShapeStrip.gap)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
