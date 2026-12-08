import SwiftUI
import UIKit.UIGestureRecognizerSubclass
import UniformTypeIdentifiers
import CoreTransferable

extension UTType {
    static let pageReference = UTType(exportedAs: "com.owais.owlluna.page-reference")
}

struct PageReference: Codable, Transferable, Hashable {
    let id: UUID
    /// Every page lifted with it, in the notebook's order, when several are dragged as one.
    var stack: [UUID]?
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .pageReference)
    }
}

/// The navigator's Pages tab: every page as a tile, or as a row at accessibility sizes. A page is opened with a tap, dragged
/// to a new place, and held for its card. While selecting, a tap ticks it and the ticked pages are dragged as one stack.
struct PageGrid: View {
    let session: EditorSession
    /// The pages ticked while selecting, nil when nothing is being selected.
    @Binding var selection: PageSelection?
    /// Goes up when the ticked pages are sent somewhere from the Move card, and the grid follows them there.
    var landings = 0
    let open: (Int) -> Void
    let delete: (UUID) -> Void
    let tag: (UUID) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @PaperNight private var night
    /// The pages in the hand, in the notebook's order: one, or every ticked page.
    @State private var lifted: [UUID] = []
    @State private var dropTarget: UUID?
    @State private var images = PageImages()
    @State private var keys = HeldKeys()

    private var document: NotebookDocument { session.document }
    private var currentPage: Int { session.currentPage }

    var body: some View {
        grid.sensoryFeedback(.alignment, trigger: dropTarget) { _, target in target != nil }
            .background { if selection != nil { ShiftProbe(keys: keys) } }
    }

    private var grid: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if dynamicTypeSize.isAccessibilitySize {
                    LazyVStack(spacing: Space.x3) { cells }
                        .padding(Space.x4)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130, maximum: 180), spacing: Space.x5, alignment: .top)],
                              spacing: Space.x6) { cells }
                        .padding(Space.x5)
                }
            }
            .onAppear { if let page = session.shownPage { proxy.scrollTo(page.id, anchor: .center) } }
            .onChange(of: landings) { _, _ in
                guard let first = document.pages.first(where: { selection?.contains($0.id) == true }) else { return }
                withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { proxy.scrollTo(first.id, anchor: .center) }
            }
        }
    }

    private var cells: some View {
        let pages = document.pages
        var stack = Stack()
        if let selection {
            for (index, page) in pages.enumerated() where selection.contains(page.id) {
                if stack.pages.isEmpty { stack.first = index }
                stack.last = index
                stack.pages.append(page)
                stack.ids.append(page.id)
            }
        }
        return ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
            cell(page, at: index, stack: stack)
        }
    }

    /// The ticked pages the notebook still has, in its order, and the places of the first and the last.
    private struct Stack {
        var pages: [NotebookPage] = []
        var ids: [UUID] = []
        var first = 0
        var last = 0

        /// The gap one place before the first ticked page, unless the pages already stand together at the front.
        var earlier: Int? { last - first + 1 == pages.count && first == 0 ? nil : max(first - 1, 0) }
        /// The gap one place after the last, unless they already stand together at the end of `count` pages.
        func later(of count: Int) -> Int? { last - first + 1 == pages.count && last == count - 1 ? nil : min(last + 2, count) }
    }

    private func cell(_ page: NotebookPage, at index: Int, stack: Stack) -> some View {
        let isCurrent = index == currentPage, isSelecting = selection != nil
        let isSelected = selection?.contains(page.id) == true
        // One ticked page is dragged as any page is; from two, a ticked page takes the others with it.
        let stacked = isSelected && stack.pages.count > 1
        return Button { tap(page, at: index) } label: {
            PageThumbnailCell(document: document, page: page, index: index, isCurrent: isCurrent,
                              isSelecting: isSelecting, isSelected: isSelected, images: images)
        }
        .buttonStyle(.plain)
        .overlay { if stacked { grip(page, of: stack) } }
        .hoverEffect(.lift)
        .overlay { if showsRule(on: page.id) { insertionBar(after: dropsAfter(index)) } }
        .heldMenu(Text("Page \(index + 1)"), when: !document.isReadOnly && !isSelecting, draggable: true) { menu(for: page, at: index) }
        .onDrag {
            lifted = [page.id]
            return provider(PageReference(id: page.id))
        }
        .dropDestination(for: PageReference.self) { items, _ in
            dropTarget = nil
            guard let item = items.first else { return false }
            return drop(item, on: page.id)
        } isTargeted: { targeted in
            if targeted { dropTarget = page.id } else if dropTarget == page.id { dropTarget = nil }
        }
        .accessibilityLabel(isCurrent ? Text("Page \(index + 1) of \(document.pages.count), current") : Text("Page \(index + 1) of \(document.pages.count)"))
        .accessibilityValue(Text([page.isBoard ? String(localized: "Whiteboard") : nil, page.bookmark == nil ? nil : String(localized: "Bookmarked"),
                                  page.tags.isEmpty ? nil : String(localized: "tagged \(page.tags.formatted(.list(type: .and)))")]
            .compactMap { $0 }.joined(separator: ", ")))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelecting ? Text("Selects or deselects this page") : Text("Opens this page"))
        .accessibilityActions {
            if !document.isReadOnly {
                if stacked {
                    if let slot = stack.earlier { Button("Move earlier") { moveStack(stack.ids, toSlot: slot) } }
                    if let slot = stack.later(of: document.pages.count) { Button("Move later") { moveStack(stack.ids, toSlot: slot) } }
                } else {
                    if index > 0 { Button("Move earlier") { move(page.id, to: index - 1) } }
                    if index < document.pages.count - 1 { Button("Move later") { move(page.id, to: index + 1) } }
                }
                if !isSelecting { Button("Select") { select(page) } }
            }
        }
        .id(page.id)
    }

    private func tap(_ page: NotebookPage, at index: Int) {
        if selection != nil { tick(page) } else { open(index) }
    }

    /// Starts selecting with one page ticked, which is also where a Shift-click's run begins.
    private func select(_ page: NotebookPage) {
        var fresh = PageSelection()
        fresh.toggle(page.id)
        selection = fresh
    }

    /// Ticks or unticks a page. With Shift held, a click or a tap ticks every page from the one ticked last to this one.
    private func tick(_ page: NotebookPage) {
        if keys.takeShift() {
            selection?.extend(to: page.id, in: document.pages.map(\.id))
        } else {
            selection?.toggle(page.id)
        }
    }

    /// Lies over a ticked tile while several are ticked: a tap still unticks it, and a drag lifts every ticked page as
    /// one stack. The tile under it keeps its own drag, so a page dragged alone looks as it always has.
    private func grip(_ page: NotebookPage, of stack: Stack) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture { tick(page) }
            .onDrag {
                lifted = stack.ids
                return provider(PageReference(id: page.id, stack: stack.ids))
            } preview: {
                PageStackPreview(pages: sheets(of: stack, under: page), count: stack.ids.count, images: images, night: night)
                    .environment(\.colorScheme, colorScheme)
            }
            .accessibilityHidden(true)
    }

    /// Up to three of the lifted pages for the preview: the one touched, then those after it, then those before.
    private func sheets(of stack: Stack, under page: NotebookPage) -> [NotebookPage] {
        guard let start = stack.pages.firstIndex(where: { $0.id == page.id }) else { return [page] }
        return (0..<min(3, stack.pages.count)).map { stack.pages[(start + $0) % stack.pages.count] }
    }

    private func provider(_ reference: PageReference) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.register(reference)
        return provider
    }

    /// One page takes the place of the page it is dropped on. Several go into the gap beside it, and a drop on one of
    /// them changes nothing.
    private func drop(_ item: PageReference, on target: UUID) -> Bool {
        guard !document.isReadOnly, let destination = document.index(of: target) else { return false }
        let pages = document.pages.map(\.id), named = Set(item.stack ?? [])
        let stack = pages.filter(named.contains)
        guard stack.count > 1 else { return move(stack.first ?? item.id, to: destination) }
        guard !named.contains(target) else { return false }
        return moveStack(stack, toSlot: PageOrder.slot(droppingOn: destination, moving: named, in: pages))
    }

    /// The rule is left off the pages in a stack, where a drop does nothing.
    private func showsRule(on pageID: UUID) -> Bool {
        dropTarget == pageID && !(lifted.count > 1 && lifted.contains(pageID))
    }

    /// What is dropped on a later page lands after it; on an earlier one, before it.
    private func dropsAfter(_ index: Int) -> Bool {
        guard let from = document.pages.firstIndex(where: { lifted.contains($0.id) }) else { return false }
        return from < index
    }

    /// Sits in the gap on the side the page will land.
    private func insertionBar(after: Bool) -> some View {
        let vertical = !dynamicTypeSize.isAccessibilitySize
        let shift = ((vertical ? Space.x5 : Space.x3) / 2 + 1.5) * (after ? 1 : -1)
        let alignment: Alignment = vertical ? (after ? .trailing : .leading) : (after ? .bottom : .top)
        return InsertionRule(vertical: vertical)
            .stroke(Color.mustard, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 5]))
            .frame(width: vertical ? 3 : nil, height: vertical ? nil : 3)
            .offset(x: vertical ? shift : 0, y: vertical ? 0 : shift)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @discardableResult
    private func move(_ pageID: UUID, to destination: Int) -> Bool {
        guard !document.isReadOnly, let from = document.index(of: pageID), from != destination,
              document.pages.indices.contains(destination) else { return false }
        withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) {
            document.movePage(from: from, to: destination)
        }
        AccessibilityNotification.Announcement(String(localized: "Moved to page \(destination + 1)")).post()
        return true
    }

    @discardableResult
    private func moveStack(_ stack: [UUID], toSlot slot: Int) -> Bool {
        let moved = withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) {
            document.movePages(stack, toSlot: slot)
        }
        if moved { AccessibilityNotification.Announcement(String(localized: "Moved \(stack.count) pages")).post() }
        return moved
    }

    @ViewBuilder
    private func menu(for page: NotebookPage, at index: Int) -> some View {
        if !document.isReadOnly {
            Button { session.addPage(before: index) } label: {
                Label("Insert Page Before", systemImage: "arrow.up.doc")
            }
            Button { session.addPage(after: index) } label: {
                Label("Insert Page After", systemImage: "doc.badge.plus")
            }
            Button { Task { await session.duplicatePage(at: index) } } label: {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            if page.bookmark == nil {
                Button { document.setBookmark("", forPage: page.id) } label: { Label("Bookmark", systemImage: "bookmark") }
            } else {
                Button { document.setBookmark(nil, forPage: page.id) } label: { Label("Remove Bookmark", systemImage: "bookmark.slash") }
            }
            Button { tag(page.id) } label: { Label("Tags…", systemImage: "tag") }
            if index > 0 {
                Button { move(page.id, to: index - 1) } label: { Label("Move Earlier", systemImage: "arrow.backward") }
            }
            if index < document.pages.count - 1 {
                Button { move(page.id, to: index + 1) } label: { Label("Move Later", systemImage: "arrow.forward") }
            }
            MenuBreak()
            Button { select(page) } label: { Label("Select", systemImage: "checkmark.rectangle.portrait") }
                .accessibilityIdentifier("navigator.page.select")
            MenuBreak()
            Button(role: .destructive) { delete(page.id) } label: { Label("Delete", systemImage: "trash") }
        }
    }
}

/// When a touch or a click last began with Shift held.
@MainActor
private final class HeldKeys {
    var shiftedAt: TimeInterval?

    /// True for the tap a Shift-click ends in, and not for what is pressed later without a touch of its own.
    func takeShift() -> Bool {
        defer { shiftedAt = nil }
        return shiftedAt.map { ProcessInfo.processInfo.systemUptime - $0 < 1 } ?? false
    }
}

/// Watches its window for touches and clicks that begin with Shift held. It never takes one.
private struct ShiftProbe: UIViewRepresentable {
    let keys: HeldKeys

    func makeUIView(context: Context) -> ProbeView { ProbeView() }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.watch.keys = keys
    }

    final class ProbeView: UIView {
        let watch = Watch()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            isUserInteractionEnabled = false
            watch.view?.removeGestureRecognizer(watch)
            window?.addGestureRecognizer(watch)
        }
    }

    final class Watch: UIGestureRecognizer {
        var keys: HeldKeys?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            keys?.shiftedAt = event.modifierFlags.contains(.shift) ? event.timestamp : nil
            state = .failed
        }
    }
}

/// The dashed rule marking where a dragged page, or a dragged tab, will land.
struct InsertionRule: Shape {
    let vertical: Bool

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: vertical ? CGPoint(x: rect.midX, y: rect.minY) : CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: vertical ? CGPoint(x: rect.midX, y: rect.maxY) : CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}
