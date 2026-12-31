import SwiftUI

/// Shown under the whiteboard's bar until it is put away once: what a whiteboard is, in two lines.
struct WhiteboardTip: View {
    /// With little room the buttons stand one above the other where a row would cut their words short, and what it says scrolls over them.
    var isTight = false
    static let width: CGFloat = 420
    let showGuide: () -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.x3) {
            if isTight {
                // As wide as the buttons need, which tells the editor where it fits.
                ViewThatFits(in: .vertical) {
                    words
                    ScrollView { words }
                }
                .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                ViewThatFits(in: .horizontal) {
                    row
                    VStack(alignment: .trailing, spacing: 0) { buttons }.frame(maxWidth: .infinity, alignment: .trailing)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                words
                row
            }
        }
        .padding(Space.x4)
        .frame(maxWidth: Self.width, alignment: .leading)
        .board(in: RoundedRectangle.bar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("editor.board.tip")
    }

    private var words: some View {
        HStack(alignment: .top, spacing: Space.x3) {
            Image(systemName: "scribble.variable")
                .font(.title3.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.x1) {
                Text("This page has no edges.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Text("Write in any direction. Drag with two fingers to move, and pinch to zoom.")
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }

    private var row: some View {
        HStack(spacing: Space.x2) {
            Spacer(minLength: 0)
            buttons
        }
    }

    @ViewBuilder
    private var buttons: some View {
        Button("What the Buttons Do", action: showGuide)
            .buttonStyle(.owlLuna(.secondary, compact: true))
            .accessibilityIdentifier("editor.board.tip.guide")
        Button("Got It", action: dismiss)
            .buttonStyle(.owlLuna(.primary, compact: true))
            .accessibilityIdentifier("editor.board.tip.done")
    }
}

/// Every button round an open whiteboard, with its name and what it does, as the editor lays them out.
struct WhiteboardGuide: View {
    /// Where the editor keeps its controls, so the guide names each one where it is.
    enum Layout: Equatable {
        /// The bar across the top with a button of its own for the whiteboard, and the tray of tools.
        case bar
        /// A pane too narrow for that button: the whiteboard's rows are in More.
        case narrow
        /// The column down the side of an iPhone Duo folded or opened sideways, with no tray.
        case rail
        /// The row along the band across the top of an iPhone Duo opened out and held upright, with no tray.
        case band
    }

    struct Entry: Identifiable, Equatable {
        let symbol: String
        let title: String
        let detail: String
        var id: String { title }
    }

    struct Part: Identifiable, Equatable {
        let title: String
        let entries: [Entry]
        var id: String { title }

        init(_ title: String, _ entries: [Entry]) {
            self.title = title
            self.entries = entries
        }
    }

    let layout: Layout

    @Environment(\.dismiss) private var dismiss
    @Environment(\.panelClose) private var panelClose

    /// What the guide says in a layout, in the order it says it.
    static func parts(for layout: Layout) -> [Part] {
        switch layout {
        case .bar:
            [Part(String(localized: "Moving Around"), moving),
             Part(String(localized: "The Whiteboard Button"), board),
             Part(String(localized: "At the Top"), top),
             Part(String(localized: "Pen Tray"), tray)]
        case .narrow:
            [Part(String(localized: "Moving Around"), moving),
             Part(String(localized: "At the Top"), narrowTop),
             Part(String(localized: "In More, Under Whiteboard"), boardRows),
             Part(String(localized: "Also in More"), narrowMore),
             Part(String(localized: "Pen Tray"), tray)]
        case .rail, .band:
            [Part(String(localized: "Moving Around"), moving),
             Part(layout == .rail ? String(localized: "In the Column") : String(localized: "Across the Top"), stripControls),
             Part(String(localized: "Over the Page"), [stripPageNumber]),
             Part(String(localized: "In More, Under Whiteboard"), boardRows),
             Part(String(localized: "Also in More"), stripMore),
             Part(String(localized: "Drawing Shapes"), stripShapes(for: layout))]
        }
    }

    private static var moving: [Entry] {
        [Entry(symbol: "hand.draw", title: String(localized: "Move"),
               detail: String(localized: "Drag with two fingers. If only Apple Pencil draws, one finger moves the whiteboard too.")),
         Entry(symbol: "plus.magnifyingglass", title: String(localized: "Zoom"),
               detail: String(localized: "Pinch to step back and see more, or to come closer and write small. The percentage beside the title, or in More under View, sets it exactly, and the lock keeps it there."))]
    }

    private static var board: [Entry] {
        [Entry(symbol: "scribble.variable", title: String(localized: "Whiteboard"),
               detail: String(localized: "At the top while a whiteboard is open. It holds the three below, and this guide.")),
         showEverything, actualSize, pages]
    }

    /// The whiteboard's rows when the bar has no button of its own for it.
    private static var boardRows: [Entry] {
        [backToPages, showEverything, actualSize, pages,
         Entry(symbol: "questionmark.circle", title: String(localized: "Whiteboard Guide"),
               detail: String(localized: "Opens this guide."))]
    }

    private static var top: [Entry] {
        [library, backToPages, undoRedo, add, recordAudio, recordings,
         Entry(symbol: "pencil.tip.crop.circle", title: String(localized: "Tools"),
               detail: String(localized: "Shows or hides the tray of tools.")),
         Entry(symbol: "ellipsis.circle", title: String(localized: "More"),
               detail: String(localized: "Change the paper, find words, make flashcards, present, and choose what draws.")),
         bookmark, pageNumber]
    }

    private static var narrowTop: [Entry] { [library, undoRedo, add, moreHoldingLists, bookmark, pageNumber] }

    private static var narrowMore: [Entry] {
        [recordAudio, recordings,
         Entry(symbol: "pencil.tip.crop.circle", title: String(localized: "Tools"),
               detail: String(localized: "Shows or hides the tray of tools.")),
         export]
    }

    private static var tray: [Entry] {
        [pens, newPen, eraser, lasso,
         Entry(symbol: "slider.horizontal.3", title: String(localized: "Customise Tools"),
               detail: String(localized: "Chooses the shortcuts that stand beside the tools, like Picture and Text Box.")),
         Entry(symbol: "square.on.circle", title: String(localized: "Shapes"),
               detail: String(localized: "Tie it on from Customise Tools, then pick a line, arrow, circle, rectangle or triangle and drag it out on the page."))]
    }

    /// The rail's column and the band's row hold the same controls in the same order.
    private static var stripControls: [Entry] {
        [library, undoRedo, pens, newPen, eraser, lasso,
         Entry(symbol: "pencil.and.ruler", title: String(localized: "Tools"),
               detail: String(localized: "Opens Ruler, Shapes, Handwriting to Text and Zoom Window, then Picture, Text Box, Sticker, Link and Study Tape. It turns mustard while Ruler, Shapes or Handwriting to Text is on.")),
         add, moreHoldingLists]
    }

    private static var stripMore: [Entry] {
        [recordAudio, recordings,
         Entry(symbol: "pencil.tip.crop.circle", title: String(localized: "Tools"),
               detail: String(localized: "Shows or hides the pens, the eraser, the lasso and Tools.")),
         export,
         Entry(symbol: "bookmark", title: String(localized: "Bookmark Page"),
               detail: String(localized: "Under Page. Marks this page so it is easy to come back to."))]
    }

    /// Shapes come from the Tools plate; their strip stands beside the column, or under the row.
    static func stripShapes(for layout: Layout) -> [Entry] {
        let detail = layout == .rail
            ? String(localized: "Choose Shapes in Tools, then a line, arrow, circle, rectangle or triangle from the strip beside the column, and drag it out on the page.")
            : String(localized: "Choose Shapes in Tools, then a line, arrow, circle, rectangle or triangle from the strip under the row, and drag it out on the page.")
        return [Entry(symbol: "square.on.circle", title: String(localized: "Shapes"), detail: detail)]
    }

    private static var library: Entry {
        Entry(symbol: "chevron.backward", title: String(localized: "Library"),
              detail: String(localized: "Saves the notebook and goes back to your shelves."))
    }

    private static var backToPages: Entry {
        Entry(symbol: "book.pages", title: String(localized: "Back to Pages"),
              detail: String(localized: "Closes the whiteboard and goes back to the page you were on."))
    }

    private static var showEverything: Entry {
        Entry(symbol: "arrow.up.left.and.arrow.down.right", title: String(localized: "Show Everything"),
              detail: String(localized: "Steps back until everything on the whiteboard is in view."))
    }

    private static var actualSize: Entry {
        Entry(symbol: "1.magnifyingglass", title: String(localized: "Actual Size"),
              detail: String(localized: "Returns to writing size, where you are looking."))
    }

    private static var pages: Entry {
        Entry(symbol: "rectangle.stack", title: String(localized: "Pages"),
              detail: String(localized: "Every page of the notebook. Among them a whiteboard is a card: tap the card to open it again."))
    }

    private static var undoRedo: Entry {
        Entry(symbol: "arrow.uturn.backward", title: String(localized: "Undo and Redo"),
              detail: String(localized: "Takes back the last thing you did, or does it again. Hold either and drag left to go back through many steps, or right to go forward."))
    }

    private static var add: Entry {
        Entry(symbol: "plus", title: String(localized: "Add"),
              detail: String(localized: "A page, another whiteboard, a picture, a text box, a sticker or a link."))
    }

    private static var recordAudio: Entry {
        Entry(symbol: "mic", title: String(localized: "Record Audio"),
              detail: String(localized: "Records sound while you write, to play back along with your ink."))
    }

    private static var recordings: Entry {
        Entry(symbol: "waveform", title: String(localized: "Recordings"),
              detail: String(localized: "What has been recorded in this notebook."))
    }

    private static var export: Entry {
        Entry(symbol: "square.and.arrow.up", title: String(localized: "Export"),
              detail: String(localized: "Saves this page or the whole notebook as a PDF, pictures, SVG or text."))
    }

    private static var bookmark: Entry {
        Entry(symbol: "bookmark", title: String(localized: "Bookmark"),
              detail: String(localized: "Marks this page so it is easy to come back to."))
    }

    private static var pageNumber: Entry {
        Entry(symbol: "number", title: String(localized: "Page Number"),
              detail: String(localized: "Shows every page. Touch and hold it to go to a page by its number."))
    }

    /// The running head over the page, in place of the page's ribbons.
    private static var stripPageNumber: Entry {
        Entry(symbol: "number", title: String(localized: "Page Number"),
              detail: String(localized: "Beside the title, over the page. Shows every page. Touch and hold it to go to a page by its number."))
    }

    private static var moreHoldingLists: Entry {
        Entry(symbol: "ellipsis.circle", title: String(localized: "More"),
              detail: String(localized: "Holds the rows listed under In More below, and also the paper, finding words, flashcards, presenting and what draws."))
    }

    private static var pens: Entry {
        Entry(symbol: "pencil.tip", title: String(localized: "Pens"),
              detail: String(localized: "Tap a pen to write with it. Tap it again to change its kind, colour and width."))
    }

    private static var newPen: Entry {
        Entry(symbol: "plus", title: String(localized: "New Pen"),
              detail: String(localized: "Adds a pen like the one in hand, in another colour."))
    }

    private static var eraser: Entry {
        Entry(symbol: "eraser", title: String(localized: "Eraser"),
              detail: String(localized: "Takes whole strokes, or part of one. Tap it again to choose."))
    }

    private static var lasso: Entry {
        Entry(symbol: "lasso", title: String(localized: "Lasso"),
              detail: String(localized: "Draw round ink, then drag it somewhere else."))
    }

    var body: some View {
        VStack(spacing: 0) {
            if panelClose == nil {
                HStack(spacing: Space.x3) {
                    Text("Whiteboard Guide")
                        .displayFont(22, relativeTo: .title3)
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    Button("Done") { dismiss() }
                        .buttonStyle(.owlLuna(.primary, compact: true))
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("editor.board.guide.done")
                }
                .padding(.horizontal, Space.x5)
                .padding(.top, Space.x4)
                .padding(.bottom, Space.x2)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Space.x5) {
                    Text("A whiteboard is a page with no edges. Write in any direction and it keeps going.")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(Self.parts(for: layout)) { section($0) }
                }
                .padding(.horizontal, Space.x5)
                .padding(.top, Space.x2)
                .padding(.bottom, Space.x6)
            }
        }
        .frame(minWidth: 320, idealWidth: 400, minHeight: 320, idealHeight: 640)
        .background(Color.surface)
    }

    private func section(_ part: Part) -> some View {
        VStack(alignment: .leading, spacing: Space.x2) {
            Text(verbatim: part.title).metaStyle(.footnote).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(part.entries) { entry in
                    if entry.id != part.entries.first?.id { Rectangle().fill(Color.hairline).frame(height: 1).padding(.leading, 60) }
                    HStack(alignment: .top, spacing: Space.x3) {
                        Image(systemName: entry.symbol)
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.ink)
                            .frame(width: 36, height: 36)
                            .well(in: RoundedRectangle.plate)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                            Text(entry.detail).font(.footnote).foregroundStyle(Color.textSecondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(Space.x3)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(Color.paper, in: RoundedRectangle.plate)
            .overlay { RoundedRectangle.plate.strokeBorder(Color.hairline) }
        }
    }
}
