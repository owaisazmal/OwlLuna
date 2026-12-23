import SwiftUI
import SwiftData

/// The folders the sidebar keeps folded, as they are saved.
struct FoldedFolders: RawRepresentable {
    var ids: Set<UUID> = []

    init() {}

    init(rawValue: String) { ids = Set(rawValue.split(separator: ",").compactMap { UUID(uuidString: String($0)) }) }

    var rawValue: String { ids.map(\.uuidString).sorted().joined(separator: ",") }
}

/// What the cards about folders are open for. The sidebar and the shelf each have one.
@Observable @MainActor
final class FolderDesk {
    var isCreating = false
    var name = ""
    /// What the new folder goes inside; nil for the top level.
    var inside: UUID?
    var renaming: FolderRecord?
    /// The folder notebooks are being added to.
    var adding: UUID?

    func create(inside folder: UUID? = nil) {
        name = ""
        inside = folder
        isCreating = true
    }

    func rename(_ folder: FolderRecord) {
        name = folder.name
        renaming = folder
    }
}

extension View {
    /// The cards that make a folder and rename one. `made` is told of a new folder.
    func folderCards(_ desk: FolderDesk, folders: [FolderRecord], made: @escaping (FolderRecord) -> Void) -> some View {
        modifier(FolderCards(desk: desk, folders: folders, made: made))
    }

    /// A folder's menu when it is held, the same on its row and on its case, and the card that adds notebooks to it.
    func folderMenu(_ folder: FolderRecord, tree: FolderTree, folders: [FolderRecord], desk: FolderDesk,
                    deleting: @escaping () -> Void = {}) -> some View {
        modifier(FolderMenu(folder: folder, tree: tree, folders: folders, desk: desk, deleting: deleting))
    }
}

private struct FolderCards: ViewModifier {
    @Bindable var desk: FolderDesk
    let folders: [FolderRecord]
    let made: (FolderRecord) -> Void
    @Environment(LibraryStore.self) private var store
    @AppStorage(SettingsKey.foldedFolders) private var folded = FoldedFolders()

    func body(content: Content) -> some View {
        content
            .notice("New Folder", isPresented: $desk.isCreating) {
                TextField("Name", text: $desk.name)
                if !folders.isEmpty { FolderPlaceRow(inside: $desk.inside, folders: folders).noticeBare() }
            } actions: {
                Button("Cancel", role: .cancel) {}
                Button("Create", action: create)
            }
            .notice("Rename Folder", isPresented: Binding(isPresent: $desk.renaming)) {
                TextField("Name", text: $desk.name)
            } actions: {
                Button("Cancel", role: .cancel) {}
                Button("Save") { if let folder = desk.renaming { store.renameFolder(folder, to: desk.name) } }
            }
    }

    private func create() {
        let parent = folders.first { $0.id == desk.inside }
        let cloth = parent?.cloth ?? ClothColor.allCases[folders.count % ClothColor.allCases.count]
        guard let folder = store.createFolder(name: desk.name, cloth: cloth, parent: parent) else { return }
        if let parent { folded.ids.remove(parent.id) }
        made(folder)
    }
}

/// What a new folder goes inside: the top level, or a folder with room for another level, by its path.
private struct FolderPlaceRow: View {
    @Binding var inside: UUID?
    let folders: [FolderRecord]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let tree = FolderTree(folders: folders), chosen = folders.first { $0.id == inside }
        let place = chosen.map { tree.path(of: $0.id) } ?? String(localized: "Top Level")
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: Space.x3))
        layout {
            Text("Inside")
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize()
                .frame(maxWidth: .infinity, alignment: .leading)
                // The menu says it too.
                .accessibilityHidden(true)
            OwlLunaMenu(Text("Inside")) {
                OwlLunaPicker(selection: $inside) {
                    Label("Top Level", systemImage: "arrow.up.to.line").tag(UUID?.none)
                    ForEach(folders.filter { tree.canAddFolder(inside: $0.id) }) { folder in
                        Label { Text(tree.path(of: folder.id)) } icon: { SpineChip(cloth: folder.cloth, width: 12) }.tag(UUID?.some(folder.id))
                    }
                }
            } label: {
                ChoiceChip {
                    HStack(spacing: Space.x2) {
                        if let chosen { SpineChip(cloth: chosen.cloth) }
                        Text(place).lineLimit(isLarge ? nil : 1).truncationMode(.head)
                    }
                }
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .layoutPriority(1)
            .accessibilityLabel(Text("Inside"))
            .accessibilityValue(Text(place))
            .accessibilityIdentifier("folder.inside")
        }
    }
}

private struct FolderMenu: ViewModifier {
    let folder: FolderRecord
    let tree: FolderTree
    let folders: [FolderRecord]
    let desk: FolderDesk
    let deleting: () -> Void
    @Environment(LibraryStore.self) private var store
    @Environment(LibraryChangeCenter.self) private var changes
    @Environment(\.undoManager) private var undoManager

    func body(content: Content) -> some View {
        content
            .heldMenu(Text(folder.name), draggable: true) { rows }
            .addToShelf(folder, isPresented: Binding(get: { desk.adding == folder.id }, set: { if !$0 { desk.adding = nil } })) {
                changes.move($0, to: folder, in: store, undoManager: undoManager)
            }
    }

    @ViewBuilder
    private var rows: some View {
        Button { desk.adding = folder.id } label: { Label("Add Notebooks…", systemImage: "books.vertical") }
        Button { desk.rename(folder) } label: { Label("Rename", systemImage: "pencil") }
        if tree.canAddFolder(inside: folder.id) {
            Button { desk.create(inside: folder.id) } label: { Label("New Folder Inside", systemImage: "folder.badge.plus") }
        }
        let places = folders.filter { $0.id != folder.parentID && tree.canMove(folder.id, into: $0.id) }
        if folder.parentID != nil || !places.isEmpty {
            OwlLunaMenu {
                if folder.parentID != nil {
                    Button { move(into: nil) } label: { Label("Top Level", systemImage: "arrow.up.to.line") }
                }
                ForEach(places) { place in
                    Button(tree.path(of: place.id)) { move(into: place.id) }
                }
            } label: { Label("Move Into", systemImage: "arrow.turn.down.right") }
        }
        Button { store.sortFoldersByName(folders) } label: { Label("Sort Shelves A to Z", systemImage: "textformat") }
        OwlLunaMenu {
            OwlLunaPicker(selection: Binding(get: { folder.cloth }, set: { store.setCloth($0, for: folder) })) {
                ForEach(ClothColor.allCases) { cloth in
                    Label { Text(cloth.displayName) } icon: { SpineChip(cloth: cloth, width: 12) }.tag(cloth)
                }
            }
        } label: { Label("Spine Colour", systemImage: "paintpalette") }
        Button(role: .destructive) {
            deleting()
            changes.deleteFolder(folder, in: store, undoManager: undoManager)
        } label: { Label("Delete Folder", systemImage: "trash") }
    }

    private func move(into parent: UUID?) {
        changes.moveFolder(folder, to: FolderTree.Place(parent: parent), in: store, undoManager: undoManager)
    }
}
