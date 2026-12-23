import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let folderReference = UTType(exportedAs: "com.owais.owlluna.folder-reference")
}

extension NSItemProvider {
    /// A folder to drag. Remembering the one lifted last wouldn't do: a list also asks the row under a moving finger for its drag.
    convenience init(folder: UUID) {
        let id = Data(folder.uuidString.utf8)
        self.init(item: id as NSData, typeIdentifier: UTType.folderReference.identifier)
        teamData = id
    }

    /// The folder being dragged, readable before it is dropped.
    var draggedFolder: UUID? { teamData.flatMap { String(data: $0, encoding: .utf8) }.flatMap(UUID.init) }
}

/// What is seen of a tab or a folder while it is dragged: its spine and name on a board of its own.
struct LiftedLabel: View {
    let title: String
    let cloth: ClothColor

    var body: some View {
        HStack(spacing: Space.x2) {
            SpineChip(cloth: cloth)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, Space.x4)
        .frame(minWidth: 72, maxWidth: 220, minHeight: 36)
        .fixedSize()
        .background(Color.board)
        .contentShape(.dragPreview, RoundedRectangle.plate)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// Where a folder held over the sidebar would go, and the part of the row that shows it. New Folder's row is no folder's.
struct FolderLanding: Equatable {
    let row: UUID?
    let part: FolderTree.RowPart
    let place: FolderTree.Place
}

/// Takes a folder dropped on a row of the sidebar. SwiftUI's own drops never hear a drag that began in the same list, so this
/// listens on the list's cell.
struct FolderRowDrop: UIViewRepresentable {
    /// Nil for New Folder's row, which stands after every folder.
    let row: UUID?
    let tree: FolderTree
    /// The folders inside this one show under it.
    let opened: Bool
    @Binding var landing: FolderLanding?
    let move: (UUID, FolderTree.Place) -> Void

    func makeUIView(context: Context) -> Listener { Listener() }

    func updateUIView(_ listener: Listener, context: Context) { listener.drop = self }

    private func landing(for folder: UUID, on part: FolderTree.RowPart) -> FolderLanding? {
        guard let row else { return FolderLanding(row: nil, part: .top, place: FolderTree.Place()) }
        return tree.place(for: folder, on: part, of: row, opened: opened).map { FolderLanding(row: row, part: part, place: $0) }
    }

    final class Listener: UIView, UIDropInteractionDelegate {
        var drop: FolderRowDrop?
        private weak var cell: UIView?
        private lazy var interaction = UIDropInteraction(delegate: self)

        override func didMoveToWindow() {
            super.didMoveToWindow()
            isUserInteractionEnabled = false
            let found = window == nil ? nil : sequence(first: self as UIView, next: \.superview).first { $0 is UICollectionViewCell }
            guard found !== cell else { return }
            cell?.removeInteraction(interaction)
            found?.addInteraction(interaction)
            cell = found
        }

        /// The quarters of the row at its edges put a folder beside it, and the rest inside.
        private func part(under session: any UIDropSession) -> FolderTree.RowPart {
            guard let cell, cell.bounds.height > 0 else { return .middle }
            let share = session.location(in: cell).y / cell.bounds.height
            return share < 0.25 ? .top : share > 0.75 ? .foot : .middle
        }

        private func show(_ landing: FolderLanding?) {
            if let drop, drop.landing != landing { drop.landing = landing }
        }

        private func folders(in session: any UIDropSession) -> [UUID] {
            session.localDragSession?.items.compactMap(\.itemProvider.draggedFolder) ?? []
        }

        /// Only this row's own mark is taken down: the next row's may be up already.
        private func hide() {
            if let drop, drop.landing?.row == drop.row { drop.landing = nil }
        }

        func dropInteraction(_ interaction: UIDropInteraction, canHandle session: any UIDropSession) -> Bool {
            session.hasItemsConforming(toTypeIdentifiers: [UTType.folderReference.identifier])
        }

        func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: any UIDropSession) -> UIDropProposal {
            guard let drop, let folder = folders(in: session).first, let landing = drop.landing(for: folder, on: part(under: session)) else {
                hide()
                return UIDropProposal(operation: .forbidden)
            }
            guard landing.place != drop.tree.place(of: folder) else {
                hide()
                return UIDropProposal(operation: .cancel)
            }
            show(landing)
            return UIDropProposal(operation: .move)
        }

        func dropInteraction(_ interaction: UIDropInteraction, sessionDidExit session: any UIDropSession) { hide() }

        func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnd session: any UIDropSession) { hide() }

        func dropInteraction(_ interaction: UIDropInteraction, performDrop session: any UIDropSession) {
            let part = part(under: session)
            hide()
            for folder in folders(in: session) {
                if let drop, let landing = drop.landing(for: folder, on: part) { drop.move(folder, landing.place) }
            }
        }
    }
}

/// On the row a folder is held over: an outline when it would go inside, or on the edge it would go by the stitched rule of
/// pages and tabs, set in as far as the folders there.
struct FolderLandingMark: View {
    let part: FolderTree.RowPart
    let depth: Int
    /// On the chosen row's cobalt a cobalt outline wouldn't show.
    let onCloth: Bool

    var body: some View {
        if part == .middle {
            RoundedRectangle.plate
                .strokeBorder(onCloth ? Color.onPrimaryCloth : Color.accentColor, lineWidth: 2)
                .padding(onCloth ? 3 : 0)
        } else {
            InsertionRule(vertical: false)
                .stroke(Color.mustard, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 5]))
                .frame(height: 3)
                .padding(.leading, CGFloat(depth) * Space.x4 + Space.x2)
                .padding(.trailing, Space.x2)
                .frame(maxHeight: .infinity, alignment: part == .top ? .top : .bottom)
        }
    }
}
