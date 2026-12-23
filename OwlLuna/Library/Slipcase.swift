import SwiftUI
import UniformTypeIdentifiers

/// A folder inside the open one: how many notebooks it holds, and the cloths of the first few, which show over its case.
struct Slipcase: Identifiable {
    let folder: FolderRecord
    let count: Int
    let cloths: [ClothColor]

    var id: UUID { folder.id }

    /// The folders inside one, in the sidebar's order, each with what `notebooks` has anywhere in it, in the order given.
    @MainActor static func inside(_ folder: UUID, of folders: [FolderRecord], holding notebooks: [NotebookRecord]) -> [Slipcase] {
        let tree = FolderTree(folders: folders), inside = tree.children(of: folder)
        guard !inside.isEmpty else { return [] }
        let homes = Dictionary(inside.flatMap { child in tree.subtree(child).map { ($0, child) } }, uniquingKeysWith: { first, _ in first })
        let held = Dictionary(grouping: notebooks) { $0.folder.flatMap { homes[$0.id] } }
        return inside.compactMap { id in
            folders.first { $0.id == id }.map { Slipcase(folder: $0, count: held[id]?.count ?? 0, cloths: held[id]?.prefix(3).map(\.cloth) ?? []) }
        }
    }

    /// Nil for an empty one, as the sidebar leaves its count off too.
    var countLine: String? { count > 0 ? String(localized: "\(count) notebooks") : nil }

    var accessibilityLabel: String { String(localized: "\(folder.name), folder, \(count) notebooks") }

    func request(width: CGFloat, scale: CGFloat, dark: Bool, highContrast: Bool) -> CoverRequest {
        CoverRequest(notebookID: folder.id, spec: CoverSpec(style: .cloth, cloth: folder.cloth, inks: (.teal, .blue), seed: 0),
                     title: folder.name, meta: countLine ?? "", width: width, scale: scale, dark: dark, highContrast: highContrast,
                     firstPage: nil, firstPageKey: nil, firstPageIsPDF: false, slipcase: cloths)
    }
}

/// A slipcase as it is drawn, in the cover cache's few widths: cloth like a cover's, open at the top.
struct SlipcaseCover: View {
    let slipcase: Slipcase
    let width: CGFloat
    /// One of `CoverWidth`'s.
    let renderWidth: CGFloat
    var showsShadow = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let request = slipcase.request(width: renderWidth, scale: displayScale, dark: colorScheme == .dark, highContrast: contrast == .increased)
        let rise = width * CoverRenderer.slipcaseRise, box = RoundedRectangle(cornerRadius: width * CoverRenderer.slipcaseCorner)
        SlipcaseImage(request: request) { box.fill(slipcase.folder.cloth.color).padding(.top, rise) }
            .overlay { if contrast == .increased { box.strokeBorder(Color.hairline, lineWidth: 1).padding(.top, rise) } }
            .frame(width: width, height: width * 4 / 3)
            .background { if showsShadow { CoverShadowView().padding(.top, rise) } }
            .accessibilityHidden(true)
    }
}

private struct SlipcaseImage<Placeholder: View>: View {
    let request: CoverRequest
    let placeholder: Placeholder
    @State private var image: UIImage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(request: CoverRequest, @ViewBuilder placeholder: () -> Placeholder) {
        self.request = request
        self.placeholder = placeholder()
        _image = State(initialValue: CoverCache.shared.cached(request.key))
    }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().interpolation(.high).transition(.opacity)
            } else {
                placeholder
            }
        }
        .task(id: request.key) {
            if let hit = CoverCache.shared.cached(request.key) { image = hit; return }
            if let drawn = await CoverCache.shared.image(for: request) {
                withAnimation(Motion.adaptive(Motion.quick, reduceMotion: reduceMotion)) { image = drawn }
            }
        }
    }
}

/// A slipcase in the list, or on the ledger's board at the accessibility text sizes: small, with its name and count beside it.
struct SlipcaseRow: View {
    let slipcase: Slipcase
    let inLedger: Bool
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if inLedger {
            Button(action: action) { content(coverWidth: 32, spacing: Space.x3) }
                .buttonStyle(ShelfListRowStyle(isSelected: false))
                .hoverEffect(.highlight)
        } else {
            Button(action: action) { content(coverWidth: NotebookCatalogueRow.coverWidth, spacing: Space.x4) }
                .buttonStyle(CatalogueRowStyle(isSelected: false))
                .overlay(alignment: .bottom) { ShelfRule() }
                .hoverEffect(.highlight)
        }
    }

    private func content(coverWidth: CGFloat, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            SlipcaseCover(slipcase: slipcase, width: min(coverWidth * scale, CoverWidth.row), renderWidth: CoverWidth.row, showsShadow: false)
            VStack(alignment: .leading, spacing: Space.x1) {
                Group {
                    if inLedger { Text(slipcase.folder.name).font(.headline) } else { Text(slipcase.folder.name).displayFont(20, relativeTo: .body) }
                }
                .foregroundStyle(Color.ink)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                if let count = slipcase.countLine {
                    if inLedger {
                        Text(count).font(.footnote.monospacedDigit()).foregroundStyle(Color.textSecondary)
                    } else {
                        Text(count).metaStyle(.footnote)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Color.textSecondary)
        }
    }
}

/// What a slipcase does wherever it shows: held, it opens the folder's menu, it can be dragged, and it takes what can go inside it.
struct SlipcaseHandling: ViewModifier {
    let folder: FolderRecord
    let tree: FolderTree
    let folders: [FolderRecord]
    let records: [NotebookRecord]
    let desk: FolderDesk
    /// How far off the case the outline stands while something it takes is held over it.
    var outset: CGFloat = 0
    @State private var isOver = false
    @Environment(LibraryStore.self) private var store
    @Environment(LibraryChangeCenter.self) private var changes
    @Environment(\.undoManager) private var undoManager

    func body(content: Content) -> some View {
        content
            .overlay {
                if isOver {
                    RoundedRectangle.plate
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .padding(-outset)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .folderMenu(folder, tree: tree, folders: folders, desk: desk)
            .onDrag { NSItemProvider(folder: folder.id) } preview: { LiftedLabel(title: folder.name, cloth: folder.cloth) }
            .onDrop(of: [.folderReference, .notebookReference], delegate: SlipcaseDrop(folder: folder.id, tree: tree, isOver: $isOver) { id in
                records.contains { $0.id == id && !$0.isTrashed && $0.folder?.id != folder.id }
            } moveNotebooks: { ids in
                changes.move(records.filter { ids.contains($0.id) }, to: folder, in: store, undoManager: undoManager)
            } moveFolder: { id, place in
                guard let moved = folders.first(where: { $0.id == id }) else { return }
                changes.moveFolder(moved, to: place, in: store, undoManager: undoManager)
            })
    }
}

/// What a slipcase takes, wherever it shows: notebooks that aren't in its folder, and folders that can go inside it.
struct SlipcaseDrop: DropDelegate {
    let folder: UUID
    let tree: FolderTree
    @Binding var isOver: Bool
    let takesNotebook: @MainActor (UUID) -> Bool
    let moveNotebooks: @MainActor ([UUID]) -> Void
    let moveFolder: @MainActor (UUID, FolderTree.Place) -> Void

    private func place(for lifted: UUID?) -> FolderTree.Place? {
        guard let lifted, let place = tree.place(for: lifted, on: .middle, of: folder, opened: false), place != tree.place(of: lifted) else { return nil }
        return place
    }

    private func takes(_ info: DropInfo) -> Bool {
        if info.hasItemsConforming(to: [.folderReference]) {
            return info.itemProviders(for: [.folderReference]).first.map { place(for: $0.draggedFolder) != nil } ?? true
        }
        return info.hasItemsConforming(to: [.notebookReference]) && NotebookDrag.lifted.map(takesNotebook) ?? true
    }

    func dropEntered(info: DropInfo) { isOver = takes(info) }

    func dropExited(info: DropInfo) { isOver = false }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: takes(info) ? .move : .forbidden) }

    func performDrop(info: DropInfo) -> Bool {
        isOver = false
        guard takes(info) else { return false }
        for id in info.itemProviders(for: [.folderReference]).compactMap(\.draggedFolder) {
            if let place = place(for: id) { moveFolder(id, place) }
        }
        let notebooks = info.itemProviders(for: [.notebookReference])
        Task { @MainActor in
            var ids: [UUID] = []
            for provider in notebooks {
                if let id = await provider.notebookReference()?.id, takesNotebook(id) { ids.append(id) }
            }
            if !ids.isEmpty { moveNotebooks(ids) }
        }
        return true
    }
}
