import UIKit
import PDFKit
import PencilKit
import os

/// Recognises handwriting page by page, off the main thread. A page is only re-read when its saved ink hash
/// changes, and an edit cancels any recognition still running for that page.
actor HandwritingIndexer {
    static let shared = HandwritingIndexer()

    private var running: [UUID: (token: UUID, task: Task<Void, Never>)] = [:]
    private let signposter = OSSignposter(category: "ocr")

    struct Job: Sendable {
        let package: NotebookPackage
        let pages: [NotebookPage]
        /// When set, pages of a scan never read before get a quick reading first, this is handed the notebook's text once
        /// they all have one, and each page is then read carefully.
        var onQuickReading: (@Sendable (String) async -> Void)?
    }

    /// Queues recognition for pages whose text is missing or older than their ink. Returns the notebook's full text.
    /// A page already being read by another job is awaited rather than read twice.
    @discardableResult
    func index(_ job: Job, progress: @Sendable (Double) async -> Void = { _ in }) async -> String {
        let pdf = OpenPDF()
        if let onQuickReading = job.onQuickReading, await readQuickly(job, pdf: pdf) {
            await onQuickReading(LibraryIndex.searchText(in: job.package.textDirectory))
        }
        for (done, page) in job.pages.enumerated() {
            await progress(Double(done) / Double(job.pages.count))
            guard !Task.isCancelled,
                  FileManager.default.fileExists(atPath: job.package.manifestURL.path(percentEncoded: false)) else { break }
            if let existing = running[page.id] { await existing.task.value }
            if await isCurrent(page, in: job.package) { continue }
            if let existing = running[page.id] {
                await existing.task.value
                if await isCurrent(page, in: job.package) { continue }
            }
            let token = UUID()
            let task = Task(priority: .utility) { await recognize(page, in: job.package, pdf: pdf) }
            running[page.id] = (token, task)
            await task.value
            if running[page.id]?.token == token { running[page.id] = nil }
        }
        return LibraryIndex.searchText(in: job.package.textDirectory)
    }

    /// A careful reading of a dense scanned page takes seconds, a quick one a few tenths of a second with most words
    /// right. Pages never read whose paper is a picture are read quickly, the rest of a PDF's pages as they always are.
    /// A quick reading's stamp is never current, so the page is read carefully after. True when anything was written.
    private func readQuickly(_ job: Job, pdf: OpenPDF) async -> Bool {
        var wrote = false
        for page in job.pages where page.hasPicture || page.hasPDFText {
            guard !Task.isCancelled,
                  FileManager.default.fileExists(atPath: job.package.manifestURL.path(percentEncoded: false)) else { break }
            guard running[page.id] == nil, !Self.hasText(page, in: job.package) else { continue }
            if let picture = await picture(of: page, in: job.package, pdf: pdf) {
                guard let lines = await NotebookFind.readInBackground(picture, quickly: true)?.map(\.text.string),
                      running[page.id] == nil, !Self.hasText(page, in: job.package) else { continue }
                let typed = page.typedText
                try? await job.package.writeText(Self.quickStamp + (lines + (typed.isEmpty ? [] : [typed])).joined(separator: "\n"), pageID: page.id)
            } else {
                let token = UUID()
                let task = Task(priority: .utility) { await recognize(page, in: job.package, pdf: pdf) }
                running[page.id] = (token, task)
                await task.value
                if running[page.id]?.token == token { running[page.id] = nil }
            }
            wrote = true
        }
        return wrote
    }

    static let quickStamp = "#ink:quick\n"

    private nonisolated static func hasText(_ page: NotebookPage, in package: NotebookPackage) -> Bool {
        FileManager.default.fileExists(atPath: package.textURL(page.id).path(percentEncoded: false))
    }

    /// The scan or photo a page shows, or the picture of a PDF page that is a picture of a page, drawn off the actor.
    /// Nil for a page with text of its own.
    private nonisolated func picture(of page: NotebookPage, in package: NotebookPackage, pdf: OpenPDF) async -> UIImage? {
        if page.hasPDFText, case .pdf(let file, let index) = page.background, let sheet = pdf.page(index, of: package.assetURL(file)),
           PDFText.isPicture(withText: sheet.string) {
            return PDFText.picture(of: sheet)
        }
        guard page.hasPicture, case .image(let file) = page.background else { return nil }
        return UIImage(contentsOfFile: package.assetURL(file).path(percentEncoded: false))
    }

    func cancel(page: UUID) {
        running[page]?.task.cancel()
        running[page] = nil
    }

    private func isCurrent(_ page: NotebookPage, in package: NotebookPackage) async -> Bool {
        guard let text = await package.readText(page.id) else {
            return page.inkHash == nil && !page.hasPDFText && !page.hasPicture && page.typedText.isEmpty && page.placedPictures.isEmpty
        }
        return text.hasPrefix(Self.header(for: page))
    }

    /// Typed text joins the stamp only on pages that have some, so pages read before text boxes existed stay current.
    /// A scan or photo page is marked too, so one stamped before its picture was read is read again. So is a PDF page, for
    /// those that are pictures of pages. Pictures placed on a page join it by their files and crops, only on pages that have some.
    nonisolated static func header(for page: NotebookPage) -> String {
        stamp(for: page, mark: page.hasPicture ? "+img" : page.hasPDFText ? "+pdf" : "")
    }

    private nonisolated static func stamp(for page: NotebookPage, mark: String) -> String {
        let typed = page.typedText, pictures = Set(page.placedPictures.compactMap(\.readingKey)).sorted()
        // White ink prev read against white bg and could be missed.
        // Change stamp only for pg with saved ink, for reread. Leave pg w/o handwriting current.
        let versioned = page.inkHash == nil ? mark : mark + "+ink2"
        let mark = pictures.isEmpty ? versioned : versioned + "+pic" + hash(pictures.joined(separator: "\n"))
        guard !typed.isEmpty else { return "#ink:\(page.inkHash ?? "none")\(mark)\n" }
        return "#ink:\(page.inkHash ?? "none")+\(hash(typed))\(mark)\n"
    }

    private nonisolated static func hash(_ text: String) -> String {
        String(fnv1a(text), radix: 16)
    }

    /// Rendering and Vision run off the actor, so an edit's `cancel(page:)` gets through while they work.
    /// A PDF page with next to no text of its own is a picture of a page, and is read as a scan is.
    private nonisolated func recognize(_ page: NotebookPage, in package: NotebookPackage, pdf: OpenPDF) async {
        let interval = signposter.beginInterval("OCR page")
        defer { signposter.endInterval("OCR page", interval) }
        guard !Task.isCancelled else { return }
        var chunks: [String] = []
        if page.hasPDFText, case .pdf(let file, let index) = page.background, let sheet = pdf.page(index, of: package.assetURL(file)) {
            let text = sheet.string
            if PDFText.isPicture(withText: text), let picture = PDFText.picture(of: sheet) {
                guard !Task.isCancelled, let lines = await Self.recognizeTextInBackground(in: picture) else { return }
                chunks += lines
            } else if let text {
                // Stamped before PDF pages were marked: that reading still holds, since the page has text of its own.
                let earlier = Self.stamp(for: page, mark: "")
                if let read = await package.readText(page.id), read.hasPrefix(earlier) {
                    guard !Task.isCancelled else { return }
                    try? await package.writeText(Self.header(for: page) + read.dropFirst(earlier.count), pageID: page.id)
                    return
                }
                chunks.append(text)
            }
        }
        if page.hasPicture, case .image(let file) = page.background, let picture = UIImage(contentsOfFile: package.assetURL(file).path(percentEncoded: false)) {
            guard !Task.isCancelled, let lines = await Self.recognizeTextInBackground(in: picture) else { return }
            chunks += lines
        }
        guard let placed = await readPlacedPictures(of: page, in: package) else { return }
        chunks += placed
        let typed = page.typedText
        if !typed.isEmpty { chunks.append(typed) }
        var readHash: String?
        if page.inkHash != nil, case .ink(let drawing, let hash) = await package.readInk(page.id) {
            readHash = hash
            if !drawing.strokes.isEmpty {
                guard !Task.isCancelled else { return }
                let piece = Whiteboard.whole(page, ink: drawing)
                let image = InkText.pageImage(piece, ink: drawing, assets: package.assetsDirectory)
                guard !Task.isCancelled, let lines = await Self.recognizeTextInBackground(in: image) else { return }
                chunks += lines
            }
        }
        guard !Task.isCancelled else { return }
        // Keep the words we could read, but retry the page if its ink was missing or different.
        let stamp = readHash == page.inkHash ? Self.header(for: page) : Self.quickStamp
        try? await package.writeText(stamp + chunks.joined(separator: "\n"), pageID: page.id)
    }

    /// Each picture placed on the page as it shows, crop and all. Its files never change, so what each showed is kept
    /// beside the page's text and only a picture or crop new to the page is read.
    private nonisolated func readPlacedPictures(of page: NotebookPage, in package: NotebookPackage) async -> [String]? {
        let pictures = page.placedPictures
        guard !pictures.isEmpty else { return [] }
        let saved = await package.readPictureText(page.id)
        var read: [String: [String]] = [:], lines: [String] = []
        for item in pictures {
            guard let key = item.readingKey, read[key] == nil, let file = item.assetFile else { continue }
            if let known = saved[key] {
                read[key] = known
            } else {
                guard !Task.isCancelled else { return nil }
                guard let picture = PageItemRenderer.image(file, assets: package.assetsDirectory, crop: item.crop, cached: false) else { continue }
                guard let recognized = await Self.recognizeTextInBackground(in: UIImage(cgImage: picture)) else { return nil }
                read[key] = recognized
            }
            lines += read[key] ?? []
        }
        if read != saved { try? await package.writePictureText(read, pageID: page.id) }
        return lines
    }

    private nonisolated static func recognizeTextInBackground(in image: UIImage) async -> [String]? {
        await NotebookFind.readInBackground(image)?.map(\.text.string)
    }

    /// Nil when Vision fails, so the page isn't stamped as read and is tried again next time.
    nonisolated static func recognizeText(in image: UIImage) -> [String]? {
        NotebookFind.read(image)?.map(\.text.string)
    }
}

/// The PDF a job last read a page of, kept open for the pages after it. A job reads one page at a time.
private final class OpenPDF: @unchecked Sendable {
    private var file: URL?
    private var document: PDFDocument?

    func page(_ index: Int, of file: URL) -> PDFPage? {
        if file != self.file { (self.file, document) = (file, PDFDocument(url: file)) }
        return document?.page(at: index)
    }
}

extension NotebookPage {
    /// The user's own paper is left unread, as a template is: its printed words are on every page that uses it.
    var hasPDFText: Bool {
        if case .pdf = background, paperID == nil { return true }
        return false
    }

    /// A scanned sheet or a photo fills the page: its printed words are read for search.
    var hasPicture: Bool {
        if case .image = background, paperID == nil { return true }
        return false
    }

    /// Pictures and stickers of your own placed on the page, back to front. Their printed words are read for search too.
    var placedPictures: [PageItem] {
        hasItems ? items.filter { $0.assetFile != nil } : []
    }
}

extension PageItem {
    /// What a placed picture's words are read from: its file, which never changes, and the part of it that shows.
    var readingKey: String? {
        guard let file = assetFile else { return nil }
        guard let crop else { return file }
        return "\(file)@\([crop.minX, crop.minY, crop.width, crop.height].map { "\(Double($0))" }.joined(separator: ","))"
    }
}
