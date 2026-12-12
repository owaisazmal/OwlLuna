import SwiftUI

struct RibbonShape: Shape {
    static let notch: CGFloat = 0.28

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY),
                           CGPoint(x: rect.midX, y: rect.maxY - rect.width * Self.notch), CGPoint(x: rect.minX, y: rect.maxY)])
            path.closeSubpath()
        }
    }
}

/// Hangs its content in the body of a ribbon, above the notch, at whatever width the ribbon ends up.
struct RibbonLayout: Layout {
    var minWidth: CGFloat = 44
    var inset: CGFloat = Space.x2

    static func size(content: CGSize, minWidth: CGFloat, inset: CGFloat) -> CGSize {
        let width = max(content.width, minWidth)
        return CGSize(width: width, height: content.height + 2 * inset + width * RibbonShape.notch)
    }

    /// The middle of the part of a ribbon above its notch.
    static func bodyCentre(in bounds: CGRect) -> CGPoint {
        CGPoint(x: bounds.midX, y: bounds.minY + (bounds.height - bounds.width * RibbonShape.notch) / 2)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        return Self.size(content: content.sizeThatFits(.unspecified), minWidth: minWidth, inset: inset)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let content = subviews.first else { return }
        content.place(at: Self.bodyCentre(in: bounds), anchor: .center, proposal: ProposedViewSize(content.sizeThatFits(.unspecified)))
    }
}
