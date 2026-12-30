import SwiftUI

/// Where the tray stands, and which shortcuts stand in it, as tags: one that is tied on is mustard, with a check mark.
struct ShortcutOptions: View {
    let toolbox: Toolbox
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelClose) private var close

    var body: some View {
        // At the largest text sizes the tags are a list, each the whole width, so no name is cut short.
        // At the very largest the card is wider too, or a word as short as "Imagen" is split over two lines.
        let list = textSize.isAccessibilitySize
        let width: CGFloat = textSize > .accessibility2 ? 440 : 328
        let layout = list ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.x2)) : AnyLayout(FlowLayout(spacing: Space.x2))
        let place = String(localized: "tray.place", defaultValue: "Tray Position")
        VStack(alignment: .leading, spacing: Space.x2) {
            heading(Text(place))
            places(place, stacked: !placesFit(in: width))
                .padding(.bottom, Space.x2)
            heading(Text("Shortcuts in the Tray"))
            layout {
                ForEach(ToolExtra.allCases) { extra in
                    let shown = toolbox.extras.contains(extra)
                    ShortcutTag(extra: extra, isShown: shown, fills: list) { toolbox.setExtra(extra, shown: !shown) }
                        .padding(.vertical, -Space.x1)
                        .accessibilityIdentifier("editor.tools.shortcut.\(extra.rawValue)")
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: Space.x2) {
                Image(systemName: ToolExtra.shapes.symbol).font(.footnote.weight(.semibold)).foregroundStyle(Color.accentColor)
                Text("Shapes draws a line, arrow, circle, rectangle or triangle where you drag. Or draw one by hand and rest the pen a moment before lifting to straighten it.")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, Space.x3)
            .overlay(alignment: .top) { Rectangle().fill(Color.hairline).frame(height: 1) }
            .accessibilityElement(children: .combine)
        }
        .padding(Space.x4)
        .frame(minWidth: 328, idealWidth: width, maxWidth: width, alignment: .leading)
    }

    private func heading(_ text: Text) -> some View {
        text
            .font(.headline)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    /// Whether the names of the four places stand whole in a row, measured as the chosen one is set.
    private func placesFit(in width: CGFloat) -> Bool {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(textSize))
        let font = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits).pointSize, weight: .semibold)
        let room = (width - 2 * Space.x4) / CGFloat(TrayEdge.allCases.count) - 2 * Space.x2
        return TrayEdge.allCases.allSatisfy { ($0.name(direction) as NSString).size(withAttributes: [.font: font]).width.rounded(.up) <= room }
    }

    /// The card goes before the tray does: it hangs from the tray.
    private func places(_ title: String, stacked: Bool) -> some View {
        OwlLunaSegmentedPicker("\(title)", selection: Binding(get: { toolbox.edge }, set: { edge in
            guard edge != toolbox.edge else { return }
            close?(then: {
                withAnimation(Motion.adaptive(Motion.landing, reduceMotion: reduceMotion)) { toolbox.setEdge(edge) }
                edge.announce(direction)
            })
        }), options: TrayEdge.allCases, identifier: { "editor.tools.place.\($0.rawValue)" }, padding: Space.x2, stacked: stacked) { Text($0.name(direction)) }
    }
}

/// A shortcut as a tag: mustard with a check mark while it stands in the tray, plain with a plus while it doesn't.
/// A plain tag is paper by day and a well at night.
private struct ShortcutTag: View {
    let extra: ToolExtra
    let isShown: Bool
    /// The whole width, with the name on as many lines as it needs.
    let fills: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let night = scheme == .dark
        let shape = RoundedRectangle.plate
        Button(action: action) {
            HStack(spacing: Space.x2) {
                Image(systemName: extra.symbol).font(.footnote.weight(.semibold))
                Text(extra.title)
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: fills ? .infinity : nil, alignment: .leading)
                Image(systemName: isShown ? "checkmark" : "plus").font(.caption.weight(.bold)).opacity(isShown ? 1 : 0.6)
            }
            .foregroundStyle(isShown ? Color.onMustard : night ? Color.ink : Color.labelInk)
            .padding(.horizontal, Space.x3)
            .padding(.vertical, Space.x1)
            .frame(minHeight: 32)
            .background(isShown ? Color.mustard : ToolSwatch.paper(onDark: false, night: night), in: shape)
            .overlay { shape.strokeBorder(Color.hairline, lineWidth: 1) }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(extra.title)
        .accessibilityAddTraits(isShown ? [.isButton, .isSelected] : .isButton)
    }
}
