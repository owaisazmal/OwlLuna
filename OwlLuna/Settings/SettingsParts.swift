import SwiftUI

/// A chapter of Settings: a Fraunces heading, its rows on one Surface card ruled with Hairlines, and a note beneath.
struct SettingsSection<Content: View>: View {
    let title: Text
    var note: LocalizedStringKey?
    @ViewBuilder var content: Content

    private let shape = RoundedRectangle.plate

    init(_ title: LocalizedStringKey, note: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), note: note, content: content)
    }

    init(title: Text, note: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.x3) {
            title
                .displayFont(22, relativeTo: .title3)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            RuledRows { content }
                .background(Color.surface)
                .clipShape(shape)
                .overlay { shape.strokeBorder(Color.hairline).allowsHitTesting(false) }
            if let note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Space.x1)
            }
        }
    }
}

/// Rows one under another with a Hairline between each.
struct RuledRows<Content: View>: View {
    var alignment: HorizontalAlignment = .center
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Rectangle().fill(Color.hairline).frame(height: 1) }
                    row
                }
            }
        }
    }
}

extension View {
    /// The inset and least height every row of a Settings card shares.
    func settingsRow() -> some View {
        padding(.horizontal, Space.x4)
            .padding(.vertical, Space.x2)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }

    /// A row's mark on a small square well, in `tint`.
    func rowTile(tint: Color) -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: 30, height: 30)
            .background(Color.well, in: RoundedRectangle.plate)
            .overlay { RoundedRectangle.plate.strokeBorder(Color.hairline) }
            .accessibilityHidden(true)
    }
}

/// A name and what it is set to, with nothing to press.
struct SettingsValueRow: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        HStack(spacing: Space.x3) {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
            Text(value).foregroundStyle(Color.textSecondary).multilineTextAlignment(.trailing)
        }
        .settingsRow()
        .accessibilityElement(children: .combine)
    }
}

/// One of a few values, picked from a menu and shown on a small square well.
struct SettingsChoiceRow<Value: Hashable, Options: View>: View {
    let title: LocalizedStringKey
    let value: String
    @Binding var selection: Value
    @ViewBuilder var options: Options
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                                         : AnyLayout(HStackLayout(spacing: Space.x3))
        layout {
            Text(title).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            OwlLunaMenu(Text(title)) {
                OwlLunaPicker(selection: $selection) { options }
            } label: {
                ChoiceChip { Text(value) }
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(Text(title))
            .accessibilityValue(Text(value))
        }
        .settingsRow()
    }
}

/// What a choice is set to, on a small square well with the arrows that say it opens a card.
struct ChoiceChip<Value: View>: View {
    @ViewBuilder var value: Value

    private let chip = RoundedRectangle.plate

    var body: some View {
        HStack(spacing: Space.x2) {
            value.multilineTextAlignment(.leading)
            Image(systemName: "chevron.up.chevron.down").imageScale(.small).foregroundStyle(Color.textSecondary)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Color.ink)
        .padding(.horizontal, Space.x3)
        .padding(.vertical, Space.x1)
        .frame(minHeight: 34)
        .background(Color.well, in: chip)
        .overlay { chip.strokeBorder(Color.hairline) }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .contentShape(.hoverEffect, chip)
    }
}

/// A row that does something: its mark on a square tile, its name, and a spinner while it works.
struct SettingsActionRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    var role: ButtonRole?
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: Space.x3) {
                Label(title, systemImage: systemImage)
                Spacer(minLength: 0)
                if isBusy { ProgressView() }
            }
        }
        .buttonStyle(.settingsRow)
    }
}

/// A row that leaves the app for a web page.
struct SettingsLinkRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let destination: URL

    var body: some View {
        Link(destination: destination) {
            HStack(spacing: Space.x3) {
                Label(title, systemImage: systemImage)
                Spacer(minLength: 0)
                SettingsRowGlyph(systemName: "arrow.up.right")
            }
        }
        .buttonStyle(.settingsRow)
    }
}

/// The small mark at a row's trailing end that says where a press leads.
struct SettingsRowGlyph: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.textSecondary)
            .accessibilityHidden(true)
    }
}

struct SettingsRowButtonStyle: AppButtonStyle {
    func look(_ configuration: ButtonStyleConfiguration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .labelStyle(TileLabelStyle(tint: configuration.role == .destructive ? .tomato : .accentColor, isEnabled: isEnabled))
                .foregroundStyle(isEnabled ? Color.ink : Color.textSecondary)
                .settingsRow()
                .background { if configuration.isPressed { Color.well } }
                .contentShape(Rectangle())
                .hoverEffect(.highlight)
        }
    }

    private struct TileLabelStyle: LabelStyle {
        let tint: Color
        let isEnabled: Bool

        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: Space.x3) {
                configuration.icon.rowTile(tint: isEnabled ? tint : Color.textSecondary)
                configuration.title
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension PrimitiveButtonStyle where Self == SettingsRowButtonStyle {
    static var settingsRow: SettingsRowButtonStyle { SettingsRowButtonStyle() }
}
