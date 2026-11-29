import SwiftUI

/// The thumbnails the grid's tiles have loaded, for a drag's preview, which is drawn once and can't wait for one.
/// It keeps no image alive itself.
@MainActor
final class PageImages {
    private let loaded = NSMapTable<NSUUID, UIImage>.strongToWeakObjects()

    subscript(id: UUID) -> UIImage? {
        get { loaded.object(forKey: id as NSUUID) }
        set { loaded.setObject(newValue, forKey: id as NSUUID) }
    }
}

/// What follows the finger while several pages are dragged: the page that was touched lying on up to two of the
/// others, and a cloth square saying how many are in the hand.
struct PageStackPreview: View {
    /// The pages drawn, the touched one first.
    let pages: [NotebookPage]
    let count: Int
    let images: PageImages
    let night: Bool

    static let sheetWidth: CGFloat = 104
    static let step: CGFloat = 8
    private static let room: CGFloat = 10

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(pages.enumerated()).reversed(), id: \.element.id) { depth, page in
                sheet(page).offset(x: CGFloat(depth) * Self.step, y: CGFloat(depth) * Self.step)
            }
        }
        .padding(.trailing, CGFloat(pages.count - 1) * Self.step)
        .padding(.bottom, CGFloat(pages.count - 1) * Self.step)
        .overlay(alignment: .topLeading) { tally.offset(x: -Self.room, y: -Self.room) }
        .padding(Self.room)
        .contentShape(.dragPreview, Outline(sheets: pages.map(sheetSize), room: Self.room, step: Self.step, tally: tallySize))
        .environment(\.layoutDirection, .leftToRight)
    }

    private func sheet(_ page: NotebookPage) -> some View {
        Group {
            if let image = images[page.id] {
                Image(uiImage: image).resizable()
            } else {
                Rectangle().fill(Color(uiColor: page.paperShown(night: night)))
            }
        }
        .frame(width: sheetSize(page).width, height: sheetSize(page).height)
        .overlay { Rectangle().strokeBorder(Color.ink.opacity(0.35), lineWidth: 1) }
    }

    private var tally: some View {
        Text(count, format: .number)
            .font(.caption.weight(.bold).monospacedDigit())
            .foregroundStyle(Color.onPrimaryCloth)
            .frame(width: tallySize.width, height: tallySize.height)
            .background { RoundedRectangle.thumb.fill(Color.primaryCloth).clothWeave(in: RoundedRectangle.thumb) }
    }

    private var tallySize: CGSize {
        CGSize(width: count > 99 ? 34 : count > 9 ? 28 : 24, height: 24)
    }

    /// A sheet is as wide as the others and no taller than a page stood upright, so a whiteboard doesn't hide the stack.
    private func sheetSize(_ page: NotebookPage) -> CGSize {
        let size = page.shownSize
        let height = Self.sheetWidth * size.height / max(size.width, 1)
        return CGSize(width: Self.sheetWidth, height: min(max(height, 48), Self.sheetWidth * 1.5))
    }

    /// The sheets and the square, so the preview is lifted as they are and not as a card round them.
    private struct Outline: Shape {
        let sheets: [CGSize]
        let room: CGFloat
        let step: CGFloat
        let tally: CGSize

        func path(in rect: CGRect) -> Path {
            var path = Path()
            for (depth, size) in sheets.enumerated() {
                path.addRect(CGRect(origin: CGPoint(x: rect.minX + room + CGFloat(depth) * step, y: rect.minY + room + CGFloat(depth) * step),
                                    size: size))
            }
            path.addRoundedRect(in: CGRect(origin: rect.origin, size: tally), cornerSize: CGSize(width: Radius.thumb, height: Radius.thumb))
            return path
        }
    }
}
