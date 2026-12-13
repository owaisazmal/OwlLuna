import SwiftUI

/// The selection's actions on a narrow screen: the count, then the actions sharing the width. On a phone held sideways it is one row.
struct SelectionFoot<Actions: View, Last: View>: View {
    let count: Int
    /// The actions are words, each a button of its own, where icons share one plate.
    var worded = false
    @ViewBuilder var actions: Actions
    @ViewBuilder var last: Last
    @Environment(\.verticalSizeClass) private var heightClass

    var body: some View {
        let sideways = heightClass == .compact
        let layout = sideways ? AnyLayout(HStackLayout(spacing: Space.x4)) : AnyLayout(VStackLayout(alignment: .leading, spacing: Space.x1))
        layout {
            Text("\(count) selected")
                .metaStyle(.footnote)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("library.selection.count")
                .frame(maxWidth: sideways ? .infinity : nil, alignment: .leading)
            HStack(spacing: Space.x2) {
                if worded {
                    actions.buttonStyle(.owlLuna(.secondary))
                    if !sideways { Spacer(minLength: 0) }
                } else {
                    BarGroup(spread: !sideways) { actions }
                }
                BarGroup { last }
            }
        }
        .disabled(count == 0)
        .padding(.horizontal, Space.x4)
        .padding(.top, Space.x2)
        .padding(.bottom, Space.x1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .top) { Rectangle().fill(Color.hairline).frame(height: 1) }
        .stripGround()
    }
}
