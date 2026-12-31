import SwiftUI

/// Find's bar in one row where the longest answer fits. Elsewhere it holds the field and Done, and what was found is said in the field or on a board of its own.
struct FindBarLayout: Layout {
    /// Where what was found is said: in the bar with the arrows, or with the arrows on `FindSteps` and "No matches" in the field or there too.
    enum Place: Int { case bar, field, board }

    /// How tall the bar is in one row, on its board.
    static let row: CGFloat = 52
    /// What the field keeps beside the words for its icon, the way to clear it and about 80 points of the typed word.
    private static let least: CGFloat = 172

    /// What it lays out, in this order. The longest answer with the arrows and "No matches" are only measured, and the last is as wide as the place's number.
    private enum Part: Int, CaseIterable { case field, found, done, longest, words, place }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = arrange(subviews, room: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, room: proposal.width ?? .infinity)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, room: CGFloat) -> [CGRect] {
        var frames = [CGRect](repeating: .zero, count: subviews.count)
        guard subviews.count == Part.allCases.count else { return frames }
        func size(_ part: Part, width: CGFloat? = nil) -> CGSize {
            subviews[part.rawValue].sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
        /// Puts parts in a row, each in the middle of its height, and gives where the row ends.
        @discardableResult
        func row(at y: CGFloat, _ parts: [(part: Part, x: CGFloat, size: CGSize)]) -> CGFloat {
            let height = parts.map(\.size.height).max() ?? 0
            for (part, x, size) in parts { frames[part.rawValue] = CGRect(origin: CGPoint(x: x, y: y + (height - size.height) / 2), size: size) }
            return y + height
        }
        let gap = Space.x1, field = size(.field), done = size(.done), found = size(.found), longest = size(.longest).width
        // The arrows' room is kept until they hear that they stand here.
        let foundX = field.width + gap, taken = foundX + (found.width > 0 ? found.width : longest) + done.width
        // The views around the bar may offer it the width it has just taken, and it must come to the same answer.
        if foundX + longest + done.width < room + 0.5 || abs(taken - room) < 0.5 {
            row(at: 0, [(.field, 0, field), (.found, foundX, found), (.done, taken - done.width, done)])
            return frames
        }
        // Done has a row of its own where it would leave the typed word too little.
        let doneX = room - done.width, isTight = doneX - gap < Self.least, width = max(isTight ? room - gap : doneX - gap, 0)
        let wide = size(.field, width: width)
        if isTight {
            row(at: row(at: BarMetrics.inset, [(.field, gap, wide)]), [(.done, doneX, done)])
        } else {
            row(at: 0, [(.field, 0, wide), (.done, doneX, done)])
        }
        let place = width - size(.words).width < Self.least ? Place.board : .field
        frames[Part.place.rawValue].size.width = CGFloat(place.rawValue)
        return frames
    }
}

/// What a search came to, in words. Once the next one has looked for a moment and found nothing yet, its progress takes their place.
struct FindWords: View {
    let answer: FindAnswer?
    let isLooking: Bool
    var tint = Color.ink

    var body: some View {
        let count = answer?.count ?? 0
        ZStack {
            if let answer {
                // As wide as the last match will make it, so the arrows beside it stay where they are.
                if count > 0 { Text("\(count) of \(count)").hidden() }
                Text(count > 0 ? "\(answer.position) of \(count)" : "No matches")
                    .opacity(isLooking ? 0 : 1)
                    .accessibilityIdentifier("editor.find.status")
            }
            if isLooking { ProgressView().controlSize(.small).frame(width: 28).transition(.opacity) }
        }
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(tint)
        .multilineTextAlignment(.center)
        .waitsToShow(isLooking)
    }
}

/// Find's arrows and which match is shown, on a board within the thumb's reach where the bar has no room for them. It stands on the keyboard, or at the foot with none out.
struct FindSteps: View {
    let session: EditorSession
    let side: HorizontalEdge
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// As tall as this until its words outgrow it at the accessibility text sizes.
    static let height: CGFloat = 48

    var body: some View {
        let finder = session.finder, isOut = session.showsFindSteps, steps = (finder.answer?.count ?? 0) > 0
        ZStack {
            if isOut {
                HStack(spacing: 0) {
                    if steps { arrow("Previous Match", "chevron.up", -1).accessibilityIdentifier("editor.find.previous").accessibilitySortPriority(2) }
                    FindWords(answer: finder.answer, isLooking: finder.isLooking).padding(.horizontal, Space.x2).accessibilitySortPriority(1)
                    if steps { arrow("Next Match", "chevron.down", 1).accessibilityIdentifier("editor.find.next") }
                }
                .frame(minHeight: 44)
                .fontWeight(.semibold)
                .buttonStyle(.barIcon)
                .padding(.horizontal, Space.x1)
                .padding(.vertical, 2)
                .board(in: RoundedRectangle.bar)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { session.findStepsHeight = $0 }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Find in Notebook"))
                .accessibilityIdentifier("editor.find.steps")
                .padding(Space.x2)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: side == .leading ? .leading : .trailing)
        .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: isOut)
    }

    private func arrow(_ title: LocalizedStringKey, _ symbol: String, _ delta: Int) -> some View {
        Button { session.finder.step(delta) } label: { Label(title, systemImage: symbol) }
            .disabled(session.finder.matches.isEmpty)
            .waitsToShow(session.finder.isLooking)
    }
}

private extension View {
    /// Shows that a search is still looking only after a moment, as most are over sooner, and that it has found something at once.
    func waitsToShow(_ isLooking: Bool) -> some View {
        animation(isLooking ? Motion.quick.delay(0.5) : nil, value: isLooking)
    }
}
