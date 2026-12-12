import SwiftUI

/// How readily Scribble to Erase takes ink, shown under its switch while the switch is on.
struct ScribbleSensitivitySetting: View {
    @Binding var level: ScribbleSensitivity

    var body: some View {
        VStack(alignment: .leading, spacing: Space.x2) {
            StopStrip(title: "Scribble Sensitivity", selection: $level, stops: ScribbleSensitivity.allCases, name: \.displayName,
                      low: "Stricter", high: "Easier", identifier: "settings.pencil.scribbleSensitivity")
            Text("Easier erases with a shorter, looser scribble. Stricter needs more back and forth over more of the ink.")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.x2)
        .settingsRow()
    }
}
