import SwiftUI

/// Line Smoothness in Settings: the strip that chooses it, and a slip of paper to try it on.
struct LineSmoothnessSetting: View {
    @Binding var level: LineSmoothness

    var body: some View {
        VStack(alignment: .leading, spacing: Space.x2) {
            StopStrip(title: "Line Smoothness", selection: $level, stops: LineSmoothness.allCases, name: \.displayName,
                      low: "Sharper", high: "Rounder", identifier: "settings.pencil.smoothness")
            SmoothnessTryPad(level: level)
                .padding(.top, Space.x1)
            Text("A pen or fineliner line takes its shape as you lift. The fountain pen only gets sharper, and ink already on the page stays as it is.")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.x2)
        .settingsRow()
    }
}
