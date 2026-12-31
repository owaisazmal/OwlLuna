import SwiftUI

struct PageNavigator: View {
    let session: EditorSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pendingDelete: UUID?
    @State private var goToPage = ""
    @FocusState private var goToFocused: Bool
    @State private var tab = Tab.pages
    @State private var folds = OutlineFolds()
    @State private var barRoom = CGFloat.infinity
    @State private var tabsWidth: CGFloat = 0
    @State private var doneWidth: CGFloat = 0
    @State private var tagging: TagTarget?
    /// The pages ticked while selecting, nil while not selecting. A fresh navigator never is.
    @State private var selection: PageSelection?
    @State private var confirmingDelete = false
    @State private var duplicating = false
    @State private var selectAllWidth: CGFloat = 0
    @State private var countWidth: CGFloat = 0
    @State private var footWidth: CGFloat = 0
    /// Counts the moves made from the Move card, each of which the grid scrolls to.
    @State private var landings = 0

    enum Tab { case pages, bookmarks, contents }

    private var document: NotebookDocument { session.document }
    private var currentPage: Int { session.currentPage }
    /// Contents has a tab only in a notebook whose PDF came with some.
    private var tabs: [Tab] { session.contents.isEmpty ? [.pages, .bookmarks] : [.pages, .bookmarks, .contents] }
    /// Three tabs leave a phone's bar no room beside Done, so there they take a row under it.
    private var tabsFitBar: Bool { barRoom >= tabsWidth + doneWidth + 92 }
    /// Larger text, longer words and narrow windows leave no room for the field beside the tabs, so there it sits under the bar.
    private var goToFitsBar: Bool { tabsFitBar && dynamicTypeSize <= .large && barRoom >= goToWidth + tabsWidth + doneWidth + 92 }
    private let goToWidth: CGFloat = 176
    private var selecting: Bool { selection != nil }
    private var pageIDs: [UUID] { document.pages.map(\.id) }
    private var everyPageSelected: Bool { (selection?.count ?? 0) > 0 && selection?.count == document.pages.count }
    /// Select All keeps its words where the bar has room for them beside the count and Done.
    private var selectAllFitsBar: Bool { barRoom >= selectAllWidth + countWidth + doneWidth + 92 }
    /// The foot bar's actions keep their words where all four fit, and show their symbols where they don't.
    private var footWordsFit: Bool { barRoom >= footWidth + 64 }

    var body: some View {
        NavigationStack {
            Group {
                switch tab {
                case .pages:
                    PageGrid(session: session, selection: $selection, landings: landings, open: open, delete: { pendingDelete = $0 },
                             tag: { tagging = .page($0) })
                        .safeAreaInset(edge: .top, spacing: 0) { if !goToFitsBar, !selecting { goToRow } }
                case .bookmarks: NotebookBookmarks(session: session, open: open)
                case .contents: NotebookContents(session: session, folds: $folds, open: open)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { if !tabsFitBar, !selecting { tabsRow } }
            .background(Color.desk)
            .background {
                tabPicker(inBar: true)
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { tabsWidth = $0 }
                    .hidden()
                if let selection { selectionMeasures(selection) }
            }
            .background {
                if let selection, !document.isReadOnly {
                    PageSelectionKeys(everything: everyPageSelected, canDelete: !selection.isEmpty, undoManager: document.undoManager,
                                      selectAll: { animated { self.selection?.selectAll(pageIDs) } },
                                      done: endSelection, delete: { confirmingDelete = true },
                                      released: { session.canvas?.reclaimKeys() })
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barRoom = $0 }
            .task(id: document.pages.count) { await session.readContents() }
            .onChange(of: session.contents, initial: true) { _, entries in
                var fresh = OutlineFolds(entries)
                if let here = fresh.entry(holding: currentPage, places: document.places) { fresh.open(to: here) }
                folds = fresh
                if entries.isEmpty, tab == .contents { tab = .pages }
            }
            .onChange(of: tab) { _, _ in selection = nil }
            .onChange(of: pageIDs) { _, ids in selection?.keep(only: ids) }
            .onChange(of: selecting, initial: true) { _, on in
                if on, document.isReadOnly { selection = nil }
                // What is done to the pages picked is done with the words typed so far.
                if on { session.canvas?.finishTyping() }
            }
            .navigationTitle(Text(document.pageCountText))
            .navigationBarTitleDisplayMode(.inline)
            .barGround(Color.desk)
            .toolbar {
                if let selection {
                    PageSelectionTopBar(count: selection.count, everything: everyPageSelected, words: selectAllFitsBar,
                                        selectAll: { animated { self.selection?.selectAll(pageIDs) } },
                                        deselectAll: { animated { self.selection?.clear() } },
                                        done: endSelection, doneWidth: { doneWidth = $0 })
                } else {
                    browsingBar
                }
            }
            .toolbar {
                if let selection {
                    PageSelectionFootBar(count: selection.count, pageCount: document.pages.count, words: footWordsFit, isDuplicating: duplicating,
                                         move: movePicked, duplicate: duplicatePicked,
                                         tag: { tagging = .pages(picked()) },
                                         delete: { confirmingDelete = true })
                }
            }
            .notice("Delete this page?", isPresented: Binding(isPresent: $pendingDelete),
                    message: Text("You can undo this.")) {
                Button("Cancel", role: .cancel) {}
                Button("Delete Page", role: .destructive) { if let pendingDelete { session.deletePage(pendingDelete) } }
            }
            .notice(deleteTitle, isPresented: $confirmingDelete, message: deleteMessage) {
                Button("Cancel", role: .cancel) {}
                Button(role: .destructive, action: deletePicked) {
                    (selection?.count ?? 0) == 1 ? Text("Delete Page") : Text("Delete Pages")
                }
            }
            .sheet(item: $tagging, onDismiss: { if selecting { endSelection() } }) { target in
                EditorTagSheet(document: document, target: target)
                    .presentationCornerRadius(Radius.sheet)
                    .appModels()
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Color.surface)
            }
        }
        .interactiveDismissDisabled(selection?.isEmpty == false)
    }

    @ToolbarContentBuilder
    private var browsingBar: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            HStack(spacing: Space.x2) {
                if tab == .pages {
                    Button { session.addPage(after: document.pages.count - 1) } label: {
                        Label("Add Page", systemImage: "plus")
                    }
                    .buttonStyle(.plateIcon)
                    .disabled(document.isReadOnly)
                }
                Button("Done") { dismiss() }
                    .buttonStyle(.owlLuna(.primary, inBar: true))
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { doneWidth = $0 }
            }
        }
        .boardBackground()
        if tabsFitBar {
            ToolbarItem(placement: .principal) {
                tabPicker(inBar: true)
                    .fixedSize()
                    .accessibilityIdentifier("navigator.tabs")
            }
            .boardBackground()
        }
        if tab == .pages, goToFitsBar {
            ToolbarItem(placement: .topBarLeading) {
                OwlLunaSearchField(prompt: "Go to page", text: $goToPage, systemImage: "number", isSearch: false, clears: false, identifier: "navigator.goto",
                                  focus: $goToFocused) {
                    if pageNumber != nil {
                        Button(action: go) {
                            Image(systemName: "arrow.right")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Color.onPrimaryCloth)
                                .frame(width: 28, height: 28)
                                .background(Color.primaryCloth, in: RoundedRectangle.thumb)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Go"))
                        .accessibilityIdentifier("navigator.go")
                    }
                }
                .keyboardType(.numbersAndPunctuation)
                .onSubmit(go)
                .frame(width: goToWidth)
            }
            .boardBackground()
        }
    }

    private func tabPicker(inBar: Bool) -> some View {
        OwlLunaSegmentedPicker("Show", selection: $tab, options: tabs, inBar: inBar) { tab in
            switch tab {
            case .pages: Text("Pages")
            case .bookmarks: Text("Bookmarks")
            case .contents: Text("Contents")
            }
        }
    }

    private var tabsRow: some View {
        tabPicker(inBar: false)
            .accessibilityIdentifier("navigator.tabs")
            .padding(.horizontal, Space.x5)
            .padding(.top, Space.x2)
            .padding(.bottom, Space.x1)
            .background(Color.desk)
    }

    private func open(_ index: Int) {
        dismiss()
        session.go(to: index)
    }

    private var goToRow: some View {
        HStack(spacing: Space.x3) {
            TextField("Go to page", text: $goToPage, prompt: Text("Go to page").foregroundStyle(Color.textSecondary))
                .keyboardType(.numbersAndPunctuation)
                .submitLabel(.go)
                .focused($goToFocused)
                .onSubmit(go)
                .accessibilityLabel(Text("Go to page"))
                .accessibilityIdentifier("navigator.goto")
                .padding(.vertical, Space.x2)
                .owlLunaField(focused: goToFocused) { goToFocused = true }
            Button("Go", action: go)
                .accessibilityIdentifier("navigator.go")
                .buttonStyle(.owlLuna(.primary))
                .disabled(pageNumber == nil)
        }
        .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? Space.x4 : Space.x5)
        .padding(.vertical, Space.x2)
        .background(Color.desk)
    }

    private var pageNumber: Int? {
        guard let number = Int(goToPage.trimmingCharacters(in: .whitespaces)), (1...max(document.pages.count, 1)).contains(number) else { return nil }
        return number
    }

    private func go() {
        guard let number = pageNumber else { return }
        open(number - 1)
    }

    // MARK: Selecting

    /// The widths that say whether the bars' words fit, measured off screen.
    @ViewBuilder
    private func selectionMeasures(_ selection: PageSelection) -> some View {
        Button("Deselect All") {}
            .buttonStyle(.owlLuna(.secondary, inBar: true))
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { selectAllWidth = $0 }
            .hidden()
        PageSelectionCount(count: selection.count)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { countWidth = $0 }
            .hidden()
        PageSelectionFootMeasure()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { footWidth = $0 }
            .hidden()
    }

    private func animated(_ change: () -> Void) {
        withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), change)
    }

    private func endSelection() {
        animated { selection = nil }
    }

    private func picked() -> [UUID] { selection?.ordered(in: pageIDs) ?? [] }

    /// The pages stay selected where they land, so they can be moved again.
    private func movePicked(toSlot slot: Int, saying announcement: String) {
        let ids = picked()
        guard !ids.isEmpty else { return }
        animated { document.movePages(ids, toSlot: slot) }
        landings += 1
        AccessibilityNotification.Announcement(announcement).post()
    }

    private func duplicatePicked() {
        let ids = picked()
        guard !ids.isEmpty, !duplicating else { return }
        duplicating = true
        Task {
            await document.duplicatePages(ids)
            duplicating = false
            endSelection()
        }
    }

    private func deletePicked() {
        let ids = picked()
        guard !ids.isEmpty else { return }
        document.removePages(ids, actionName: ids.count == 1 ? String(localized: "Delete Page") : String(localized: "Delete Pages"))
        endSelection()
    }

    private var deleteTitle: Text {
        let count = selection?.count ?? 0
        if count == 1 { return Text("Delete this page?") }
        return everyPageSelected ? Text("Delete all \(count) pages?") : Text("Delete \(count) pages?")
    }

    private var deleteMessage: Text {
        everyPageSelected ? Text("The notebook will keep one blank page. You can undo this.") : Text("You can undo this.")
    }
}
