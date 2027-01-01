import SwiftUI
import SwiftData
import StoreKit

struct OpenNotebook: Identifiable, Hashable {
    let id: UUID
    var pageID: UUID?
    /// What the editor zooms out of and back into: the cover unless the open started somewhere else.
    var zoomSource: String

    init(id: UUID, pageID: UUID? = nil, zoomSource: String? = nil) {
        self.id = id
        self.pageID = pageID
        self.zoomSource = zoomSource ?? "cover-\(id.uuidString)"
    }
}

struct LibraryRootView: View {
    @Environment(LibraryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \FolderRecord.sortIndex) private var folders: [FolderRecord]
    @State private var scope: LibraryScope? = .all
    /// The folders gone through by the cases on their shelves, which an iPhone's Back returns through.
    @State private var trail: [UUID] = []
    @State private var open: OpenNotebook?
    @State private var showingSettings = false
    @State private var creating = false
    @State private var creatingQuickNote = false
    @Environment(AppModel.self) private var app
    @Environment(LaunchCurtain.self) private var curtain: LaunchCurtain?
    @State private var sceneID: String?
    @State private var changes = LibraryChangeCenter()
    @State private var libraryUndo = UndoManager()
    @State private var openingToday = false
    @State private var triedRestore = false
    @State private var performingAction = false
    /// A link that came before the app was ready or while the launch splash was up, carried out once it can be.
    @State private var heldAction: AppAction?
    /// PDFs the app was opened with, waiting for the app to be ready to ask where they go.
    @State private var heldPDFs: [URL] = []
    /// Files of notebooks the app was opened with, waiting the same way to come in.
    @State private var heldNotebooks: [URL] = []
    @State private var incoming = IncomingPDFDesk()
    /// What sync is waiting to be told, shown once the library is in front.
    @State private var syncQuestion: SyncCenter.Question?
    @State private var window = EditorWindow()
    @SceneStorage(WindowMemory.openNotebookKey) private var restoredNotebook = ""
    @SceneStorage("owlluna.besideNotebook") private var restoredBeside = ""
    @Namespace private var zoom
    @State private var sidebar = SidebarControl()
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.requestReview) private var requestReview
    @State private var rootWidth: CGFloat = 0
    @State private var detailWidth: CGFloat = 0
    @State private var verticalBar: VerticalBar?
    @State private var topBand: TopBand?
    /// An iPhone Duo turning has neither strip for a moment, and the library keeps its places' layout until one comes back.
    @State private var turning = false
    @State private var showingShelves = false
    @State private var shelfRequests = ShelfRequests()
    @State private var front = FrontSpot()
    /// A window reopening its notebook builds the library behind it only once something needs it, so the page isn't held up.
    @State private var libraryWaits = LibraryRootView.launchReopens

    /// At launch, whether some window is about to reopen a notebook. Each window's library waits until it knows whether it's that one.
    private static var launchReopens: Bool {
        AppModel.shared.phase == .starting && UIApplication.shared.connectedScenes.contains {
            $0.session.role == .windowApplication && WindowMemory.reopens(in: $0.session.persistentIdentifier)
        }
    }

    /// With Reduce Motion the editor cross-fades in over the library instead of zooming out of the cover.
    private var usesZoom: Bool { !reduceMotion }

    private var folder: FolderRecord? { scope?.folder(in: folders) }

    /// The place on show as the sidebar and the thumb index choose it, from where Back goes to the list of them.
    private var chosenScope: Binding<LibraryScope?> {
        Binding(get: { scope }, set: { if $0 != scope { (scope, trail) = ($0, []) } })
    }

    /// Opens a folder from the shelf. One inside the folder on show is a step on, and the one that is in is a step back.
    private func showFolder(_ id: UUID) {
        if trail.last == id { trail.removeLast() } else if let folder, folder.parentID != id { trail.append(folder.id) }
        scope = .folder(id)
    }

    /// The folder an iPhone's Back returns to; nil for the list of places.
    private var cameFrom: String? { trail.reversed().compactMap { id in folders.first { $0.id == id }?.name }.first }

    private func goBack() {
        trail.removeAll { id in !folders.contains { $0.id == id } }
        scope = trail.popLast().map(LibraryScope.folder)
    }

    /// An iPhone Duo keeps the library's places in its vertical bar instead of a sidebar, or opened upright along its top band.
    private var strip: ThumbIndex.Strip? {
        .of(bar: verticalBar, band: topBand, compact: sizeClass == .compact, phone: Device.isPhone)
    }
    private var railBar: VerticalBar? { if case .column(let bar) = strip { bar } else { nil } }
    private var inStrip: Bool { strip != nil || turning }

    private var shelf: some View {
        ShelfView(scope: scope ?? .all, zoomNamespace: zoom, onOpen: { openNotebook($0.id) },
                  onOpenPage: { openNotebook($0.id, pageID: $1) },
                  onOpenZoomed: { openNotebook($0.id, pageID: $1, zoomSource: $2) }, onCreate: { creating = true },
                  onQuickNote: quickNote, onWhiteboard: newWhiteboard, onShowFolder: showFolder,
                  isCovered: open != nil || creating || showingSettings || showingShelves)
    }

    @ViewBuilder
    private var library: some View {
        if inStrip {
            NavigationStack { shelf }
                .overlay { thumbIndex }
                .environment(\.verticalBar, railBar)
                .environment(\.libraryInStrip, true)
                .sheet(isPresented: $showingShelves) {
                    NavigationStack {
                        LibrarySidebar(scope: chosenScope, showingSettings: Binding(get: { false }, set: { if $0 { openSettingsFromShelves() } }),
                                       hideSidebar: { showingShelves = false })
                    }
                    .background(LibraryUndoKeys())
                    .environment(changes)
                    .presentationCornerRadius(Radius.sheet)
                    .appModels()
                }
                .onChange(of: scope) { showingShelves = false }
        } else {
            NavigationSplitView {
                LibrarySidebar(scope: chosenScope, showingSettings: $showingSettings, hideSidebar: hidesSidebar ? { sidebar.toggle() } : nil, library: front)
            } detail: {
                NavigationStack {
                    shelf.modifier(BoardSidebarToggle(shows: sizeClass == .regular && !sidebarBeside) { sidebar.toggle() })
                        .modifier(PlateBack(shows: Device.isPhone && sizeClass == .compact, folder: cameFrom, action: goBack))
                }
                .makesRoomForTrafficLights()
                .background(SidebarAnchor(control: sidebar))
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
            }
        }
    }

    /// The thumb index down the vertical bar, clear of the status bar, or along the top band, from the screen's edge.
    @ViewBuilder
    private var thumbIndex: some View {
        if let strip {
            let index = ThumbIndex(scope: chosenScope, strip: strip, onCreate: { creating = true }, onQuickNote: quickNote, onWhiteboard: newWhiteboard,
                                   onShelves: { showingShelves = true }, onSettings: { showingSettings = true })
            switch strip {
            case .column(let bar):
                index
                    .padding(.top, bar.top)
                    .padding(.bottom, bar.bottom)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: bar.edge == .leading ? .leading : .trailing)
                    .ignoresSafeArea()
            case .band(let band):
                index
                    .padding(.leading, band.leading)
                    .padding(.trailing, band.trailing)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .ignoresSafeArea()
            }
        }
    }

    /// The shelves sheet goes before Settings comes up in its place.
    private func openSettingsFromShelves() {
        showingShelves = false
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            showingSettings = true
        }
    }

    var body: some View {
        ZStack {
            Group {
                if libraryWaits { Color.clear } else { AnyView(library) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rootWidth = $0 }
            .tint(Color.accentColor)
            .environment(changes)
            .environment(\.libraryUndo, libraryUndo)
            .environment(shelfRequests)
            .environment(window)
            .accessibilityHidden(editorCoversLibrary)
            .disabled(editorCoversLibrary)
            .onChange(of: strip) { old, new in turning = old != nil && new == nil }
            .task(id: turning) {
                guard turning else { return }
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { turning = false }
            }

            if !usesZoom, let open {
                EditorPanes(primary: open, sceneID: sceneID) { self.open = nil }
                    .environment(window)
                    .environment(\.verticalBar, verticalBar)
                    .id(open.id)
                    .accessibilityAddTraits(.isModal)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: open)
        .incomingPDFs(incoming, active: !usesZoom || open == nil, leading: sidebarWidth, clearsSearch: open == nil,
                      edge: open == nil ? .bottom : .top)
        .libraryNotices(window, incoming, active: !usesZoom || open == nil)
        .editorCover($open, enabled: usesZoom, window: window) { item in
            EditorPanes(primary: item, sceneID: sceneID) { open = nil }
                .libraryNotices(window, incoming, active: true)
                .environment(window)
                .appModels(app)
                .risesIntoTitlebar()
                .environment(\.verticalBar, verticalBar)
                .navigationTransition(.zoom(sourceID: item.zoomSource, in: zoom))
                // A sideways finger drag on the page would otherwise pull the editor shut without its save-and-close.
                .interactiveDismissDisabled()
                .incomingPDFs(incoming, active: true, edge: .top)
        }
        .sheet(isPresented: $creating) {
            NewNotebookView(folder: folder) { id in
                openNotebook(id)
            }
            .presentationCornerRadius(Radius.sheet)
            .appModels()
            .presentationDetents([.large])
            .presentationSizing(.page)
        }
        .sheet(isPresented: $showingSettings) {
            OwlLunaSettingsView()
                .presentationCornerRadius(Radius.sheet)
                .appModels()
                .presentationSizing(.page)
        }
        .background {
            // On a view of its own: two file choosers on one view don't both open.
            Color.clear.fileImporter(isPresented: $shelfRequests.importNotebooks, allowedContentTypes: NotebookFile.importContentTypes,
                                     allowsMultipleSelection: true) { result in
                if case .success(let files) = result { incoming.bringIn(files, shelf: folder?.id, store: store) }
            }
        }
        .onChange(of: app.sync.question, initial: true) { _, question in syncQuestion = question }
        .notice(Text(SyncQuestion.title(syncQuestion ?? .firstSync)),
                // Taken down because something came in front of the library, the question still stands for when it is back.
                isPresented: Binding(get: { syncQuestion != nil && libraryInFront }, set: { if !$0, libraryInFront { syncQuestion = nil } }),
                message: Text(SyncQuestion.message(syncQuestion ?? .firstSync))) {
            Button(SyncQuestion.refuse(syncQuestion ?? .firstSync), role: .cancel) { Task { await app.sync.answer(false) } }
                .accessibilityIdentifier("sync.question.refuse")
            Button(SyncQuestion.allow(syncQuestion ?? .firstSync)) { Task { await app.sync.answer(true) } }
                .accessibilityIdentifier("sync.question.allow")
        }
        .background(SceneReader {
            sceneID = $0
            window.scene = $0
        })
        .background(VerticalBarReader { verticalBar = $0 })
        .background(TopBandReader { topBand = $0 })
        .keyboardShortcut(for: { if front.isFront { creating = true } }, enabled: libraryInFront)
        .background {
            if libraryInFront {
                Group {
                    Button("Quick Note") { if front.isFront { quickNote() } }.keyboardShortcut("n", modifiers: [.command, .shift])
                    Button("Today's Page") { if front.isFront { openToday() } }.keyboardShortcut("t", modifiers: .command)
                    // With a keyboard attached the list of places can have the keys instead of the shelf.
                    Button("Undo") { if front.isFront { libraryUndo.undo() } }.keyboardShortcut("z", modifiers: .command)
                    Button("Redo") { if front.isFront { libraryUndo.redo() } }.keyboardShortcut("z", modifiers: [.command, .shift])
                    if #available(iOS 26, *), sizeClass == .regular, !inStrip {
                        Button(sidebarBeside ? "Hide Sidebar" : "Show Sidebar") { if front.isFront { sidebar.toggle() } }
                            .keyboardShortcut("s", modifiers: [.command, .control])
                    }
                }
                .hidden()
                .accessibilityHidden(true)
            }
        }
        // None of them does anything behind a card, a sheet or a notice.
        .background { FrontProbe(spot: front) }
        .onChange(of: open) {
            if $1 == nil {
                window.beside = nil
                window.active = nil
                libraryWaits = false
                if $0 != nil { askForRating() }
            } else {
                window.closedSaved = false
            }
            rememberWindow()
        }
        .onChange(of: window.isLeaving) { if $1 { libraryWaits = false } }
        .onChange(of: shelfRequests.incomingPDFs.isEmpty) { if !$1 { libraryWaits = false } }
        .onChange(of: window.selected) { rememberWindow() }
        .onChange(of: window.tabs.map(\.id)) { rememberWindow() }
        .onChange(of: window.beside?.id) {
            restoredBeside = open == nil ? "" : $1?.uuidString ?? ""
            rememberWindow()
        }
        .onChange(of: sceneID) {
            if let sceneID, !WindowMemory.reopens(in: sceneID, fallback: restoredNotebook) { libraryWaits = false }
            Task { await restoreOpenNotebook() }
        }
        .onAppear {
            window.openNotebook = { id, page in Task { await perform(.open(id, page: page)) } }
            incoming.toShelf = { shelfRequests.incomingPDFs += $0 }
            incoming.open = { id, page in window.openNotebook?(id, page) }
            incoming.isOnShow = { id in shownID == id || window.beside?.id == id }
            window.isUnderCard = { [weak desk = incoming] in desk?.isAsking ?? false }
        }
        .task { await shareLaunchPDFs() }
        .task(id: app.phase) { await openWhatWaits() }
        .onChange(of: app.pendingAction) { takePendingAction() }
        .onChange(of: curtain?.isUp) { Task { await openWhatWaits() } }
        .onOpenURL(perform: follow)
    }

    /// The notebook on show in the editor's first pane: the tab on show, when there are tabs.
    private var shownID: UUID? { open == nil ? nil : window.selected ?? open?.id }

    /// Before iPadOS 26 the system's own button does this.
    private var hidesSidebar: Bool {
        if #available(iOS 26, *) { sizeClass == .regular } else { false }
    }

    /// The sidebar stands beside the shelves only when they are narrower than the window.
    private var sidebarBeside: Bool { rootWidth - detailWidth > 1 }

    /// How much of the window the sidebar takes beside the shelves, which a card with no button of its own centres beside.
    private var sidebarWidth: CGFloat { open == nil && !inStrip && sizeClass == .regular && sidebarBeside ? rootWidth - detailWidth : 0 }

    /// A link is carried out at once, unless the app is still starting or the launch splash is up. A PDF, shared from
    /// Files or dropped on the app's icon, waits the same way to be asked where it goes.
    private func follow(_ url: URL) {
        if NotebookFile.isOne(url) || IncomingPDFs.isPDF(url) {
            if NotebookFile.isOne(url) { heldNotebooks.append(url) } else { heldPDFs.append(url) }
            if !deliverPDFs() { curtain?.hurry() }
            return
        }
        guard let action = AppAction(url: url) else { return }
        if app.phase == .ready, curtain?.isUp != true {
            Task { await perform(action) }
        } else {
            hold(action)
        }
    }

    /// Keeps a link for later; saying so sends the launch splash away, or keeps it from coming.
    private func hold(_ action: AppAction) {
        heldAction = action
        curtain?.hurry()
    }

    /// Once the app is ready and the launch splash has gone: what a link or a shortcut asked for, or else the notebook the window had open.
    private func openWhatWaits() async {
        await restoreOpenNotebook()
        takePendingAction()
        deliverPDFs()
        guard app.phase == .ready, let action = heldAction, curtain?.holds() != true else { return }
        heldAction = nil
        await perform(action)
    }

    /// Asks where the PDFs waiting go, a new notebook or one there is; not before the app is ready and the launch
    /// splash has gone, so the question shows.
    @discardableResult
    private func deliverPDFs() -> Bool {
        // Only with files waiting is the splash asked: asking sends it away.
        guard !heldPDFs.isEmpty || !heldNotebooks.isEmpty else { return true }
        guard app.phase == .ready, curtain?.holds() != true else { return false }
        incoming.receive(heldPDFs, store: store)
        incoming.bringIn(heldNotebooks, shelf: folder?.id, store: store)
        heldPDFs = []
        heldNotebooks = []
        return true
    }

    /// `-sharePDF <name,name>` hands the app PDFs as a share from Files does, `-sharePDFAfter <seconds>` a while after launch.
    /// `-shareNotebook <title>` hands it a file of one notebook the same way.
    private func shareLaunchPDFs() async {
        #if DEBUG
        guard LaunchOptions.usesTestStorage else { return }
        let title = LaunchOptions.value("-shareNotebook"), names = LaunchOptions.value("-sharePDF")
        guard title != nil || names != nil else { return }
        if let delay = LaunchOptions.value("-sharePDFAfter").flatMap(Double.init) { try? await Task.sleep(for: .seconds(delay)) }
        if let title, let url = await SharedNotebookSeed.write(named: title) { follow(url) }
        guard let names else { return }
        for name in names.split(separator: ",") {
            if let url = SharedPDFSeed.write(named: String(name)) { follow(url) }
        }
        #endif
    }

    private func takePendingAction() {
        guard app.phase == .ready, let action = app.pendingAction, curtain?.holds() != true else { return }
        app.pendingAction = nil
        Task { await perform(action) }
    }

    /// Carries out a widget link or shortcut from wherever this window is: sheets are put away, and an editor
    /// showing another notebook saves and closes first.
    private func perform(_ action: AppAction) async {
        await app.start()
        if curtain?.holds() == true { return hold(action) }
        guard !performingAction else { return }
        performingAction = true
        defer { performingAction = false }
        if creating || showingSettings {
            creating = false
            showingSettings = false
            try? await Task.sleep(for: .milliseconds(600))
        }
        do {
            let id: UUID
            var page: UUID?
            switch action {
            case .today:
                (id, page) = try await todayPage()
            case .quickNote:
                id = try await store.createQuickNote(folder: nil)
            case .continueWriting:
                guard let last = store.lastOpenedNotebook else { return }
                id = last.id
            case .open(let notebook, let linked):
                guard let record = store.record(notebook), !record.isTrashed else { return }
                id = notebook
                page = linked
            }
            if let current = shownID, current != id, window.beside?.id != id {
                if window.goesToItsWindow(id, page: page) { return }
                // With tabs open the notebook gets a tab; a notebook on its own makes way for it.
                if window.tabs.count > 1 { return window.show(OpenNotebook(id: id, pageID: page)) }
                window.closing = .library
                NotificationCenter.default.post(name: .owlLunaCloseEditor, object: current)
                for _ in 0..<100 where open != nil { try? await Task.sleep(for: .milliseconds(100)) }
                guard open == nil else { return }
                try? await Task.sleep(for: .milliseconds(500))
            }
            if open != nil {
                if window.beside?.id == id { window.active = id }
                if let page { NotificationCenter.default.post(name: .owlLunaShowPage, object: id, userInfo: ["page": page]) }
            } else {
                openNotebook(id, pageID: page)
            }
        } catch {
            window.quickNoteError = error.localizedDescription
        }
    }

    /// ⌘T, starting a journal first if there isn't one.
    private func openToday() {
        guard libraryInFront, !openingToday else { return }
        openingToday = true
        Task {
            defer { openingToday = false }
            do {
                let (id, page) = try await todayPage()
                openNotebook(id, pageID: page, zoomSource: scope == .all ? "today-\(id.uuidString)" : nil)
            } catch {
                window.quickNoteError = error.localizedDescription
            }
        }
    }

    /// The daily journal, started first if there isn't one, and today's page in it.
    private func todayPage() async throws -> (id: UUID, page: UUID?) {
        let id = try await store.journalForToday()
        return (id, await store.prepareTodayPage(id))
    }

    private func rememberWindow() {
        restoredNotebook = shownID?.uuidString ?? ""
        guard let sceneID else { return }
        WindowMemory.remember(shownID, beside: window.beside?.id, tabs: window.tabs.count > 1 ? window.tabs.map(\.id) : [], in: sceneID)
    }

    /// Skipped once if this window's last restore crashed.
    private func restoreOpenNotebook() async {
        guard app.phase == .ready, open == nil, !triedRestore, let sceneID else { return }
        if WindowMemory.reopens(in: sceneID, fallback: restoredNotebook), curtain?.holds() == true { return }
        triedRestore = true
        defer { if open == nil { libraryWaits = false } }
        BenchProbes.phase("reopenBegins")
        // After the app was stopped iPadOS can list no sessions at all here, so this window always keeps its own.
        WindowMemory.keep(only: Set(UIApplication.shared.openSessions.map(\.persistentIdentifier)).union([sceneID]))
        if WindowMemory.restoreCrashed(in: sceneID) {
            restoredNotebook = ""
            return
        }
        let remembered = WindowMemory.remembered(in: sceneID) ?? (UUID(uuidString: restoredNotebook), UUID(uuidString: restoredBeside), [])
        // A newer version from another device is brought in first, for a few seconds at most, so the window doesn't start from an older copy.
        // The library shows meanwhile if that takes a while.
        let showLibrary = Task {
            try await Task.sleep(for: .milliseconds(300))
            libraryWaits = false
        }
        await app.sync.pullNewer([remembered.notebook, remembered.beside].compactMap { $0 }, within: SyncCenter.reopenLimit)
        showLibrary.cancel()
        guard open == nil else { return }
        window.restore(remembered.tabs.filter { store.record($0).map { !$0.isTrashed } ?? false }.map { OpenNotebook(id: $0) })
        guard let id = remembered.notebook, let record = store.record(id), !record.isTrashed else { return rememberWindow() }
        // What a link or a shortcut asked for is shown in place of the notebook the window had.
        guard !window.isOpenElsewhere(id), app.pendingAction == nil, heldAction == nil else { return }
        let beside = remembered.beside.flatMap(store.record)
        WindowMemory.setRestoring(true, in: sceneID)
        // With no library built there is no cover to zoom out of: the notebook is simply there.
        var reopening = Transaction()
        reopening.disablesAnimations = libraryWaits
        withTransaction(reopening) { openNotebook(id) }
        if open == nil { libraryWaits = false }
        if let beside, beside.id != id, !beside.isTrashed, open?.id == id, !window.isOpenElsewhere(beside.id) { window.beside = OpenNotebook(id: beside.id) }
        try? await Task.sleep(for: .seconds(3))
        WindowMemory.setRestoring(false, in: sceneID)
    }

    /// Library shortcuts only act when nothing else is in front of the library.
    private var libraryInFront: Bool {
        open == nil && !creating && !showingSettings && !creatingQuickNote && app.phase == .ready && curtain?.isUp != true
    }

    private func askForRating() {
        // Not after a close that went wrong, nor when the notebook only made way for another.
        guard window.takeClosedSaved(), !performingAction, RatingAsk.isAllowed, RatingAsk.notebookClosed() else { return }
        Task {
            // Once the editor has gone back into its cover, and only if nothing else came in front.
            try? await Task.sleep(for: .seconds(1))
            guard libraryInFront, syncQuestion == nil, !performingAction, !NotebookLock.shared.isAsking, windowIsClear else { return }
            RatingAsk.asked()
            requestReview()
        }
    }

    /// This window is being worked in and shows nothing over the library. Left due otherwise, to ask another time.
    private var windowIsClear: Bool {
        guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.session.persistentIdentifier == sceneID }) as? UIWindowScene,
              scene.activationState == .foregroundActive else { return false }
        return !scene.windows.contains { $0.rootViewController?.presentedViewController != nil }
    }

    private func quickNote() { createAndOpen { try await store.createQuickNote(folder: folder) } }

    private func newWhiteboard() { createAndOpen { try await store.createWhiteboard(folder: folder) } }

    private func createAndOpen(_ create: @escaping () async throws -> UUID) {
        guard libraryInFront else { return }
        creatingQuickNote = true
        Task {
            defer { creatingQuickNote = false }
            do {
                openNotebook(try await create())
            } catch {
                window.quickNoteError = error.localizedDescription
            }
        }
    }

    /// Without the zoom transition the editor is drawn over the library, which then must not be reachable.
    private var editorCoversLibrary: Bool { !usesZoom && open != nil }

    /// Only one editor per window: while one is open, the library can't switch it to another notebook.
    private func openNotebook(_ id: UUID, pageID: UUID? = nil, zoomSource: String? = nil) {
        guard open == nil else { return }
        if window.linkReturn?.destination != id { window.linkReturn = nil }
        if window.goesToItsWindow(id, page: pageID) { return }
        let notebook = OpenNotebook(id: id, pageID: pageID, zoomSource: zoomSource)
        // A locked notebook asks before it opens; the editor asks again if it is reached some other way.
        guard let record = store.record(id), record.isLocked, !NotebookLock.shared.isUnlocked(id), NotebookLock.shared.isAvailable else {
            return show(notebook)
        }
        let title = record.title.orUntitled
        Task {
            guard await NotebookLock.shared.unlock(id, title: title) else { return }
            if open == nil { return show(notebook) }
            // Another notebook opened first. This one has no editor to lock it again.
            if open?.id != id { NotebookLock.shared.lock(id) }
        }
    }

    /// Opens the editor on a notebook. Tabs left open the last time take it in among them.
    private func show(_ notebook: OpenNotebook) {
        guard !window.goesToItsWindow(notebook.id, page: notebook.pageID) else { return }
        #if DEBUG
        SaveInterruption.openBegan()
        #endif
        window.show(notebook)
        BenchProbes.phase("editorOpened")
        open = notebook
    }
}

extension View {
    /// ⌘N: new notebook, from anywhere in the library. Off while an editor is open, which has its own ⌘N.
    func keyboardShortcut(for newNotebook: @escaping () -> Void, enabled: Bool) -> some View {
        background {
            if enabled {
                Button("New Notebook", action: newNotebook)
                    .keyboardShortcut("n", modifiers: .command)
                    .hidden()
                    .accessibilityHidden(true)
            }
        }
    }
}

