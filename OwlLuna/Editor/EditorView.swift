import SwiftUI
import Combine
import PhotosUI
import PencilKit
import UniformTypeIdentifiers

struct EditorView: View {
    let document: NotebookDocument
    let initialPageID: UUID?
    let initialPlace: EditorPlace?
    /// True while a locked notebook is behind its lock screen.
    var isCovered = false
    /// Hands over the editor's session once it is on screen, for the window to ask where its pages are.
    var shown: (EditorSession) -> Void = { _ in }
    let close: () -> Void
    @State private var slot = SessionSlot()
    @Environment(\.editorPaneWidth) private var width

    init(document: NotebookDocument, initialPageID: UUID? = nil, initialPlace: EditorPlace? = nil, isCovered: Bool = false,
         shown: @escaping (EditorSession) -> Void = { _ in }, close: @escaping () -> Void) {
        self.document = document
        self.initialPageID = initialPageID
        self.initialPlace = initialPlace
        self.isCovered = isCovered
        self.shown = shown
        self.close = close
    }

    var body: some View {
        let session = slot.session { EditorSession(document: document, initialPageID: initialPageID, initialPlace: initialPlace) }
        EditorContent(session: session, isCovered: isCovered, width: width, close: close)
            .onAppear { shown(session) }
    }
}

/// What the bar's buttons measure. Only the title and the zoom read what changes often, in views of their own, so a new measure redraws those alone.
@MainActor
@Observable
private final class BarWidths {
    var undo: CGFloat = 96
    var buttons: CGFloat = 232
    /// The wide set of buttons, whichever set is in the bar, and Back to Pages in words.
    var wide: CGFloat = 435
    var leaveBoard: CGFloat = 161
    var zoom: CGFloat = 121
    /// The whole of the title, however little of it shows.
    var title: CGFloat = .infinity
    /// How far the traffic lights of a window on an iPad move the buttons in.
    var lights: CGFloat = 0
    /// The same on a Mac, measured in the bar.
    var macLights: CGFloat = 0
}

/// Holds the title to the room the bar's buttons leave it.
private struct TitleRoom<Title: View>: View {
    let bar: BarWidths
    let room: (BarWidths, CGFloat) -> CGFloat?
    @ViewBuilder let title: Title
    @Environment(\.trafficLightsRoom) private var lights
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let room = room(bar, lights) {
            title.frame(maxWidth: BarRoom.titleBesideZoom(room, zoom: bar.zoom, title: bar.title, textSize: textSize) ?? room)
                .fixedSize(horizontal: true, vertical: false)
                // At accessibility sizes iOS keeps a second copy of the title for the Large Content Viewer, with no width.
                .background { title.fixedSize().hidden().onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { bar.title = $0 } } }
        } else {
            title.frame(width: 0).clipped().hidden()
        }
    }
}

/// Shows `inBar` where the title leaves room for the zoom control, and `elsewhere` where it doesn't.
private struct ZoomPlace<InBar: View, Elsewhere: View>: View {
    let bar: BarWidths
    let room: (BarWidths, CGFloat) -> CGFloat?
    @ViewBuilder let inBar: InBar
    @ViewBuilder let elsewhere: Elsewhere
    @Environment(\.trafficLightsRoom) private var lights
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if BarRoom.titleBesideZoom(room(bar, lights), zoom: bar.zoom, title: bar.title, textSize: textSize) != nil { inBar } else { elsewhere }
    }
}

/// The bar keeps the size a title had at first if it changes while the notebook is still opening, so it is told to measure it again.
private struct TitleFitter: UIViewRepresentable {
    final class Marker: UIView {
        override func layoutSubviews() {
            super.layoutSubviews()
            DispatchQueue.main.async { [weak self] in self?.fit() }
        }

        private func fit() {
            var view = superview
            while let next = view, !(next is UINavigationBar) { view = next.superview }
            guard let titles = (view as? UINavigationBar)?.items?.compactMap(\.titleView), let title = titles.first(where: isDescendant),
                  abs(title.bounds.width - bounds.width) > 0.5 else { return }
            title.sizeToFit()
        }
    }

    func makeUIView(context: Context) -> Marker {
        let marker = Marker()
        marker.isUserInteractionEnabled = false
        return marker
    }

    func updateUIView(_ marker: Marker, context: Context) {}
}

/// A title that was too wide when the notebook opened is left out of the bar for good, so it is handed back when its room changes.
private struct TitleKeeper: View {
    let bar: BarWidths
    let room: (BarWidths, CGFloat) -> CGFloat?
    @Environment(\.trafficLightsRoom) private var lights

    var body: some View { Hand(room: room(bar, lights)) }

    private struct Hand: UIViewRepresentable {
        let room: CGFloat?

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context: Context) {
            DispatchQueue.main.async { [weak view] in
                var above = view?.superview
                while let next = above, !(next is UINavigationBar) { above = next.superview }
                guard let bar = above as? UINavigationBar, bar.window != nil else { return }
                bar.layoutIfNeeded()
                guard let item = bar.topItem, let title = item.titleView, title.window == nil else { return }
                item.titleView = nil
                item.titleView = title
            }
        }
    }
}

enum BarRoom {
    /// The title's chip, and what Record grows by while it stops a recording. With less left the bar is cut down.
    static let least: CGFloat = 54
    /// What the longest clock adds to that, in the largest text a bar takes.
    static let clock: CGFloat = 74

    /// The pane less the trailing buttons, the back button and its gaps, any other leading button and the traffic lights' gap.
    static func left(pane: CGFloat, trailing: CGFloat, leading: CGFloat = 0, lights: CGFloat = 0) -> CGFloat {
        pane - trailing - 90 - leading - (lights > 0 ? lights + Space.x2 : 0)
    }

    /// What a title there may take. Under the lights, nil when not even the chip fits.
    static func title(pane: CGFloat, trailing: CGFloat, leading: CGFloat = 0, lights: CGFloat = 0) -> CGFloat? {
        let room = left(pane: pane, trailing: trailing, leading: leading, lights: lights)
        guard room < 44 else { return room }
        return lights > 0 ? nil : 44
    }

    /// What a title may take beside the zoom control, or nil if the zoom goes to More: under 120 points, or cut in larger text.
    static func titleBesideZoom(_ room: CGFloat?, zoom: CGFloat, title: CGFloat, textSize: DynamicTypeSize) -> CGFloat? {
        guard let room, room - zoom >= 120 else { return nil }
        guard title > room - zoom else { return room }
        return textSize > .large ? nil : room - zoom
    }
}

/// Makes the editor's session once: the screen around the editor makes its view again each time it is redrawn.
@MainActor
private final class SessionSlot {
    private var made: EditorSession?

    func session(_ make: () -> EditorSession) -> EditorSession {
        if let made { return made }
        let session = make()
        made = session
        return session
    }
}

/// Only this button reads the recording's time, so the timer redraws it and not the editor around it.
private struct RecordButton: View {
    let recorder: NotebookRecorder
    let isCompact: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if recorder.isRecording {
            let seconds = Int(recorder.elapsed)
            Button { recorder.stopRecording() } label: {
                HStack(spacing: Space.x2) {
                    Image(systemName: "stop.fill")
                        .symbolEffect(.breathe, options: .repeating, isActive: !reduceMotion)
                    if !isCompact {
                        Text(PlaybackScrubber.clock(recorder.elapsed))
                            .monospacedDigit()
                            .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(seconds)))
                            .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: seconds)
                    }
                }
            }
            .buttonStyle(.owlLuna(.destructive, compact: true, inBar: true))
            .padding(.horizontal, Space.x1)
            .accessibilityLabel(Text("Stop Recording"))
            .accessibilityValue(Text(Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))))
            .accessibilityIdentifier("editor.record")
        } else {
            Button { recorder.startRecording() } label: { Label("Record Audio", systemImage: "mic") }
                .disabled(recorder.isReadOnly)
                .accessibilityIdentifier("editor.record")
        }
    }
}

fileprivate struct EditorContent: View {
    @Bindable var session: EditorSession
    var isCovered = false
    let close: () -> Void

    @Environment(LibraryStore.self) private var store
    @Environment(FlashcardLibrary.self) private var flashcards
    @Environment(AppModel.self) private var app: AppModel?
    @Environment(EditorWindow.self) private var window: EditorWindow?
    @Environment(\.editorPane) private var pane
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.verticalBar) private var verticalBar
    @State private var paneWidth: CGFloat = 1024
    @State private var hasSideInsets = false
    @State private var topBand: TopBand?
    @State private var pickingBeside = false
    @State private var showingRecordingsSheet = false
    @State private var showingPages = false
    @State private var showingRecordings = false
    @State private var importingPDF = false
    @State private var pdfImport: PDFImportRun?
    @State private var showingPhotoPicker = false
    @State fileprivate var photoItem: PhotosPickerItem?
    @State private var export: ExportJob?
    @State private var confirmingDelete = false
    @State private var goToPage = false
    @State private var goToText = ""
    @State private var renaming = false
    @State private var titleText = ""
    @State fileprivate var errorMessage: String?
    @State private var paperMode: PaperDrawer.Mode?
    @State private var editingCover: NotebookRecord?
    @State private var knownPages: Set<UUID> = []
    @State private var photoBecomesPage = true
    @State private var showingStickers = false
    @State private var pickingLink = false
    @State private var renamingLink = false
    @State private var linkLabel = ""
    @State private var noteBusy = false
    @State private var namingBookmark: UUID?
    @State private var bookmarkName = ""
    @State private var editingNotes: NotesTarget?
    @State private var presenterPanel: Bool?
    @State private var presentingSince = Date.now
    @State private var readingInk: InkToRead?
    @State private var hidesTranscript = false
    @State private var scanning = false
    @State private var takingPhotos = false
    @State private var showingDeck = false
    @State private var cardDraft: CardDraft?
    @State private var studyGuide: StudyGuideRequest?
    @State private var showingBoardGuide = false
    @State private var tagging: TagTarget?
    @AppStorage(SettingsKey.whiteboardTipSeen) private var boardTipSeen = false
    @AppStorage(SettingsKey.leftHanded) private var leftHanded = false
    @AppStorage(SettingsKey.secondScreen) private var secondScreen = SecondScreen.mirror
    @State private var highlightColor = HighlightColor.last
    @State private var findText = ""
    @FocusState private var findFocused: Bool
    @ScaledMetric(relativeTo: .body) private var findWidth: CGFloat = 260
    @ScaledMetric(relativeTo: .body) private var compactFindWidth: CGFloat = 190
    @State private var bar = BarWidths()
    /// What the page's ribbons take of the top corner, or in Focus Mode the way out of it, and the size of the bar over what is selected.
    @State private var cornerSize = CGSize.zero
    @State private var barSize = CGSize.zero
    /// How much a bar over the page has to give up to fit, 0 being nothing.
    @State private var barForm = 0

    init(session: EditorSession, isCovered: Bool, width: CGFloat?, close: @escaping () -> Void) {
        self.session = session
        self.isCovered = isCovered
        self.close = close
        // At the pane's width from the start, the bar is built once instead of narrow first.
        if let width { _paneWidth = State(initialValue: width) }
    }

    private struct NotesTarget: Identifiable {
        let id: UUID
    }

    private struct InkToRead: Identifiable {
        let id = UUID()
        let ink: [PKDrawing]
    }

    /// Notes and the next page sit beside the page while a second screen shows it, or when asked for.
    private var showsPresenterPanel: Bool {
        session.mode == .presenting && !isCompact && (presenterPanel ?? ExternalDisplay.shared.isShowing)
    }

    /// What was said sits beside the page while a transcribed recording is replayed.
    private var showsTranscriptPanel: Bool {
        session.mode == .replaying && !isCompact && !session.replayLines.isEmpty && !hidesTranscript
    }

    /// A pane beside another notebook has about half a window: its bar keeps the essentials and the rest move into More.
    private var isNarrow: Bool { paneWidth < EditorPanes.narrowWidth }
    /// Bold, Italic and Underline stand in a text box's bar only where the bar still clears the page ribbons.
    private var textBarIsRoomy: Bool {
        !(isCompact || dynamicTypeSize.isAccessibilitySize) && paneWidth - lane.leading - lane.trailing >= (dynamicTypeSize > .large ? 820 : 760)
    }
    private var isCompact: Bool { sizeClass == .compact || isNarrow }

    /// Where the system keeps a vertical bar, as an iPhone Duo does folded and opened sideways, the bar and the tools
    /// stand in it, and the title and page go over the page's top margin.
    private var railBar: VerticalBar? { pane == .single ? verticalBar : nil }
    /// Opened and held upright it keeps a band across the top instead, and they stand in a row along it.
    private var bandBar: TopBand? { pane == .single && railBar == nil ? topBand : nil }
    /// Whether the bar's buttons and the tools are in the system's column or band, in place of the app's bar and tray.
    private var inStrip: Bool { railBar != nil || bandBar != nil }
    /// The pane, less what an iPhone's bar has for margins beyond an iPad's 10 points. A notched one on its side has room past the safe area to make up for it.
    private var barPane: CGFloat { Device.isPhone && !hasSideInsets ? paneWidth - 2 * ((paneWidth > 402 ? 20 : 16) - 10) : paneWidth }
    /// What the wide set of buttons leaves the title, with an open whiteboard's button and Back to Pages as a symbol.
    private var wideBarRoom: CGFloat {
        let board = session.openBoard != nil
        return BarRoom.left(pane: barPane, trailing: bar.wide + (board ? Self.boardMenuWidth : 0),
                            leading: board && session.pageBehindBoard != nil ? 44 + Space.x2 : 0, lights: max(bar.lights, bar.macLights))
    }
    /// The bar keeps the essentials in a narrow pane, and where the wide set would crowd out the title.
    private var isBarNarrow: Bool { isNarrow || wideBarRoom < BarRoom.least }
    private var showsClock: Bool { !isCompact && wideBarRoom >= BarRoom.least + BarRoom.clock }
    /// Back to Pages gives up its words before the bar gives up a button, or a recording its clock.
    private var namesLeaveBoard: Bool {
        wideBarRoom - (bar.leaveBoard - 44) >= BarRoom.least + (session.recorder.isRecording && showsClock ? BarRoom.clock : 0)
    }
    /// The whiteboard's button and the gap beside it.
    private static let boardMenuWidth: CGFloat = 52 + Space.x4
    /// In the smallest bars Redo makes room for the button that stops a recording, 57 at most. Its shortcut stays, and a held Undo redoes too.
    private var showsRedo: Bool {
        !session.recorder.isRecording || BarRoom.left(pane: barPane, trailing: 2 * bar.undo + 57, lights: max(bar.lights, bar.macLights)) >= 44
    }

    /// The bar's buttons that a narrow bar, the rail or the band has no room for are rows of More.
    private var barInMore: Bool { isBarNarrow || inStrip }

    /// An open whiteboard has its own button in the bar, where there is room for one; otherwise its rows are in More.
    private var showsBoardMenu: Bool { session.openBoard != nil && !isBarNarrow && !inStrip }
    private var showsLeaveBoard: Bool { showsBoardMenu && session.pageBehindBoard != nil }
    /// Where the whiteboard guide finds each control: the column, the band, a narrow pane's More, or the bar and tray.
    private var guideLayout: WhiteboardGuide.Layout { railBar != nil ? .rail : bandBar != nil ? .band : isBarNarrow ? .narrow : .bar }

    /// With two notebooks in the window, keyboard shortcuts go to the one last touched.
    private var isActivePane: Bool { pane == .single || window?.active == nil || window?.active == document.id }

    /// `always` keeps one under a sheet of this notebook's own, never behind another.
    private func shortcut(_ key: KeyEquivalent, _ modifiers: EventModifiers = .command, always: Bool = false) -> KeyboardShortcut? {
        isActivePane && (!isPresentingModal || always && !isBehindSheet) ? KeyboardShortcut(key, modifiers: modifiers) : nil
    }

    fileprivate var document: NotebookDocument { session.document }
    private var cloth: ClothColor { document.manifest.cover.cloth }

    var body: some View {
        // The layout is a 20 KB value and every modifier below would copy it onto the stack, more than an iPad's main thread has.
        studySheets(sheets(AnyView(layout)))
    }

    private var layout: some View {
        NavigationStack {
            HStack(spacing: 0) {
                if side == .leading { AnyView(sidePanels) }
                pageStack
                if side == .trailing { AnyView(sidePanels) }
            }
            .background {
                Color.desk.ignoresSafeArea()
                TopBandReader { topBand = $0 }
            }
            // The first layout comes with no width yet; taken for a pane, it would build the narrow bar and then the wide one.
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { paneWidth = $0 } }
            .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.leading + $0.safeAreaInsets.trailing > 0 } action: { hasSideInsets = $0 }
            .onGeometryChange(for: CGFloat.self) { proxy in
                guard #available(iOS 26.0, *), !Device.isMac else { return 0 }
                let corners = proxy.containerCornerInsets
                return max(corners.topLeading.width, corners.topTrailing.width)
            } action: { bar.lights = $0 }
            .systemBar(rail: session.mode == .writing ? railBar : nil, band: session.mode == .writing ? bandBar : nil) {
                AnyView(stripBar(.vertical))
            } row: {
                AnyView(stripBar(.horizontal))
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .modifier(EditorBar(shown: session.mode == .writing && !inStrip))
        }
        .makesRoomForTrafficLights()
        .onChange(of: inStrip, initial: true) { _, railed in
            guard session.toolsInRail != railed else { return }
            session.toolsInRail = railed
            session.canvas?.toolTrayDidChange()
        }
        .onReceive(NotificationCenter.default.publisher(for: .owlLunaPencilSeen)) { _ in session.pencilSeen() }
        .statusBarHidden(session.mode != .writing)
        .persistentSystemOverlays(session.mode == .writing ? .automatic : .hidden)
    }

    /// The side the ribbons and the panels beside the page keep to.
    private var side: HorizontalEdge { .editorSide(leftHanded: leftHanded) }

    @ViewBuilder
    private var sidePanels: some View {
        if showsPresenterPanel {
            PresenterPanel(session: session, since: presentingSince, side: side) {
                if let page = session.shownPage { editingNotes = NotesTarget(id: page.id) }
            }
            .frame(width: 300)
            .transition(.move(edge: side.edge))
        }
        if showsTranscriptPanel {
            TranscriptPanel(session: session, side: side)
                .frame(width: 300)
                .transition(.move(edge: side.edge))
        }
        if showsPagesColumn {
            PagesColumn(session: session, side: side)
                .transition(.move(edge: side.edge))
        }
    }

    /// An iPhone wide enough for it, as an unfolded iPhone Duo is, keeps the pages beside the page while nothing else is there.
    private var showsPagesColumn: Bool {
        Device.isPhone && sizeClass == .regular && pane == .single && session.mode == .writing && !showsPresenterPanel && !showsTranscriptPanel
    }

    private var pageStack: some View {
        PageStack(session: session)
            .ignoresSafeArea(edges: .bottom)
            .background {
                Group {
                    Button("Page After Current") { session.addPage(after: session.currentPage) }
                        .keyboardShortcut(shortcut("n", always: true))
                        .disabled(document.isReadOnly || [.replaying, .selecting, .finding, .selectingText].contains(session.mode))
                    // The ribbons give way to other bars, and their keys mustn't go with them.
                    if session.mode == .writing {
                        Button("Bookmark Page", action: toggleBookmark).keyboardShortcut(shortcut("d")).disabled(document.isReadOnly)
                        Button("Pages") { showingPages = true }.keyboardShortcut(shortcut("p", [.command, .shift]))
                    }
                    Button("Find in Notebook") { enter(.finding) }
                        .keyboardShortcut(shortcut("f"))
                    if session.mode == .finding {
                        Button("Next Match") { session.finder.step(1) }.keyboardShortcut(shortcut("g", always: true))
                        Button("Previous Match") { session.finder.step(-1) }.keyboardShortcut(shortcut("g", [.command, .shift], always: true))
                    }
                    Button("Focus Mode") { enter(session.mode == .focus ? .writing : .focus) }
                        .keyboardShortcut(shortcut("f", [.command, .control], always: true))
                    Button("Present") { enter(session.mode == .presenting ? .writing : .presenting) }
                        .keyboardShortcut(shortcut(.return, [.command, .option], always: true))
                    if session.mode != .writing {
                        Button("Done") { enter(.writing) }.keyboardShortcut(shortcut(.escape, [], always: true))
                    } else if !showsRedo {
                        redoButton
                    }
                    ToolShortcuts(session: session, isActive: isActivePane && !isPresentingModal)
                }
                .hidden()
                .accessibilityHidden(true)
            }
            .overlay(alignment: side.topCorner) {
                switch session.mode {
                case .writing:
                    if !inStrip, !barReachesCorner {
                        ribbons.padding(Edge.Set(side.edge), shapesReachRibbons ? ToolTray.lane : 0)
                            .onGeometryChange(for: CGSize.self) { $0.size } action: { cornerSize = $0 }
                            .padding(lane)
                    }
                case .focus:
                    focusExit
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { cornerSize = $0 }
                        // It stays in reach, under the bar.
                        .padding(.top, barReachesCorner ? barSize.height + Space.x2 : 0)
                        .padding(lane)
                case .presenting, .replaying, .selecting, .finding, .selectingText: EmptyView()
                }
            }
            .overlay(alignment: .top) { banners.padding(lane) }
            .overlay(alignment: .top) {
                Group {
                    if session.mode == .selecting || session.inkSelectionCount > 0 {
                        AnyView(inkBar)
                    } else if session.mode == .finding {
                        findBar
                    } else if session.mode == .selectingText {
                        textBar
                    } else if session.crop != nil {
                        AnyView(cropBar)
                    } else if session.selection != nil, session.mode != .presenting {
                        arrangeBar
                    } else {
                        VStack(spacing: 0) {
                            if inStrip, session.mode == .writing { AnyView(runningHead) }
                            returnBar
                            if session.mode == .writing, session.openBoard != nil, !boardTipSeen { boardTip }
                        }
                    }
                }
                .padding(lane)
            }
            .overlay(alignment: .bottom) {
                if session.mode == .presenting {
                    presentationBar
                } else if session.mode == .replaying {
                    ReplayBar(session: session, room: paneWidth - (showsTranscriptPanel ? 300 : 0),
                              transcript: isCompact || session.replayLines.isEmpty ? nil : !hidesTranscript,
                              toggleTranscript: { withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { hidesTranscript.toggle() } },
                              done: { enter(.writing) })
                        .floatingBar(gives: true)
                        .padding(.horizontal, Space.x2)
                        .padding(.bottom, Space.x5)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if session.isEditingText, session.mode == .writing || session.mode == .focus, !isCovered, let box = session.selectedItem?.text {
                    TypeStrip(session: session, box: box, room: paneWidth)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay(alignment: .bottom) { FindSteps(session: session, side: side) }
            .overlay { AnyView(TrayDock(session: session, room: paneWidth, isShown: session.showsToolTray && !isCovered && !inStrip, use: use)) }
            .overlay {
                if let point = session.dish, session.mode == .writing || session.mode == .focus, !isCovered {
                    InkDish(session: session, point: point)
                }
            }
            .overlay { AnyView(ZStack { InkCard(session: session); if !isCovered { UndoWheel(session: session) } }) }
            .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: session.showsToolTray)
            .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: session.isEditingText)
            .onChange(of: session.showsToolTray) { session.canvas?.toolTrayDidChange() }
            .onChange(of: trayLane) { session.canvas?.toolTrayDidChange() }
            .onChange(of: session.mode) { session.dish = nil }
    }

    private var trayLane: TrayEdge? { session.trayLane(at: Toolbox.shared.edge) }

    /// In a narrow pane the bar for caught ink takes the ribbons' place, as it does in Select Ink. One over something selected does where it reaches them, on an iPhone on its side too.
    private var barReachesCorner: Bool {
        if isCompact, session.inkSelectionCount > 0, session.mode == .writing { return true }
        guard Device.isPhone || isNarrow, session.selection != nil || session.inkSelectionCount > 0 else { return false }
        return barSize.width > roomAcross - (cornerSize.width + Space.x2) * 2
    }

    /// How wide the pages are beside the tray's lane and an unfolded iPhone Duo's column of pages.
    private var roomAcross: CGFloat { paneWidth - (showsPagesColumn ? PagesColumn.width : 0) - lane.leading - lane.trailing }

    /// What a bar over the page is offered. Offered the width it has just taken, it could drop words that fit.
    private var barRoom: CGFloat { max(roomAcross - Space.x2 * 2, 0) }

    /// Too little room for Done to grow with the text: a narrow pane, or an iPhone Duo opened upright, beside its column of pages.
    private var barIsTight: Bool { isCompact || roomAcross < EditorPanes.narrowWidth }

    /// What the tray keeps of the pages' edges, and the strip of shapes under one at the top. A bar that takes the tray's place has its lane too.
    private var lane: EdgeInsets {
        switch session.showsToolTray ? trayLane : nil {
        case .leading: EdgeInsets(top: 0, leading: ToolTray.lane, bottom: 0, trailing: 0)
        case .trailing: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: ToolTray.lane)
        case .top: EdgeInsets(top: session.trayDrop + ToolTray.lane * (Toolbox.shared.shape == nil ? 1 : 2), leading: 0, bottom: 0, trailing: 0)
        case .bottom, nil: EdgeInsets()
        }
    }

    /// What stands at the foot of the pages: the zoom window, and a tray there with its strip of shapes.
    private var foot: CGFloat {
        let hasTray = session.showsToolTray && !inStrip && trayLane == nil
        return session.zoomPanelLift + (hasTray ? ToolTray.lane * (Toolbox.shared.shape == nil ? 1 : 2) + ToolTray.gap : 0)
    }

    /// On an iPhone on its side the column of shapes beside the tray is as tall as the pages, ribbons and all.
    private var shapesReachRibbons: Bool {
        heightClass == .compact && session.showsToolTray && Toolbox.shared.shape != nil && trayLane?.side == side.edge
    }

    /// A shortcut in the tool tray: the same things the Add and More menus do.
    private func use(_ extra: ToolExtra) {
        switch extra {
        case .picture:
            photoBecomesPage = false
            showingPhotoPicker = true
        case .text: session.addText()
        case .sticker: showingStickers = true
        case .link: pickingLink = true
        case .voice: session.toggleVoiceNote()
        case .tape: session.addTape()
        case .ruler: Toolbox.shared.isRulerActive.toggle()
        case .typing:
            Toolbox.shared.typesHandwriting.toggle()
            AccessibilityNotification.Announcement(Toolbox.shared.typesHandwriting
                ? String(localized: "Handwriting to Text on. What you write with a pen is set as text when you pause.")
                : String(localized: "Handwriting to Text off")).post()
        case .zoomWindow: session.setZoomWindow(!session.isZoomWindowOpen)
        case .shapes:
            let toolbox = Toolbox.shared
            toolbox.setShapesOut(toolbox.shape == nil)
            AccessibilityNotification.Announcement(toolbox.shape.map { String(localized: "Shapes: \($0.title). Drag on the page to draw it.") }
                ?? String(localized: "Shapes put away")).post()
        }
    }

    /// The editor's sheets, alerts and observers, kept apart from the layout so each stays quick to type-check.
    private func sheets<Content: View>(_ content: Content) -> some View {
        content
        .sheet(item: $editingNotes) { target in PresenterNotesSheet(document: document, pageID: target.id).presentationCornerRadius(Radius.sheet).appModels() }
        .sheet(item: $readingInk) { target in
            InkTextSheet(ink: target.ink) { text in
                guard let placed = session.canvas?.replaceInkSelection(with: text) else { return }
                session.enter(.writing)
                session.canvas?.select(placed)
                announce(String(localized: "Handwriting replaced with text"))
            }
            .presentationCornerRadius(Radius.sheet)
            .appModels()
        }
        .sheet(isPresented: $pickingBeside) {
            BesidePicker(current: document.id, exclude: Set(window?.tabs.map(\.id) ?? [])) { id in
                guard window?.goesToItsWindow(id) != true else { return }
                window?.beside = OpenNotebook(id: id)
                window?.active = id
            }
            .presentationCornerRadius(Radius.sheet)
            .appModels()
        }
        .sheet(isPresented: $showingRecordingsSheet) {
            recordingList { showingRecordingsSheet = false }
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.surface)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
        }
        .sheet(isPresented: $showingPages) {
            PageNavigator(session: session)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
        }
        .sheet(isPresented: Binding(get: { showingBoardGuide && !showsBoardMenu }, set: { showingBoardGuide = $0 })) {
            WhiteboardGuide(layout: guideLayout).presentationBackground(Color.surface)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
        }
        .sheet(item: $export) { job in ExportSheet(job: job).presentationCornerRadius(Radius.sheet).appModels() }
        .sheet(item: $editingCover) { record in
            CoverEditorView(record: record)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
                .presentationDetents([.large])
                .presentationSizing(.page)
        }
        .fileImporter(isPresented: $importingPDF, allowedContentTypes: [.pdf]) { result in
            insertPDF(result, at: session.currentPage + 1)
        }
        .overlay(alignment: trayLane == .top ? .bottom : .top) {
            if let pdfImport {
                PDFImportStatus(run: pdfImport, edge: trayLane == .top ? .bottom : .top) { self.pdfImport = nil }.id(ObjectIdentifier(pdfImport))
            }
        }
        .photosPicker(isPresented: $showingPhotoPicker, selection: $photoItem, matching: .images)
        .fullScreenCover(isPresented: $scanning) {
            DocumentScanner { images in
                scanning = false
                insertScan(images)
            }
            .ignoresSafeArea()
            .appModels()
        }
        .fullScreenCover(isPresented: $takingPhotos, onDismiss: { session.endPhotos() }) {
            PhotoCamera { data in
                document.perform { await addPhoto(data) }
            } done: {
                takingPhotos = false
            }
            .appModels()
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            let position = session.currentPage + 1
            let asPage = photoBecomesPage
            document.perform { if asPage { await insertPhoto(item, at: position) } else { await addPicture(item) } }
        }
        .sheet(isPresented: $showingStickers) {
            StickerDrawer { sticker in
                session.addItem(.sticker(sticker.rawValue), size: sticker.defaultSize)
                announce(String(localized: "\(sticker.displayName) added to the page"))
            } onPickOwn: { sticker in
                document.perform { await addSticker(sticker) }
            }
            .presentationCornerRadius(Radius.sheet)
            .appModels()
            .presentationDetents([.medium, .large])
            .presentationBackground(Color.surface)
        }
        .sheet(isPresented: $pickingLink) {
            LinkSheet(session: session) { link in
                session.addLink(link)
                refreshNotebookTitles()
                announce(String(localized: "Link added to the page"))
            }
            .presentationCornerRadius(Radius.sheet)
            .appModels()
        }
        .notice("Rename Link", isPresented: $renamingLink, message: Text("Leave it empty to name the link after what it opens.")) {
            TextField("Name", text: $linkLabel)
        } actions: {
            Button("Cancel", role: .cancel) {}
            Button("Save") { session.setLinkLabel(linkLabel) }
        }
        .notice("Delete page \(session.currentPage + 1)?", isPresented: $confirmingDelete, message: Text("You can undo this.")) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Page", role: .destructive) {
                if let page = session.shownPage { session.deletePage(page.id) }
            }
        }
        .notice("Go to Page", isPresented: $goToPage, message: Text("1 to \(document.pages.count)")) {
            // An iPad's number pad is a popover, which would take the first tap on Go.
            TextField("Page", text: $goToText).keyboardType(Device.isPhone ? .numberPad : .numbersAndPunctuation)
        } actions: {
            Button("Cancel", role: .cancel) {}
            Button("Go") { if let number = Int(goToText.trimmingCharacters(in: .whitespaces)), number > 0 { session.go(to: number - 1) } }
        }
        .notice("Name Bookmark", isPresented: Binding(isPresent: $namingBookmark)) {
            TextField("Name", text: $bookmarkName)
        } actions: {
            Button("Cancel", role: .cancel) {}
            Button("Save") { if let namingBookmark { document.setBookmark(bookmarkName, forPage: namingBookmark) } }
        }
        .notice("Rename Notebook", isPresented: $renaming) {
            TextField("Title", text: $titleText)
        } actions: {
            Button("Cancel", role: .cancel) {}
            Button("Save") { document.rename(titleText) }
        }
        .notice("Something went wrong", message: $errorMessage, Bindable(session.recorder).errorMessage)
        .onChange(of: isPresentingModal, initial: true) { _, presenting in session.canvas?.setModalShowing(presenting) }
        .onChange(of: hasSheet) { if hasSheet { window?.sheets.insert(document.id) } else { window?.sheets.remove(document.id) } }
        .onChange(of: isCovered, initial: true) { session.isCovered = isCovered }
        .onChange(of: session.recorder.isRecording) { _, recording in
            announce(recording ? String(localized: "Recording started") : String(localized: "Recording saved"))
        }
        .onChange(of: document.pages.count) { old, new in announcePages(from: old, to: new) }
        .onAppear {
            knownPages = Set(document.pages.map(\.id))
            document.noteCurrentPage(session.currentPage)
            connectSession()
            // A notebook coming back from behind the tab bar still has its undo history.
            session.refreshUndoState()
            refreshNotebookTitles()
            Task { await session.readContents() }
        }
        .onChange(of: window?.active) { if pane != .single, window?.active == document.id { session.canvas?.paneBecameActive() } }
        .onChange(of: session.mode, initial: true) { if pane != .secondary { window?.hidesChrome = session.mode != .writing } }
        .onChange(of: store.indexVersion) { refreshNotebookTitles() }
        .onReceive(Publishers.Merge3(NotificationCenter.default.publisher(for: .NSUndoManagerDidCloseUndoGroup),
                                     NotificationCenter.default.publisher(for: .NSUndoManagerDidUndoChange),
                                     NotificationCenter.default.publisher(for: .NSUndoManagerDidRedoChange))) { _ in session.refreshUndoState() }
        .onDisappear {
            window?.sheets.remove(document.id)
            session.recorder.shutdown()
            disconnectSession()
        }
        .onReceive(NotificationCenter.default.publisher(for: .owlLunaShowPage)) { note in
            guard (note.object as? UUID) == document.id, let page = note.userInfo?["page"] as? UUID, let index = document.index(of: page) else { return }
            session.go(to: index)
        }
    }

    /// Flashcards and the study guide.
    private func studySheets<Content: View>(_ content: Content) -> some View {
        content
        .sheet(isPresented: $showingDeck) {
            DeckSheet(session: session).presentationCornerRadius(Radius.sheet).appModels().presentationBackground(Color.surface)
        }
        .sheet(item: $cardDraft) { draft in
            CardComposer(notebook: document.id, draft: draft) { _ in announce(String(localized: "Flashcard saved")) }
                .presentationCornerRadius(Radius.sheet)
                .appModels()
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.surface)
        }
        .sheet(item: $studyGuide) { request in
            StudyGuideSheet(session: session, request: request)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
                .presentationDetents([.large])
                .presentationBackground(Color.surface)
        }
        .sheet(item: $tagging) { target in
            EditorTagSheet(document: document, target: target)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.surface)
        }
    }

    private func makeCardFromInk() {
        document.perform {
            guard let clipping = await session.inkClipping() else { return }
            cardDraft = CardDraft(pageID: clipping.pageID, answer: clipping.image, answerText: clipping.text)
        }
    }

    private func makeCard(from tape: PageItem) {
        guard let page = document.pages.first(where: { $0.id == session.selection?.pageID }) else { return }
        document.perform {
            do {
                try await session.makeCard(from: tape, on: page, in: flashcards)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                announce(String(localized: "Flashcard made from the tape"))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Something keeps the keys from the pages: this notebook's lock, or a sheet or a card of either notebook.
    private var isPresentingModal: Bool { isCovered || hasSheet || isBehindSheet }
    private var isBehindSheet: Bool { window?.isBehindSheet(document.id) ?? false }

    private var hasSheet: Bool {
        showingPages || showingBoardGuide || showingRecordings || showingRecordingsSheet || pickingBeside || export != nil || importingPDF || showingPhotoPicker || renaming || goToPage || paperMode != nil
            || editingCover != nil || namingBookmark != nil || showingStickers || pickingLink || renamingLink || noteBusy || editingNotes != nil || readingInk != nil
            || scanning || takingPhotos || showingDeck || cardDraft != nil || studyGuide != nil || (pane != .secondary && window?.pickingTab == true) || tagging != nil
            || confirmingDelete || hasError || pdfImport?.isAsking == true
    }

    private var hasError: Bool { errorMessage != nil || session.recorder.errorMessage != nil }

    private func enter(_ mode: EditorMode) {
        guard !isPresentingModal else { return }
        if mode == .presenting {
            presentingSince = .now
            presenterPanel = nil
        }
        withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { session.enter(mode) }
        if mode == .finding { findText = "" }
        announce(mode.announcement)
    }

    fileprivate func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }

    private func announcePages(from old: Int, to new: Int) {
        let ids = document.pages.map(\.id), total = document.pageCountText
        if new == old + 1, let added = ids.firstIndex(where: { !knownPages.contains($0) }) {
            announce(String(localized: "Page \(added + 1) added. \(total)"))
        } else if new > old {
            announce(String(localized: "\(new - old) pages added. \(total)"))
        } else if new == old - 1 {
            announce(String(localized: "Page deleted. \(total)"))
        } else if new < old {
            announce(String(localized: "\(old - new) pages deleted. \(total)"))
        }
        knownPages = Set(ids)
    }

    // MARK: Chrome

    /// Each menu is a value of several kilobytes and the bar is built deep in the stack, so they go in behind `AnyView`.
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if MacTitlebar.barsRise { TrafficLightsBarItem() }
        ToolbarItem(placement: .topBarLeading) {
            Button(action: leave) {
                if pane == .secondary { Label("Close", systemImage: "xmark") } else { Label("Library", systemImage: "chevron.backward") }
            }
            .buttonStyle(.plateIcon)
            .accessibilityIdentifier(pane == .secondary ? "editor.close.pane" : "editor.back")
            .background { AnyView(barRuler) }
        }
        .boardBackground()
        if showsLeaveBoard {
            ToolbarItem(placement: .topBarLeading) {
                if namesLeaveBoard { leaveBoardInWords } else { leaveBoardButton.buttonStyle(.plateIcon) }
            }
            .boardBackground()
        }
        ToolbarItem(placement: .principal) { AnyView(heading(onPlate: false)) }
        if isBarNarrow {
            ToolbarItem(placement: .topBarTrailing) {
                BarGroup {
                    undoButtons(redo: showsRedo)
                    AnyView(addMenu)
                    if session.recorder.isRecording { recordButton }
                    AnyView(moreMenu)
                }
                // In panes this small larger icons would leave the title less than its chip.
                .dynamicTypeSize(...(paneWidth < 350 ? .large : barTextLimit))
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.buttons = $0 }
            }
            .boardBackground()
        } else {
            if showsBoardMenu {
                ToolbarItem(placement: .topBarTrailing) {
                    BarGroup { AnyView(boardMenu) }
                }
                .boardBackground()
            }
            ToolbarItem(placement: .topBarTrailing) {
                BarGroup { undoButtons() }
            }
            .boardBackground()
            ToolbarItem(placement: .topBarTrailing) {
                BarGroup {
                    AnyView(addMenu)
                    if PhotoCamera.isAvailable { cameraButton }
                    recordButton
                    recordingsButton
                    toolsButton
                    AnyView(exportMenu)
                    AnyView(moreMenu)
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.buttons = $0 }
            }
            .boardBackground()
        }
    }

    /// The wide set and Back to Pages in words, out of sight. The bar chooses by them, and measured in the bar they are known only while they show.
    private var barRuler: some View {
        func group(_ symbols: [String]) -> some View {
            BarGroup { ForEach(symbols, id: \.self) { symbol in Button {} label: { Image(systemName: symbol) } } }
        }
        return ZStack {
            HStack(spacing: Space.x4) {
                group(["arrow.uturn.backward", "arrow.uturn.forward"])
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.undo = $0 }
                group(["plus"] + (PhotoCamera.isAvailable ? ["camera"] : []) + ["mic", "waveform", "pencil.tip.crop.circle", "square.and.arrow.up", "ellipsis.circle"])
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.wide = $0 }
            leaveBoardInWords.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.leaveBoard = $0 }
            Color.clear.frame(width: 0, height: 0).clearsTrafficLights()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.macLights = $0 }
        }
        .fixedSize()
        .hidden()
        .background { TitleKeeper(bar: bar, room: titleRoom) }
    }

    @ViewBuilder
    private func undoButtons(beside: Bool = false, redo: Bool = true) -> some View {
        Button { document.undoManager.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            .keyboardShortcut(session.isEditingText ? nil : shortcut("z"))
            .disabled(!session.canUndoFromBar)
            .undoHold(session, beside: beside)
            .accessibilityIdentifier("editor.undo")
        if redo {
            redoButton
                .undoHold(session, beside: beside)
                .accessibilityIdentifier("editor.redo")
        }
    }

    private var redoButton: some View {
        Button { document.undoManager.redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
            .keyboardShortcut(session.isEditingText ? nil : shortcut("z", [.command, .shift]))
            .disabled(!session.canRedoFromBar)
    }

    private func leave() {
        session.canvas?.select(nil)
        session.recorder.shutdown()
        if window?.linkReturn?.destination == document.id { window?.linkReturn = nil }
        if pane != .secondary { window?.closing = .library }
        close()
    }

    /// The bar's buttons and the tools, one above another down the vertical bar, or side by side along the top band.
    private func stripBar(_ axis: Axis) -> some View {
        let down = axis == .vertical
        let rule = Rectangle().fill(Color.hairline)
            .frame(width: down ? 24 : 1, height: down ? 1 : 24)
            .padding(down ? .vertical : .horizontal, Space.x1)
        return (down ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))) {
            Button(action: leave) { Label("Library", systemImage: "chevron.backward") }
                .buttonStyle(.plateIcon)
                .accessibilityIdentifier("editor.back")
                .padding(down ? .bottom : .trailing, Space.x1)
            undoButtons(beside: down).buttonStyle(TrayIconStyle())
            if session.showsTools, !document.isReadOnly {
                rule
                ToolTray(session: session, room: 0, vertical: down, inBand: !down, use: use)
                if !down { ToolsCard(session: session, use: use) }
            }
            rule
            AnyView(addMenu).buttonStyle(TrayIconStyle())
            if session.recorder.isRecording { RecordButton(recorder: session.recorder, isCompact: true) }
            AnyView(moreMenu).buttonStyle(TrayIconStyle())
        }
        .labelStyle(.iconOnly)
        .environment(\.panelsOpenBeside, down)
        .shapeStripBeside(session: session, rail: down ? railBar : nil, band: down ? nil : bandBar,
                          clearing: down ? (showsPagesColumn && side == railBar?.edge ? PagesColumn.width : 0) : Space.x2 + Self.headHeight)
        .dynamicTypeSize(...barTextLimit)
    }

    /// The running head's plates are this tall.
    private static let headHeight: CGFloat = 36

    /// The title and the page, set in the top margin over the page as a running head.
    private var runningHead: some View {
        let page = min(session.currentPage + 1, document.pages.count), count = document.pages.count
        return HStack(spacing: Space.x2) {
            AnyView(heading(onPlate: true))
                .frame(height: Self.headHeight)
                .plate(in: RoundedRectangle.plate, fill: Color.surface)
            Spacer(minLength: Space.x2)
            Button { showingPages = true } label: {
                Text("\(page) of \(count)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(cloth.onCloth)
                    .padding(.horizontal, Space.x3)
                    .frame(height: Self.headHeight)
                    .background { RoundedRectangle.plate.fill(cloth.color) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Page \(session.currentPage + 1) of \(document.pages.count)"))
            .accessibilityHint(Text("Opens the page navigator. Touch and hold to go to a page."))
            .accessibilityAction(named: Text("Go to page")) { goToText = ""; goToPage = true }
            .accessibilityIdentifier("editor.ribbon")
            .background { HoldProbe(draggable: false) { _ in goToText = ""; goToPage = true } }
        }
        .dynamicTypeSize(...barTextLimit)
        .padding(.horizontal, Space.x3)
        .padding(.top, Space.x2)
    }

    /// The title and the zoom after it, which is measured even where there is no room for it.
    private func heading(onPlate: Bool) -> some View {
        let zoom = ZoomControl(session: session, plate: onPlate ? Self.headHeight : BarMetrics.height, textSize: dynamicTypeSize)
            .fixedSize()
            .dynamicTypeSize(...barTextLimit)
            .padding(.leading, onPlate ? 0 : Space.x3)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { bar.zoom = $0 }
        return HStack(spacing: 0) {
            titleMenu
                .environment(\.panelAnchorHeight, onPlate ? Self.headHeight : 44)
                .padding(.horizontal, onPlate ? Space.x2 : 0)
            ZoomPlace(bar: bar, room: titleRoom) {
                zoom
            } elsewhere: {
                zoom.frame(width: 0, height: 0).clipped().hidden()
            }
        }
        .background { if !onPlate { TitleFitter() } }
    }

    /// The bar lets a long title run under the buttons, so the title is given what they leave. Only the title and the zoom
    /// read the buttons' widths, so measuring them doesn't redraw the editor.
    private var titleRoom: (BarWidths, CGFloat) -> CGFloat? {
        let paneWidth = paneWidth, barPane = barPane, inStrip = inStrip, column = showsPagesColumn ? PagesColumn.width : 0
        let isNarrow = isBarNarrow, boardMenu = showsBoardMenu
        let leading = showsLeaveBoard ? (namesLeaveBoard ? bar.leaveBoard : 44) + Space.x2 : 0
        return { bar, lights in
            if inStrip { return max(paneWidth - column - 150, 44) }
            let buttons = isNarrow ? bar.buttons : max(bar.wide, bar.undo + bar.buttons + Space.x4) + (boardMenu ? Self.boardMenuWidth : 0)
            return BarRoom.title(pane: barPane, trailing: buttons, leading: leading, lights: max(lights, bar.lights))
        }
    }

    private var toolsButton: some View {
        Button { session.toggleTools() } label: {
            Label(session.showsTools ? "Hide Tools" : "Show Tools",
                  systemImage: session.showsTools ? "pencil.tip.crop.circle.fill" : "pencil.tip.crop.circle")
        }
        .disabled(document.isReadOnly)
    }

    private var titleMenu: some View {
        OwlLunaMenu(Text(document.title)) {
            Button { titleText = document.title; renaming = true } label: { Label("Rename…", systemImage: "pencil") }
                .disabled(document.isReadOnly)
            if !document.isReadOnly {
                Button { editingCover = store.record(document.id) } label: { Label("Change Cover…", systemImage: "book.closed") }
                let locked = document.manifest.library.isLocked
                Button { toggleLock() } label: { Label(locked ? "Remove Lock…" : "Lock…", systemImage: locked ? "lock.open" : "lock") }
                Button { tagging = .notebook } label: { Label("Tags…", systemImage: "tag") }
                MoveToShelfMenu(current: document.manifest.library.folderID, move: moveToShelf)
            }
            if let window, pane != .secondary {
                MenuBreak()
                Button { window.pickingTab = true } label: { Label("Open Another Notebook in a Tab…", systemImage: "plus.rectangle.on.rectangle") }
                    .disabled(window.tabs.count >= EditorWindow.tabLimit)
                if pane == .single, !isNarrow, sizeClass != .compact, !Device.isPhone {
                    Button { pickingBeside = true } label: { Label("Open Another Notebook Beside…", systemImage: "rectangle.split.2x1") }
                        .disabled(window.beside != nil)
                } else if pane == .primary, let beside = window.beside {
                    Button { NotificationCenter.default.post(name: .owlLunaCloseEditor, object: beside.id) } label: {
                        Label("Close the Other Notebook", systemImage: "rectangle")
                    }
                }
            }
        } label: {
            TitleRoom(bar: bar, room: titleRoom) {
                HStack(spacing: Space.x2) {
                    SpineChip(cloth: cloth)
                    Text(document.title).font(.headline).foregroundStyle(Color.ink).lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Color.textSecondary)
                }
            }
        }
        .accessibilityLabel(Text("\(document.title), notebook options"))
        .accessibilityIdentifier("editor.title")
    }

    /// In the bar where there is room for it, and a row of More where there isn't.
    private var exportMenu: some View {
        OwlLunaMenu { exportRows } label: { Label("Export", systemImage: "square.and.arrow.up") }
            .accessibilityIdentifier("editor.export")
    }

    /// What can be exported: the page on show, then the whole notebook.
    @ViewBuilder
    private var exportRows: some View {
        let here = session.shownPage == nil ? nil : session.currentPage
        if let page = session.shownPage {
            Section {
                exportRow("PDF…", "doc", spoken: "This Page as a PDF…") {
                    export = ExportJob(document: document, choosing: true, current: here, thisPage: true)
                }
                exportRow("Image…", "photo", spoken: "This Page as an Image…") {
                    export = ExportJob(document: document, format: .images, pages: session.shownPage.map { [$0] })
                }
                exportRow("SVG…", "scribble", spoken: "This Page as an SVG…") {
                    export = ExportJob(document: document, format: .svg, choosing: true, current: here, thisPage: true)
                }
                exportRow("Time-lapse Video…", "film", spoken: "This Page as a Time-lapse Video…") {
                    export = ExportJob(document: document, format: .timelapse, pages: session.shownPage.map { [$0] })
                }
                .disabled(document.loadedInk(page.id)?.strokes.isEmpty ?? (page.inkHash == nil))
            } header: {
                Text("This Page")
            }
        }
        Section {
            exportRow("PDF…", "doc.richtext", spoken: "Notebook as a PDF…") { export = ExportJob(document: document, choosing: true, current: here) }
            exportRow("Images…", "photo.on.rectangle", spoken: "Every Page as an Image…") {
                export = ExportJob(document: document, format: .images, choosing: true, current: here)
            }
            exportRow("SVG…", "scribble.variable", spoken: "Every Page as an SVG…") {
                export = ExportJob(document: document, format: .svg, choosing: true, current: here)
            }
            exportRow("Text…", "doc.plaintext", spoken: "Notebook as Text…") {
                export = ExportJob(document: document, format: .text, choosing: true, current: here)
            }
            exportRow("OwlLuna Notebook…", "book.closed", spoken: "Notebook as an OwlLuna File…") {
                let id = document.id, store = store
                export = ExportJob(notebooks: 1) { try await store.makeNotebookFile(of: [id], progress: $0) }
            }
            .accessibilityIdentifier("editor.export.notebook")
        } header: {
            Text("Whole Notebook")
        }
    }

    /// A row named in short under a band that says the rest: read out in full, and answering to either name.
    private func exportRow(_ shown: LocalizedStringKey, _ symbol: String, spoken: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button {
            // With the words typed so far.
            session.canvas?.finishTyping()
            action()
        } label: { Label(shown, systemImage: symbol) }
            .accessibilityLabel(Text(spoken))
            .accessibilityInputLabels([Text(shown), Text(spoken)])
    }

    private var cameraButton: some View {
        Button(action: startPhotos) { Label("Take Photos", systemImage: "camera") }
            .disabled(document.isReadOnly)
            .accessibilityIdentifier("editor.camera")
    }

    private var recordingsButton: some View {
        Button { showingRecordings = true } label: { Label("Recordings", systemImage: "waveform") }
            .panel("Recordings", isPresented: $showingRecordings, adapts: true) {
                recordingList { showingRecordings = false }
                    .frame(minWidth: 460, idealWidth: 460, minHeight: 440, idealHeight: 520)
            }
    }

    private func recordingList(dismiss: @escaping () -> Void) -> some View {
        RecordingList(recorder: session.recorder) { recording, time in
            dismiss()
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                if await session.beginReplay(recording, at: time) { announce(EditorMode.replaying.announcement) }
            }
        }
    }

    private func toggleBookmark() {
        guard let page = session.shownPage, !document.isReadOnly else { return }
        document.setBookmark(page.bookmark == nil ? "" : nil, forPage: page.id)
        announce(page.bookmark == nil ? String(localized: "Page bookmarked") : String(localized: "Bookmark removed"))
    }

    /// The page's own ribbon keeps to the edge.
    private var ribbons: some View {
        HStack(alignment: .top, spacing: Space.x1) {
            if side == .trailing { AnyView(bookmarkRibbon) }
            ribbon
            if side == .leading { AnyView(bookmarkRibbon) }
        }
        .padding(Edge.Set(side.edge), Space.x8)
    }

    /// A slim ribbon beside the page number: mustard once the page is bookmarked.
    private var bookmarkRibbon: some View {
        let page = session.shownPage, marked = page?.bookmark != nil
        return Button(action: toggleBookmark) {
            Image(systemName: marked ? "bookmark.fill" : "bookmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(marked ? Color.onMustard : Color.textSecondary)
                .dynamicTypeSize(...barTextLimit)
                .frame(width: 28)
                .padding(.top, Space.x2)
                .padding(.bottom, Space.x2 + 28 * RibbonShape.notch)
                .background { marked ? Color.mustard : Color.surface }
                .clipShape(RibbonShape())
                .overlay { if !marked { RibbonShape().stroke(Color.hairline, lineWidth: 1) } }
                .shadow(color: .black.opacity(marked ? 0.15 : 0.06), radius: 1, y: 1)
                .frame(width: 44, height: 44, alignment: .top)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(document.isReadOnly)
        .heldMenu(Text("Bookmark"), when: page != nil && marked && !document.isReadOnly) {
            if let page, marked, !document.isReadOnly {
                Button { bookmarkName = page.bookmark ?? ""; namingBookmark = page.id } label: { Label("Name Bookmark…", systemImage: "pencil") }
                Button(role: .destructive) { document.setBookmark(nil, forPage: page.id) } label: { Label("Remove Bookmark", systemImage: "bookmark.slash") }
            }
        }
        .animation(Motion.adaptive(Motion.ribbon, reduceMotion: reduceMotion), value: marked)
        .accessibilityLabel(Text(marked ? "Remove Bookmark" : "Bookmark Page"))
        .accessibilityValue(Text(marked ? (page?.bookmarkTitle(number: session.currentPage + 1) ?? "") : ""))
        .accessibilityIdentifier("editor.bookmark")
    }

    private var ribbon: some View {
        let page = min(session.currentPage + 1, document.pages.count), count = document.pages.count
        return Button { showingPages = true } label: {
            RibbonLayout {
                VStack(spacing: 0) {
                    // Formatted here: a Text given a format style resolves it through an attributed string, slow on the first open.
                    Text(page.formatted(.number.locale(locale)))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(page)))
                    Text("of \(count)")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(count)))
                }
                .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: page)
                .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: count)
                .foregroundStyle(cloth.onCloth)
                .padding(.horizontal, Space.x2)
            }
            .background { cloth.color }
            .clipShape(RibbonShape())
            .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Page \(session.currentPage + 1) of \(document.pages.count)"))
        .accessibilityHint(Text("Opens the page navigator. Touch and hold to go to a page."))
        .accessibilityAction(named: Text("Go to page")) { goToText = ""; goToPage = true }
        .accessibilityIdentifier("editor.ribbon")
        .background { HoldProbe(draggable: false) { _ in goToText = ""; goToPage = true } }
    }

    private var focusExit: some View {
        Button { enter(.writing) } label: { Label("Exit Focus Mode", systemImage: "arrow.down.right.and.arrow.up.left") }
            .buttonStyle(.plateIcon(lifted: true))
            .padding(Edge.Set(side.edge), Space.x8)
            .padding(.top, Space.x2)
            .accessibilityIdentifier("editor.focus.exit")
    }

    /// Shown while something on the page is selected. A text box and a link add their own controls in front.
    private var arrangeBar: some View {
        // Tape and a voice note have a button more than the rest, so the text size has two steps down.
        let sizes: [DynamicTypeSize] = barIsTight ? [.accessibility5, .xLarge, .large] : [.accessibility5]
        return atTop("Arrange", "editor.arrange.bar", forms: 0...sizes.count - 1) { form, live in
            AnyView(arrangeButtons(live: live).floatingBar().dynamicTypeSize(...sizes[form]))
        }
    }

    /// A bar over the page, in the first of its `forms` that fits. Unseen copies tell which, so that it stays one bar, and what is open on it stays open.
    /// It stands in the middle of what a tray at a side leaves. With no room there it leans over the tray's lane, as far as it needs to.
    private func atTop(_ title: LocalizedStringKey, _ identifier: String, forms: ClosedRange<Int>, bar: @escaping (_ form: Int, _ live: Bool) -> AnyView) -> some View {
        let over = max(barSize.width - barRoom, 0) / 2
        return bar(min(max(barForm, forms.lowerBound), forms.upperBound), true)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { barSize = $0 }
            .background {
                if forms.count > 1 {
                    ViewThatFits(in: .horizontal) {
                        ForEach(forms, id: \.self) { bar($0, false).preference(key: BarForm.self, value: $0) }
                    }
                    .frame(width: barRoom)
                    .hidden()
                    .disabled(true)
                    .accessibilityHidden(true)
                }
            }
            .onPreferenceChange(BarForm.self) { barForm = $0 ?? 0 }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(title))
            .accessibilityIdentifier(identifier)
            .frame(width: barRoom)
            .offset(x: min(over, lane.trailing / 2) - min(over, lane.leading / 2))
            .padding(.top, Space.x2)
            .transition(.move(edge: .top).combined(with: .opacity))
    }

    private func arrangeButtons(live: Bool) -> some View {
        let item = session.selectedItem
        return HStack(spacing: 0) {
            if let box = item?.text {
                arrangeButton("Edit Text", "keyboard") { session.canvas?.editText() }
                    .disabled(session.isEditingText)
                    .accessibilityIdentifier("editor.arrange.edit")
                AnyView(TextStyleControls(session: session, box: box, roomy: textBarIsRoomy,
                                          shortcuts: live && isActivePane && !isPresentingModal))
            }
            if let link = item?.link {
                arrangeButton("Open Link", "arrow.turn.down.right") {
                    if let page = session.selection?.pageID { session.follow(link, from: page) }
                }
                .disabled(link.target.map { document.index(of: $0) == nil } ?? false)
                .accessibilityIdentifier("editor.arrange.open")
                arrangeButton("Rename Link", "pencil") { linkLabel = link.label; renamingLink = true }
            }
            if item?.assetFile != nil {
                arrangeButton("Crop", "crop") { session.canvas?.beginCrop() }
                    .accessibilityIdentifier("editor.arrange.crop")
            }
            if let item, let note = item.voice {
                AnyView(VoiceNoteControls(session: session, item: item, note: note, isBusy: live ? $noteBusy : .constant(false)))
                arrangeButton("Duplicate", "plus.square.on.square") { session.duplicateSelection() }
            } else if let tape = item?.tape, let id = item?.id {
                let lifted = session.liftedTapes.contains(id)
                arrangeButton(lifted ? "Put Tape Back" : "Lift Tape", lifted ? "eye.slash" : "eye") { session.toggleTape(id) }
                    .accessibilityIdentifier("editor.arrange.lift")
                tapeColorMenu(tape)
                if let item, flashcards.canChange(document.id) {
                    let made = flashcards.card(for: id, in: document.id) != nil
                    arrangeButton(made ? "Flashcard Made" : "Make Flashcard", "rectangle.on.rectangle.angled") { makeCard(from: item) }
                        .symbolVariant(made ? .fill : .none)
                        .disabled(made)
                        .accessibilityIdentifier("editor.arrange.card")
                }
                arrangeButton("Duplicate", "plus.square.on.square") { session.duplicateSelection() }
            } else if isCompact, item?.text != nil || item?.link != nil || item?.assetFile != nil {
                OwlLunaMenu {
                    Button { session.duplicateSelection() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Button { session.moveSelection(forward: true) } label: { Label("Bring Forward", systemImage: "square.2.layers.3d.top.filled") }
                    Button { session.moveSelection(forward: false) } label: { Label("Send Backward", systemImage: "square.2.layers.3d.bottom.filled") }
                } label: {
                    Label("More", systemImage: "ellipsis")
                }
            } else {
                arrangeButton("Duplicate", "plus.square.on.square") { session.duplicateSelection() }
                arrangeButton("Bring Forward", "square.2.layers.3d.top.filled") { session.moveSelection(forward: true) }
                arrangeButton("Send Backward", "square.2.layers.3d.bottom.filled") { session.moveSelection(forward: false) }
            }
            arrangeButton("Delete", "trash", role: .destructive) { session.deleteSelection() }
            barRule
            barDone { session.canvas?.select(nil) }
                .accessibilityIdentifier("editor.arrange.done")
        }
    }

    /// While a picture is being cropped: back to the whole of it, or leave with the crop kept or as it was.
    private var cropBar: some View {
        atTop("Crop", "editor.crop.bar", forms: (isCompact || dynamicTypeSize.isAccessibilitySize ? 1 : 0)...1) { form, _ in AnyView(cropButtons(says: form == 0)) }
    }

    private func cropButtons(says: Bool) -> some View {
        HStack(spacing: 0) {
            if says { barWords(Text("Drag an edge or corner")) }
            arrangeButton("Reset Crop", "arrow.counterclockwise") { session.canvas?.resetCrop() }
                .disabled(session.crop.map(PageItem.isWhole) ?? true)
                .accessibilityIdentifier("editor.crop.reset")
            barRule
            Button("Cancel") { session.canvas?.endCrop(keeping: false) }
                .buttonStyle(.owlLuna(.secondary, compact: true))
                .modifier(BarLimit(active: barIsTight))
                .fixedSize()
                .accessibilityIdentifier("editor.crop.cancel")
            barDone { session.canvas?.endCrop(keeping: true) }
                .accessibilityIdentifier("editor.crop.done")
        }
        .floatingBar()
    }

    private func tapeColorMenu(_ current: TapeColor) -> some View {
        OwlLunaMenu {
            OwlLunaPicker(selection: Binding(get: { current }, set: { session.setTapeColor($0) })) {
                ForEach(TapeColor.allCases) { Text($0.displayName).tag($0) }
            }
        } label: {
            Label("Tape Colour", systemImage: "paintpalette")
        }
        .accessibilityValue(Text(current.displayName))
        .accessibilityIdentifier("editor.arrange.tape")
    }

    /// While ink is being selected, or the tray's lasso has caught some: what to do, then what can be done with it.
    private var inkBar: some View {
        let count = session.inkSelectionCount
        // With ink caught, the buttons need the room in a narrow pane and at the largest text sizes.
        let says = count == 0 || !(isCompact || dynamicTypeSize.isAccessibilitySize)
        return atTop("Select Ink", "editor.ink.bar", forms: (says ? 0 : 1)...(count > 0 && session.canKeepHeldLoop ? 2 : 1)) { AnyView(inkButtons($0, live: $1)) }
            // What the card on the caught ink holds, for those who can't tap the ink itself.
            .accessibilityActions {
                if count > 0 {
                    if !document.isReadOnly { Button("Colour and Width") { session.canvas?.showInkMenu() } }
                    Button("Cut") { session.canvas?.cutInkSelection() }
                    Button("Copy") { session.canvas?.copyInkSelection() }
                    Button("Duplicate") { session.canvas?.duplicateInkSelection() }
                    Button("Delete") { session.canvas?.deleteInkSelection() }
                }
            }
    }

    /// Without the room for it all, what to do takes up to three lines or the count of strokes goes, and then Keep Circle is a circle.
    private func inkButtons(_ form: Int, live: Bool) -> some View {
        let count = session.inkSelectionCount, lines = form == 0 ? 1 : count == 0 ? 3 : 0
        return HStack(spacing: 0) {
            if lines > 0 {
                barWords(Text(count == 0 ? String(localized: "Draw round ink on any page")
                                         : String(localized: "\(count) strokes. Drag to move, tap for more.")), lines: lines)
                    .accessibilityIdentifier("editor.ink.status")
            }
            if count > 0, session.canKeepHeldLoop {
                if form < 2 {
                    Button("Keep Circle") { session.canvas?.keepHeldLoop() }
                        .buttonStyle(.owlLuna(.secondary, compact: true))
                        .fixedSize()
                        .padding(.trailing, Space.x1)
                        .accessibilityIdentifier("editor.ink.keep")
                } else {
                    arrangeButton("Keep Circle", "circle") { session.canvas?.keepHeldLoop() }
                        .accessibilityIdentifier("editor.ink.keep")
                }
            }
            if count > 0 {
                arrangeButton("Turn into Text", "text.viewfinder") {
                    if let ink = session.canvas?.selectedInk(), !ink.isEmpty { readingInk = InkToRead(ink: ink) }
                }
                .accessibilityIdentifier("editor.ink.text")
                if flashcards.canChange(document.id) {
                    arrangeButton("Make Flashcard", "rectangle.on.rectangle.angled", action: makeCardFromInk)
                        .accessibilityIdentifier("editor.ink.card")
                }
            }
            let undo = arrangeButton("Undo", "arrow.uturn.backward") { document.undoManager.undo() }.disabled(!session.canUndo)
            if live { undo.undoHold(session).accessibilityIdentifier("editor.ink.undo") } else { undo }
            barRule
            barDone { if session.mode == .selecting { enter(.writing) } else { session.canvas?.clearInkSelection() } }
                .accessibilityIdentifier("editor.ink.done")
        }
        .floatingBar(gives: lines > 1)
    }

    /// While the notebook is being searched: what to look for, how many times it was found, and the way from one to the next.
    private var findBar: some View {
        let finder = session.finder, count = finder.matches.count, place = session.findPlace
        let asked = !finder.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let status = count > 0 ? String(localized: "\((finder.position ?? 0) + 1) of \(count)")
                               : asked && !finder.isSearching ? String(localized: "No matches") : ""
        return FindBarLayout {
            OwlLunaSearchField(prompt: "Find in Notebook", text: $findText, handlesEscape: false, capsTextSize: false, identifier: "editor.find.field",
                              focus: $findFocused) {
                if place != .bar, !session.showsFindSteps { FindWords(answer: finder.answer, isLooking: finder.isLooking, tint: .textSecondary).fixedSize().allowsHitTesting(false) }
            }
            .fontWeight(.regular)
            .onSubmit {
                finder.step(1)
                findFocused = true
            }
            .onChange(of: findText) { _, text in finder.search(text) }
            .frame(idealWidth: isCompact || dynamicTypeSize.isAccessibilitySize ? min(compactFindWidth, 240) : min(findWidth, 340), maxWidth: .infinity)
            .padding(.vertical, 2)
            HStack(spacing: 0) {
                if place == .bar {
                    if finder.isLooking {
                        ProgressView().controlSize(.small).padding(.horizontal, Space.x2)
                    } else if !status.isEmpty {
                        findAnswer(status).accessibilityIdentifier("editor.find.status")
                    }
                    arrangeButton("Previous Match", "chevron.up") { finder.step(-1) }
                        .disabled(count == 0)
                        .accessibilityIdentifier("editor.find.previous")
                    arrangeButton("Next Match", "chevron.down") { finder.step(1) }
                        .disabled(count == 0)
                        .accessibilityIdentifier("editor.find.next")
                    barRule
                }
            }
            barDone { enter(.writing) }
                .accessibilityIdentifier("editor.find.done")
            // What the layout measures to tell how much the bar has room for, and what it tells.
            HStack(spacing: 0) {
                ZStack {
                    findAnswer(String(localized: "No matches"))
                    findAnswer(String(localized: "\(count) of \(count)"))
                }
                arrangeButton("Previous Match", "chevron.up") {}
                arrangeButton("Next Match", "chevron.down") {}
                barRule
            }
            .hidden()
            Text("No matches").font(.subheadline).padding(.leading, Space.x2).hidden()
            Color.clear.onGeometryChange(for: Int.self) { Int($0.size.width.rounded()) } action: { session.findPlace = FindBarLayout.Place(rawValue: $0) ?? .bar }
        }
        // As `floatingBar`, but told how wide it may be.
        .fontWeight(.semibold)
        .buttonStyle(.barIcon)
        .padding(EdgeInsets(top: 2, leading: Space.x1, bottom: 2, trailing: Space.x2))
        .board(in: RoundedRectangle.bar)
        .onGeometryChange(for: CGFloat.self) { max($0.size.height - FindBarLayout.row, 0) } action: { if session.findBarDrop != $0 { session.findBarDrop = $0 } }
        .padding(.top, Space.x2)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Find in Notebook"))
        .accessibilityIdentifier("editor.find.bar")
        .padding(.horizontal, Space.x2)
        .onAppear { findFocused = true }
        .onDisappear { if session.mode != .finding { (session.findBarDrop, session.findStepsHeight) = (0, 0) } }
    }

    /// How many times it was found, or that it wasn't.
    private func findAnswer(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(Color.ink)
            .lineLimit(1)
            .padding(.horizontal, Space.x2)
    }

    /// While a PDF page's text is being selected: what to do, then what can be done with the words that are selected.
    private var textBar: some View {
        let says = session.selectedText == nil && !(isCompact || dynamicTypeSize.isAccessibilitySize)
        return atTop("Select Text", "editor.text.bar", forms: (says ? 0 : 1)...1) { form, _ in AnyView(textButtons(says: form == 0)) }
    }

    private func textButtons(says: Bool) -> some View {
        let text = session.selectedText
        return HStack(spacing: 0) {
            if says { barWords(Text("Drag across the words of a PDF page")).accessibilityIdentifier("editor.text.status") }
            arrangeButton("Select All on This Page", "text.justify.leading") { session.canvas?.selectAllText() }
                .accessibilityIdentifier("editor.text.all")
            if let text {
                arrangeButton("Copy", "doc.on.doc") {
                    UIPasteboard.general.string = text
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    announce(String(localized: "Copied"))
                }
                .accessibilityValue(Text("\(text.split(whereSeparator: \.isWhitespace).count) words"))
                .accessibilityIdentifier("editor.text.copy")
                if !document.isReadOnly {
                    arrangeButton("Highlight", "highlighter") { session.canvas?.highlightSelectedText(highlightColor) }
                        .accessibilityValue(Text(highlightColor.displayName))
                        .accessibilityIdentifier("editor.text.highlight")
                    OwlLunaMenu {
                        OwlLunaPicker(selection: Binding(get: { highlightColor }, set: { highlightColor = $0; HighlightColor.last = $0 })) {
                            ForEach(HighlightColor.allCases) { Text($0.displayName).tag($0) }
                        }
                    } label: {
                        Label {
                            Text("Highlight Colour")
                        } icon: {
                            Circle()
                                .fill(Color(uiColor: highlightColor.uiColor))
                                .frame(width: 18, height: 18)
                                .overlay { Circle().strokeBorder(Color.ink.opacity(0.35)) }
                        }
                    }
                    .accessibilityValue(Text(highlightColor.displayName))
                    .accessibilityIdentifier("editor.text.colour")
                }
            }
            barRule
            barDone { enter(.writing) }
                .accessibilityIdentifier("editor.text.done")
        }
        .floatingBar()
    }

    /// After a link was followed: the way back to the page it was on, or to the notebook it was in.
    @ViewBuilder
    private var returnBar: some View {
        if let index = session.linkReturn.flatMap(document.index(of:)) {
            returnBar(String(localized: "Back to Page \(index + 1)"), back: { session.goBack() }, dismiss: { session.dismissLinkReturn() })
        } else if let origin = window?.linkReturn, origin.destination == document.id, session.mode == .writing {
            returnBar(String(localized: "Back to \(origin.title)"), back: {
                window?.linkReturn = nil
                window?.openNotebook?(origin.origin, origin.page)
            }, dismiss: { window?.linkReturn = nil })
        }
    }

    private func returnBar(_ title: String, back: @escaping () -> Void, dismiss: @escaping () -> Void) -> some View {
        let corner = session.mode == .focus || session.mode == .writing && !inStrip ? cornerSize : .zero
        let bar = HStack(spacing: 0) {
            Button(action: back) {
                HStack(spacing: Space.x2) {
                    Image(systemName: "arrow.uturn.backward").accessibilityHidden(true)
                    Text(title)
                }
                .font(.subheadline.weight(.semibold))
                .imageScale(.medium)
                .padding(.horizontal, Space.x1)
            }
            .accessibilityIdentifier("editor.link.back")
            barRule
            Button(action: dismiss) { Label("Dismiss", systemImage: "xmark").imageScale(.medium) }
        }
        .frame(maxWidth: max(min(420, roomAcross - Space.x6), 0))
        .floatingBar(leading: Space.x1, trailing: Space.x1)
        // In the middle, or else clear of what stands in the corner: beside it, or under it.
        return ViewThatFits(in: .horizontal) {
            bar.padding(.horizontal, corner.width + Space.x2)
            bar.padding(Edge.Set(side.edge), corner.width).padding(.horizontal, Space.x2)
            bar.padding(.top, corner.height)
        }
        .padding(.top, Space.x2)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: Whiteboard

    /// An open whiteboard's own controls, behind one button in the bar: they take nothing from the board.
    private var boardMenu: some View {
        OwlLunaMenu {
            boardActions
        } label: {
            Label("Whiteboard", systemImage: "scribble.variable")
        }
        .panel("Whiteboard Guide", isPresented: Binding(get: { showingBoardGuide && showsBoardMenu }, set: { showingBoardGuide = $0 }), adapts: true) {
            WhiteboardGuide(layout: guideLayout)
        }
        .accessibilityHint(Text("Fits the whiteboard, shows the pages and opens the guide"))
        .accessibilityIdentifier("editor.board.menu")
    }

    private var leaveBoardInWords: some View {
        leaveBoardButton.buttonStyle(.owlLuna(.secondary, inBar: true)).labelStyle(.titleAndIcon)
    }

    private var leaveBoardButton: some View {
        Button { session.leaveBoard() } label: { Label("Back to Pages", systemImage: "book.pages") }
            .accessibilityHint(Text("Closes the whiteboard and goes back to the page you were on"))
            .accessibilityIdentifier("editor.board.leave")
    }

    @ViewBuilder
    private var boardActions: some View {
        Button { session.canvas?.fit(.page) } label: { Label("Show Everything", systemImage: "arrow.up.left.and.arrow.down.right") }
            .accessibilityIdentifier("editor.board.everything")
        Button { session.canvas?.fit(.width) } label: { Label("Actual Size", systemImage: "1.magnifyingglass") }
            .accessibilityIdentifier("editor.board.actual")
        Button { showingPages = true } label: { Label("Pages", systemImage: "rectangle.stack") }
            .accessibilityIdentifier("editor.board.pages")
        Button { showingBoardGuide = true } label: { Label("Whiteboard Guide", systemImage: "questionmark.circle") }
            .accessibilityIdentifier("editor.board.guide")
    }

    /// Shown over a whiteboard until it is put away once.
    private var boardTip: some View {
        // An iPhone on its side has little height for it, and none under the ribbons.
        let isShort = heightClass == .compact && !inStrip, clear = max(Space.x8 + 100, isShort ? 0 : cornerSize.width + Space.x2)
        let isTight = isShort || inStrip || dynamicTypeSize.isAccessibilitySize || roomAcross < WhiteboardTip.width + clear * 2
        let tip = WhiteboardTip(isTight: isTight, showGuide: { showingBoardGuide = true }, dismiss: {
            withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { boardTipSeen = true }
        })
        return ViewThatFits(in: .horizontal) {
            // Keeps clear of the ribbons, and stays in the middle.
            tip.padding(.horizontal, clear)
            // Under them where that would cut its buttons short.
            if isTight, !isShort { tip.padding(.horizontal, Space.x3).padding(.top, inStrip ? 0 : cornerSize.height) }
        }
        .dynamicTypeSize(...(isShort ? barTextLimit : .accessibility5))
        .padding(.top, Space.x2)
        .padding(.bottom, isTight ? foot : 0)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    /// What to do, in front of a bar's buttons.
    private func barWords(_ words: Text, lines: Int = 1) -> some View {
        words
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.ink)
            .lineLimit(lines)
            .minimumScaleFactor(lines > 1 ? 0.7 : 1)
            .modifier(BarLimit(active: barIsTight))
            .padding(.vertical, Space.x1)
            // It carries the bar's actions for assistive technologies, so it is as tall as anything else that acts.
            .frame(minHeight: 44)
            .contentShape(.accessibility, Rectangle())
            .padding(.leading, lines > 1 ? Space.x3 : Space.x4)
            .padding(.trailing, lines > 1 ? Space.x1 : Space.x2)
    }

    /// Cloth, like the library slip's Undo.
    private func barDone(_ action: @escaping () -> Void) -> some View {
        Button("Done", action: action)
            .buttonStyle(.owlLuna(.primary, compact: true))
            .modifier(BarLimit(active: barIsTight))
            .fixedSize()
            .padding(.leading, Space.x1)
    }

    private var barRule: some View {
        Rectangle().fill(Color.hairline).frame(width: 1, height: 24).padding(.horizontal, Space.x2)
    }

    private func arrangeButton(_ title: LocalizedStringKey, _ symbol: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) { Label(title, systemImage: symbol) }
    }

    private var presentationBar: some View {
        let page = min(session.currentPage + 1, document.pages.count), count = document.pages.count
        return HStack(spacing: 0) {
            Button { session.step(-1) } label: { Label("Previous Page", systemImage: "chevron.up") }
                .disabled(page <= 1)
            Text("Page \(page) of \(count)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
                .modifier(BarLimit(active: barIsTight))
                .padding(.horizontal, Space.x1)
            Button { session.step(1) } label: { Label("Next Page", systemImage: "chevron.down") }
                .disabled(page >= count)
                .accessibilityIdentifier("editor.present.next")
            barRule
            if ExternalDisplay.shared.isShowing {
                Image(systemName: "tv")
                    .font(.body.weight(.medium))
                    .imageScale(.large)
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel(Text("Showing on the second screen"))
                    .accessibilityIdentifier("editor.present.screen")
            }
            if !isCompact {
                Button {
                    let shows = showsPresenterPanel
                    withAnimation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion)) { presenterPanel = !shows }
                } label: {
                    Label("Notes and Next Page", systemImage: side == .leading ? "sidebar.leading" : "sidebar.trailing")
                        .symbolVariant(showsPresenterPanel ? .fill : .none)
                }
                .accessibilityValue(Text(showsPresenterPanel ? "Showing" : "Hidden"))
                .accessibilityIdentifier("editor.present.notes")
            }
            Button {
                session.laserColor = session.laserColor == .red ? .green : .red
            } label: {
                Circle()
                    .fill(Color(uiColor: session.laserColor.uiColor))
                    .frame(width: 18, height: 18)
                    .overlay { Circle().strokeBorder(Color.ink.opacity(0.35)) }
            }
            .accessibilityLabel(Text("Laser Colour"))
            .accessibilityValue(Text(session.laserColor.displayName))
            barDone { enter(.writing) }
                .accessibilityIdentifier("editor.present.done")
        }
        .floatingBar(gives: true)
        .padding(.horizontal, Space.x2)
        .padding(.bottom, Space.x5)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("editor.present.bar")
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ViewBuilder
    private var banners: some View {
        VStack(spacing: Space.x2) {
            ForEach(document.notices) { notice in
                NoticeBanner(notice: notice, action: bannerAction(notice.kind)) { document.dismissNotice(notice) }
            }
        }
        // Under the running head, where there is one.
        .padding(.top, Space.x2 + (inStrip && session.mode == .writing ? Self.headHeight + Space.x2 : 0))
        .animation(Motion.adaptive(Motion.standard, reduceMotion: reduceMotion), value: document.notices)
    }

    private func bannerAction(_ kind: DocumentNotice.Kind) -> NoticeBanner.Action? {
        switch kind {
        case .onlyPencilDraws:
            NoticeBanner.Action(title: "Let Fingers Draw") { session.drawingInput = .anyInput }
        case .newerVersion where app != nil && document.recorder?.isRecording != true:
            NoticeBanner.Action(title: "Keep Both") {
                let document = document, sync = app?.sync
                // Said again when both can't be kept yet, so closing still does it.
                Task { if await sync?.keepBoth(document.id) != true { document.noteNewerVersion() } }
            }
        default:
            nil
        }
    }

    private var recordButton: some View {
        RecordButton(recorder: session.recorder, isCompact: !showsClock)
    }

    private var addMenu: some View {
        OwlLunaMenu {
            Button { session.addPage(before: session.currentPage) } label: { Label("Page Before Current", systemImage: "arrow.up.doc") }
            Button { session.addPage(after: session.currentPage) } label: { Label("Page After Current", systemImage: "doc.badge.plus") }
            Button { session.addPageAtEnd() } label: { Label("Page at End", systemImage: "arrow.down.doc") }
            Button { paperMode = .add(after: session.currentPage) } label: { Label("Choose Paper…", systemImage: "square.grid.3x3") }
            Button { session.addBoard(after: session.currentPage) } label: { Label("Whiteboard", systemImage: "scribble.variable") }
                .accessibilityIdentifier("editor.add.board")
            MenuBreak()
            Button { importingPDF = true } label: { Label("Insert PDF…", systemImage: "doc.richtext") }
            Button { photoBecomesPage = true; showingPhotoPicker = true } label: { Label("Insert Photo…", systemImage: "photo") }
            if DocumentScan.isAvailable {
                Button(action: startScan) { Label("Scan Documents…", systemImage: "doc.viewfinder") }
            }
            MenuBreak()
            if PhotoCamera.isAvailable {
                Button(action: startPhotos) { Label("Take Photos…", systemImage: "camera") }
            }
            Button { photoBecomesPage = false; showingPhotoPicker = true } label: { Label("Picture on This Page…", systemImage: "photo.on.rectangle.angled") }
            Button { showingStickers = true } label: { Label("Sticker…", systemImage: "seal") }
            Button { session.addText() } label: { Label("Text Box", systemImage: "character.textbox") }
            Button { pickingLink = true } label: { Label("Link…", systemImage: "link") }
            Button { session.toggleVoiceNote() } label: { Label("Voice Note", systemImage: ToolExtra.voice.symbol) }
                .disabled(session.recorder.isRecording)
                .accessibilityIdentifier("editor.add.voice")
            Button { session.addTape() } label: { Label("Study Tape", systemImage: "rectangle.dashed") }
            Button(action: addAgenda) { Label("Today's Events", systemImage: "calendar") }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .disabled(document.isReadOnly)
        .panel("Paper", item: Binding(get: { paperMode?.isAdding == true ? paperMode : nil }, set: { paperMode = $0 }), adapts: true) { mode in
            PaperDrawer(session: session, mode: mode)
        }
    }

    /// A few named rows, each opening a short card of its own.
    private var moreMenu: some View {
        OwlLunaMenu {
            if barInMore {
                if !session.recorder.isRecording {
                    Button { session.recorder.startRecording() } label: { Label("Record Audio", systemImage: "mic") }
                        .disabled(document.isReadOnly)
                }
                Button { showingRecordingsSheet = true } label: { Label("Recordings", systemImage: "waveform") }
                Button { session.toggleTools() } label: {
                    Label(session.showsTools ? "Hide Tools" : "Show Tools", systemImage: "pencil.tip.crop.circle")
                }
                .disabled(document.isReadOnly)
                exportMenu
                MenuBreak()
            }
            Button { enter(.finding) } label: { Label("Find in Notebook…", systemImage: "magnifyingglass") }
            OwlLunaMenu { pageRows } label: { Label("Page", systemImage: "doc") }
                .disabled(document.isReadOnly)
            OwlLunaMenu { viewRows } label: { Label("View", systemImage: "eye") }
            // In a narrow pane the whiteboard has no button of its own in the bar.
            if session.openBoard != nil, !showsBoardMenu {
                OwlLunaMenu {
                    if session.pageBehindBoard != nil { leaveBoardButton }
                    boardActions
                } label: { Label("Whiteboard", systemImage: "scribble.variable") }
            }
            selectRows
            OwlLunaMenu { studyRows } label: { Label("Study", systemImage: "graduationcap") }
            presentRows
            if DrawingInput.hasPencil {
                OwlLunaMenu {
                    OwlLunaPicker(selection: $session.drawingInput) {
                        ForEach(DrawingInput.allCases) { Text($0.displayName).tag($0) }
                    }
                } label: { Label("Draw With", systemImage: "hand.draw") }
            }
        } label: {
            Label("More", systemImage: "ellipsis.circle")
        }
        .panel("Paper", item: Binding(get: { paperMode?.isAdding == false ? paperMode : nil }, set: { paperMode = $0 }), adapts: true) { mode in
            PaperDrawer(session: session, mode: mode)
        }
    }

    @ViewBuilder
    private var pageRows: some View {
        let current = session.shownPage
        if let current, current.template != nil || current.notebookPaper != nil {
            Button { paperMode = .change(pageID: current.id) } label: { Label("Change Paper…", systemImage: "paintpalette") }
        }
        if let current, current.bookmark != nil {
            Button { bookmarkName = current.bookmark ?? ""; namingBookmark = current.id } label: { Label("Name Bookmark…", systemImage: "bookmark") }
        } else {
            Button(action: toggleBookmark) { Label("Bookmark Page", systemImage: "bookmark") }
        }
        if let current { Button { tagging = .page(current.id) } label: { Label("Tag Page…", systemImage: "tag") } }
        Button { Task { await session.duplicatePage(at: session.currentPage) } } label: {
            Label("Duplicate Page", systemImage: "plus.square.on.square")
        }
        Button(role: .destructive) { confirmingDelete = true } label: { Label("Delete Page", systemImage: "trash") }
    }

    /// How the page is fitted and shown. An open whiteboard is fitted from its own card.
    @ViewBuilder
    private var viewRows: some View {
        if session.openBoard == nil {
            Button { session.canvas?.fit(.width) } label: { Label("Fit Width", systemImage: "arrow.left.and.right") }
            Button { session.canvas?.fit(.page) } label: { Label("Fit Page", systemImage: "arrow.up.and.down") }
        }
        ZoomPlace(bar: bar, room: titleRoom) {} elsewhere: { ZoomRows(session: session) }
        if !document.isReadOnly {
            Button { session.setZoomWindow(!session.isZoomWindowOpen) } label: {
                Label(session.isZoomWindowOpen ? "Close Zoom Window" : "Zoom Window", systemImage: "plus.magnifyingglass")
            }
        }
        Button { enter(.focus) } label: { Label("Focus Mode", systemImage: "arrow.up.left.and.arrow.down.right") }
        if session.openBoard == nil {
            OwlLunaPicker("Pages", selection: $session.pageFlow) {
                ForEach(PageFlow.allCases) { Text($0.displayName).tag($0) }
            }
            EdgeToEdgeRow()
        }
        AppearanceRows()
    }

    /// Two ways to select share a card. One alone stays a row of More.
    @ViewBuilder
    private var selectRows: some View {
        let ink = Button { enter(.selecting) } label: { Label("Select Ink Across Pages", systemImage: "lasso") }
        let text = Button { enter(.selectingText) } label: { Label("Select PDF Text", systemImage: "text.cursor") }
        if document.isReadOnly {
            if document.hasPDFPages { text }
        } else if document.hasPDFPages {
            OwlLunaMenu {
                ink
                text
            } label: { Label("Select", systemImage: "lasso") }
        } else {
            ink
        }
    }

    @ViewBuilder
    private var studyRows: some View {
        Button { showingDeck = true } label: { Label("Flashcards…", systemImage: "rectangle.on.rectangle.angled") }
        Button { studyGuide = StudyGuideRequest(scope: .notebook) } label: { Label("Study Guide…", systemImage: "text.badge.star") }
        if !session.liftedTapes.isEmpty {
            Button { session.coverAllTapes() } label: { Label("Put All Tape Back", systemImage: "eye.slash") }
        }
    }

    /// Presenting, the notes for it and what a second screen shows share a card. A Mac's other displays are only more
    /// desk, so there presenting stays a row of More when no notes can be written.
    @ViewBuilder
    private var presentRows: some View {
        let start = Button { enter(.presenting) } label: { Label("Start Presenting", systemImage: "play.rectangle") }
        let noted = document.isReadOnly ? nil : session.shownPage?.id
        if noted != nil || !Device.isMac {
            OwlLunaMenu {
                start
                if let noted {
                    Button { editingNotes = NotesTarget(id: noted) } label: { Label("Presenter Notes…", systemImage: "note.text") }
                }
                if !Device.isMac {
                    OwlLunaPicker("Second Screen", selection: $secondScreen) {
                        ForEach(SecondScreen.allCases) { Text($0.displayName).tag($0) }
                    }
                }
            } label: { Label("Present", systemImage: "play.rectangle") }
        } else {
            start
        }
    }

    // MARK: Import

    /// A locked PDF is asked for its password, and one that doesn't come in leaves nothing in the notebook.
    private func insertPDF(_ result: Result<URL, Error>, at position: Int) {
        do {
            let url = try result.get(), package = document.package, session = session
            let run = pdfImport.flatMap { $0.takesMore ? $0 : nil } ?? PDFImportRun()
            pdfImport = run
            document.perform {
                run.add([url]) { url, password, progress in
                    let file = try await package.importAsset(from: url, ext: "pdf")
                    do {
                        let pages = try await PDFImport.pages(in: package, file: file, password: password, progress: progress)
                        session.insert(pages, at: position, actionName: String(localized: "Insert PDF"))
                    } catch {
                        try? FileManager.default.removeItem(at: package.assetURL(file))
                        throw error
                    }
                }
                await run.finish()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func insertPhoto(_ item: PhotosPickerItem, at position: Int) async {
        await loadPhoto(item) { data in
            let (jpeg, size) = try await Task.detached(priority: .userInitiated) { try PhotoImport.normalize(data) }.value
            let file = try await document.package.writeAsset(jpeg, ext: "jpg")
            let width = PageSize.letter.points.width
            let page = NotebookPage(background: .image(file: file), paperColor: .white,
                                    size: CGSize(width: width, height: (width * size.height / size.width).rounded()))
            session.insert([page], at: position, actionName: String(localized: "Insert Photo"))
        }
    }
}

extension EditorContent {
    /// Looks up the notebooks this one links to, so their links carry the current titles and grey out once a notebook is gone.
    fileprivate func refreshNotebookTitles() {
        var titles: [UUID: String] = [:]
        for page in document.pages where page.hasItems {
            for item in page.items {
                guard case .notebook(let id, _, _)? = item.link?.destination, titles[id] == nil,
                      let record = store.record(id), !record.isTrashed else { continue }
                titles[id] = record.title
            }
        }
        session.notebookTitles = titles
    }

    /// Asks for the calendar the first time, then prints today's events on the page.
    fileprivate func addAgenda() {
        document.perform {
            do {
                let events = Agenda.ordered(try await Agenda.calendar.events(on: .now, calendar: .current))
                guard !events.isEmpty else {
                    errorMessage = String(localized: "There is nothing in your calendar today.")
                    return
                }
                session.addAgenda(events)
                announce(String(localized: "\(events.count) events added to the page"))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    fileprivate func startScan() {
        #if DEBUG
        if LaunchOptions.arguments.contains("-fakeScan") { return insertScan(DocumentScan.samples()) }
        #endif
        scanning = true
    }

    fileprivate func startPhotos() {
        session.canvas?.select(nil)
        session.beginPhotos()
        takingPhotos = true
    }

    fileprivate func addPhoto(_ data: Data) async {
        do {
            try await session.addPhoto(data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Each scanned sheet becomes a page after the current one, as one undo step.
    fileprivate func insertScan(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        let position = session.currentPage + 1
        document.perform {
            do {
                let pages = try await DocumentScan.pages(from: images, in: document.package)
                session.insert(pages, at: position, actionName: String(localized: "Scan Documents"))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func moveToShelf(_ folder: FolderRecord?) {
        guard let record = store.record(document.id) else { return }
        store.move([record], to: folder)
        AccessibilityNotification.Announcement(folder.map { String(localized: "Moved to \($0.name)") } ?? String(localized: "Taken off its shelf")).post()
    }

    fileprivate func toggleLock() {
        guard let record = store.record(document.id) else { return }
        Task { if let failure = await store.toggleLock(record) { errorMessage = failure } }
    }

    /// What the session and its recorder call back into. None of it holds this view, which holds the session.
    fileprivate func connectSession() {
        let id = document.id, directory = document.package.textDirectory, failure = $errorMessage
        session.openNotebook = { [weak session, weak store, weak window] notebook, page, origin in
            guard let session, let store else { return }
            guard let record = store.record(notebook), !record.isTrashed else {
                failure.wrappedValue = String(localized: "The notebook this link opened is no longer in your library.")
                return
            }
            guard let window, let open = window.openNotebook, !window.goesToItsWindow(notebook, page: page) else { return }
            window.linkReturn = NotebookReturn(origin: id, page: origin, title: session.document.title, destination: notebook)
            open(notebook, page)
        }
        session.onTouchDown = { [weak window] in window?.touched(id) }
        session.isActivePane = { [weak window] in window?.isActive(id) ?? true }
        session.isBehindSheet = { [weak window] in window?.isBehindSheet(id) ?? false }
        session.tabsAreAway = { [weak window] in window?.hidesChrome ?? false }
        session.recorder.onTranscriptChange = { [weak store] in
            Task {
                let text = await Task.detached(priority: .utility) { LibraryIndex.searchText(in: directory) }.value
                store?.updateSearchText(text, for: id)
            }
        }
    }

    fileprivate func disconnectSession() {
        session.openNotebook = nil
        session.onTouchDown = nil
        session.isActivePane = { true }
        session.isBehindSheet = { false }
        session.tabsAreAway = { false }
        session.recorder.onTranscriptChange = nil
    }

    fileprivate func addSticker(_ sticker: CustomSticker) async {
        do {
            try await session.addSticker(sticker)
            announce(String(localized: "Sticker added to the page"))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Places a picture on the current page as something that can be moved, rather than as a new page.
    fileprivate func addPicture(_ item: PhotosPickerItem) async {
        await loadPhoto(item) { data in
            try await session.addPicture(data)
            announce(String(localized: "Picture added to the page"))
        }
    }

    /// Reads the picked photo and hands it to `use`; what goes wrong is shown, and the picker is cleared either way.
    fileprivate func loadPhoto(_ item: PhotosPickerItem, then use: (Data) async throws -> Void) async {
        defer { photoItem = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw ImportError.unreadable }
            try await use(data)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// The editor's bar has no background, and is put away outside writing and where the rail or the band stand in for it.
/// It never shrinks as the pages scroll, as iOS 27 has a bar do: the pages would keep their place by scrolling back,
/// the bar would come back for that, and the two would go on taking turns until the app froze.
private struct EditorBar: ViewModifier {
    let shown: Bool

    func body(content: Content) -> some View {
        let bar = content
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar(shown ? .visible : .hidden, for: .navigationBar)
        if #available(iOS 27.0, *) {
            bar.toolbarMinimizationBehavior(.never, for: .navigationBar)
        } else {
            bar
        }
    }
}

private struct BarForm: PreferenceKey {
    static let defaultValue: Int? = nil

    static func reduce(value: inout Int?, nextValue: () -> Int?) { value = value ?? nextValue() }
}

private extension View {
    /// The board that floats over the page: the presenter's controls and the arrange bar. One that `gives` keeps to the room there is.
    func floatingBar(leading: CGFloat = Space.x1, trailing: CGFloat = Space.x2, gives: Bool = false) -> some View {
        fontWeight(.semibold)
            .buttonStyle(.barIcon)
            .padding(.leading, leading)
            .padding(.trailing, trailing)
            .padding(.vertical, 2)
            .fixedSize(horizontal: !gives, vertical: true)
            .board(in: RoundedRectangle.bar)
    }
}

extension EditorView {
    /// The editor's view types. The first notebook opened in a launch waits while the Swift runtime makes them, so
    /// `EditorWarmUp` has them made beforehand, off the main thread.
    nonisolated static var viewTypes: [Any.Type] {
        EditorContent.viewTypes + [Body.self, EditorScreen.Body.self, EditorPanes.Body.self, ToolTray.Body.self, TrayDock.Body.self, InkCard.Body.self, ZoomControl.Body.self]
    }
}

extension EditorContent {
    nonisolated static var viewTypes: [Any.Type] {
        [Body.self, of { $0.layout }, of { $0.sidePanels }, of { $0.stripBar(.vertical) }, of { $0.runningHead }, of { $0.inkButtons(0, live: true) },
         of { $0.cropButtons(says: true) }, of { $0.titleMenu }, of { $0.heading(onPlate: false) }, of { $0.addMenu }, of { $0.moreMenu },
         of { $0.exportMenu }, of { $0.boardMenu }]
    }

    /// The type a view of the editor's is, without making the view.
    nonisolated private static func of<T>(_: @MainActor (EditorContent) -> T) -> Any.Type { T.self }
}
