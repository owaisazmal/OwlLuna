import SwiftUI
import SwiftData

/// What the rail asks of the shelf on show, which is where importing and scanning live.
@Observable @MainActor
final class ShelfRequests {
    var importPDF = false
    var scan = false
    /// A new folder inside the one on show.
    var newFolder = false
    /// Files of notebooks are chosen and brought in by the window, whichever shelf is on show.
    var importNotebooks = false
    /// PDFs shared from Files or dropped on the app's icon, for the shelf to import into the folder on show.
    var incomingPDFs: [URL] = []
}

extension EnvironmentValues {
    /// Whether the library's places stand in the system's column or band, which leaves the shelf no bar of its own.
    @Entry var libraryInStrip = false
}

/// The library's places in an iPhone Duo's vertical bar, or turned along an opened Duo's top band, cut like a dictionary's
/// thumb index: a tab for each place, the chosen one in cloth and standing out, New at the head and Settings at the foot.
/// A folder's folders show after it while it, or one inside it, is chosen.
struct ThumbIndex: View {
    enum Strip: Equatable {
        case column(VerticalBar)
        case band(TopBand)

        /// The vertical bar on a phone or in a compact window, else the top band an opened Duo keeps upright.
        static func of(bar: VerticalBar?, band: TopBand?, compact: Bool, phone: Bool) -> Strip? {
            if let bar, compact || phone { return .column(bar) }
            return band.map(Strip.band)
        }
    }

    @Binding var scope: LibraryScope?
    let strip: Strip
    let onCreate: () -> Void
    let onQuickNote: () -> Void
    let onWhiteboard: () -> Void
    let onShelves: () -> Void
    let onSettings: () -> Void
    @Environment(LibraryStore.self) private var store
    @Environment(ShelfRequests.self) private var requests
    @Environment(LibraryChangeCenter.self) private var changes
    @Environment(\.libraryUndo) private var undoManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \FolderRecord.sortIndex) private var folders: [FolderRecord]
    @Query(filter: #Predicate<NotebookRecord> { $0.deletedAt == nil }) private var notebooks: [NotebookRecord]
    @State private var adding = false
    @State private var front = FrontSpot()
    /// The ends of the band's row that tabs run on past.
    @State private var hidden: Edge.Set = []

    /// How far the chosen tab stands out over the shelf.
    private static let standOut: CGFloat = 8
    private static let tabHeight: CGFloat = 38
    private static let button: CGFloat = 44
    private static let fade: CGFloat = 20

    private var across: Bool { if case .band = strip { true } else { false } }

    var body: some View {
        Group {
            switch strip {
            case .column(let bar): column(bar)
            case .band(let band): row(band)
            }
        }
        .dynamicTypeSize(...barTextLimit)
        .background { FrontProbe(spot: front) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Shelves"))
    }

    private func column(_ bar: VerticalBar) -> some View {
        VStack(spacing: Space.x2) {
            newMenu(split: .below(Text("New Menu")))
                .padding(.trailing, bar.margin)
            ScrollView {
                VStack(spacing: Space.x1) { places(length: bar.width) }
                    .padding(.vertical, Space.x1)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: Space.x2) { foot }
                .buttonStyle(.plateIcon)
                .padding(.trailing, bar.margin)
        }
        .frame(width: bar.width + Self.standOut, alignment: .trailing)
    }

    /// New, Shelves and Settings stand in the middle of the band's region for a bar, as the editor's buttons do.
    private func row(_ band: TopBand) -> some View {
        let middle = band.top + max(band.height - band.top - Self.button, 0) / 2
        return HStack(alignment: .top, spacing: Space.x2) {
            newMenu(split: .beside(Text("New Menu")))
                .padding(.top, middle)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: Space.x1) { places(length: band.height) }
                        .padding(.horizontal, Space.x1)
                        .frame(height: band.height + Self.standOut, alignment: .top)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .onScrollGeometryChange(for: Edge.Set.self) { geometry in
                    let x = geometry.contentOffset.x, end = geometry.contentSize.width - geometry.containerSize.width
                    return (x > 1 ? Edge.Set.leading : []).union(x < end - 1 ? .trailing : [])
                } action: { _, edges in hidden = edges }
                .mask { edgeFade }
                .onChange(of: scope, initial: true) { old, new in
                    guard let new else { return }
                    withAnimation(old == new ? nil : Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { proxy.scrollTo(new) }
                }
            }
            HStack(spacing: Space.x2) { foot }
                .buttonStyle(.plateIcon)
                .padding(.top, middle)
        }
        .frame(height: band.height + Self.standOut, alignment: .top)
    }

    /// The tabs fade out at an end they run on past.
    private var edgeFade: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(hidden.contains(.leading) ? 0 : 1), .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: Self.fade)
            Color.black
            LinearGradient(colors: [.black, .black.opacity(hidden.contains(.trailing) ? 0 : 1)], startPoint: .leading, endPoint: .trailing)
                .frame(width: Self.fade)
        }
    }

    @ViewBuilder
    private func places(length: CGFloat) -> some View {
        let tree = FolderTree(folders: folders)
        let byID = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        tab(.all, title: String(localized: "All notebooks"), short: String(localized: "All"), icon: "books.vertical", length: length)
        tab(.favorites, title: String(localized: "Favourites"), icon: "star", length: length)
        ForEach(tree.children(of: nil), id: \.self) { id in folderTabs(id, depth: 0, tree: tree, byID: byID, length: length) }
        ForEach(store.smartShelves) { shelf in
            tab(.smart(shelf.id), title: shelf.name, icon: "line.3.horizontal.decrease.circle", length: length)
        }
        ForEach(Tags.counts(notebooks)) { tag in tab(.tag(tag.name), title: tag.name, icon: "tag", length: length) }
        tab(.trash, title: String(localized: "Recently deleted"), short: String(localized: "Deleted"), icon: "trash", length: length)
    }

    @ViewBuilder
    private var foot: some View {
        Button(action: onShelves) { Label("Shelves", systemImage: "sidebar.leading") }
            .accessibilityHint(Text("Shows every shelf, to add, rename or move them"))
            .accessibilityIdentifier("index.shelves")
        Button { if front.isFront { onSettings() } } label: { Label("Settings", systemImage: "gearshape") }
            .keyboardShortcut(",", modifiers: .command)
            .accessibilityIdentifier("index.settings")
    }

    private func newMenu(split: MenuSplit) -> some View {
        let folder: FolderRecord? = if case .folder(let id) = scope { folders.first { $0.id == id } } else { nil }
        return OwlLunaMenu(split: split) {
            Button(action: onCreate) { Label("New Notebook", systemImage: "book.closed") }
            Button(action: onQuickNote) { Label("Quick Note", systemImage: "square.and.pencil") }
            Button(action: onWhiteboard) { Label("Whiteboard", systemImage: "scribble.variable") }
            Button { requests.importPDF = true } label: { Label("Import PDF…", systemImage: "doc.richtext") }
            if DocumentScan.isAvailable {
                Button { requests.scan = true } label: { Label("Scan Documents…", systemImage: "doc.viewfinder") }
            }
            Button { requests.importNotebooks = true } label: { Label("Import Notebooks…", systemImage: "square.and.arrow.down") }
                .accessibilityIdentifier("library.new.importNotebooks")
            if folder != nil {
                MenuBreak()
                Button { adding = true } label: { Label("Add Notebooks…", systemImage: "books.vertical") }
                    .accessibilityIdentifier("index.new.addNotebooks")
                if FolderTree(folders: folders).canAddFolder(inside: folder?.id) {
                    Button { requests.newFolder = true } label: { Label("New Folder Inside", systemImage: "folder.badge.plus") }
                        .accessibilityIdentifier("index.new.folderInside")
                }
            }
        } label: {
            Label("New", systemImage: "plus").labelStyle(.iconOnly)
        } primaryAction: {
            onCreate()
        }
        .accessibilityIdentifier("index.new")
        .addToShelf(folder, isPresented: $adding) { moved in
            if let folder { changes.move(moved, to: folder, in: store, undoManager: undoManager) }
        }
    }

    /// A folder's tab, then those of the folders inside it while the chosen place is somewhere among them.
    private func folderTabs(_ id: UUID, depth: Int, tree: FolderTree, byID: [UUID: FolderRecord], length: CGFloat) -> AnyView {
        guard let folder = byID[id] else { return AnyView(EmptyView()) }
        let opens: Bool = if case .folder(let chosen) = scope { tree.subtree(id).contains(chosen) } else { false }
        return AnyView(Group {
            tab(.folder(id), title: folder.name, cloth: folder.cloth, depth: depth, length: length)
                .dropDestination(for: NotebookReference.self) { items, _ in
                    let ids = Set(items.map(\.id))
                    let moved = notebooks.filter { ids.contains($0.id) }
                    changes.move(moved, to: folder, in: store, undoManager: undoManager)
                    return !moved.isEmpty
                }
            if opens {
                ForEach(tree.children(of: id), id: \.self) { child in
                    folderTabs(child, depth: depth + 1, tree: tree, byID: byID, length: length)
                }
            }
        })
    }

    /// `length` is how far a tab reaches in from the screen's edge before the chosen one's stand-out.
    private func tab(_ place: LibraryScope, title: String, short: String? = nil, icon: String? = nil, cloth: ClothColor? = nil,
                     depth: Int = 0, length: CGFloat) -> some View {
        let chosen = scope == place
        let indent = chosen ? 0 : Self.standOut + CGFloat(min(depth, 2)) * Space.x2
        let shape = across ? Self.hanging : Self.shape
        return Button { scope = place } label: {
            HStack(spacing: Space.x1) {
                if let cloth {
                    SpineChip(cloth: cloth).scaleEffect(0.8)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(chosen ? Color.onPrimaryCloth : Color.sidebarTint)
                }
                Text(short ?? title)
                    .font(depth > 0 ? .caption2.weight(.medium) : .caption.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !across { Spacer(minLength: 0) }
            }
            .foregroundStyle(chosen ? Color.onPrimaryCloth : Color.ink)
            .modifier(TabCut(across: across, depth: depth, length: length + Self.standOut - indent))
            .background { if chosen { IndexCloth(shape: shape) } }
            .plate(in: shape, fill: chosen ? .clear : Color.surface, flat: chosen)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .springLoadingBehavior(.enabled)
        .padding(.leading, across ? 0 : indent)
        .id(place)
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: icon ?? "folder") }
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("index.\(title)")
    }

    /// Cut square on the side that runs off the screen.
    private static let shape = UnevenRoundedRectangle(topLeadingRadius: Radius.plate, bottomLeadingRadius: Radius.plate, style: .continuous)
    /// Square at the top, where a tab along the band runs off the screen.
    private static let hanging = UnevenRoundedRectangle(bottomLeadingRadius: Radius.plate, bottomTrailingRadius: Radius.plate, style: .continuous)

    /// A tab down the column is as wide as the strip; one along the band is as wide as its name and reaches down to `length`.
    private struct TabCut: ViewModifier {
        let across: Bool
        let depth: Int
        let length: CGFloat

        func body(content: Content) -> some View {
            if across {
                content
                    .frame(minHeight: 20)
                    .padding(.horizontal, Space.x3)
                    .padding(.bottom, Space.x3)
                    .frame(minWidth: 56, maxWidth: 168)
                    .frame(height: length, alignment: .bottom)
            } else {
                content
                    .padding(.leading, Space.x2)
                    .frame(height: depth > 0 ? ThumbIndex.tabHeight - 6 : ThumbIndex.tabHeight)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

/// The cobalt cloth of the chosen tab, woven and edged like the sidebar's chosen row.
private struct IndexCloth: View {
    let shape: UnevenRoundedRectangle
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        shape.fill(Color.primaryCloth)
            .overlay {
                if contrast != .increased {
                    shape.fill(ImagePaint(image: ClothWeave.tile, scale: 1))
                    shape.strokeBorder(ClothWeave.bevel, lineWidth: 1)
                }
            }
    }
}
