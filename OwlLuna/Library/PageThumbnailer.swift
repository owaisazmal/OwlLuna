import UIKit
import PencilKit
import os

/// Page thumbnails, rendered off the main thread and cached in the package's `thumbs/` folder by ink and appearance, and by
/// whether highlights are even.
enum PageThumbnailer {
    static let pixelWidth: CGFloat = 360
    private static let memory = LRUCache<SharedUIImage>(capacity: 120)
    private static let signposter = OSSignposter(category: "thumbnails")

    struct SharedUIImage: @unchecked Sendable { let image: UIImage }

    /// Light paper shown dark has a thumbnail of its own, beside the one in the paper's colour, and even highlights another.
    static func key(for page: NotebookPage, night: Bool, even: Bool = EvenHighlights.isOn) -> String {
        (page.turnsDark(night) ? page.thumbnailKey + nightSuffix : page.thumbnailKey) + (even ? evenSuffix : "")
    }

    /// The names a page's thumbnails can have now, which the package's clean-up keeps.
    static func keys(for page: NotebookPage, even: Bool = EvenHighlights.isOn) -> [String] {
        [page.thumbnailKey, page.thumbnailKey + nightSuffix].map { $0 + (even ? evenSuffix : "") }
    }

    static let nightSuffix = "-night"
    static let evenSuffix = "-even"

    /// Thumbnail of the saved page (its manifest ink hash). For unsaved ink, use `render(page:ink:assets:)`.
    /// `onDisk` is for a cover, which reads the file: a thumbnail held in memory whose file is gone is drawn and saved again.
    static func thumbnail(package: NotebookPackage, page: NotebookPage, night: Bool = false, even: Bool = EvenHighlights.isOn,
                          onDisk: Bool = false) async -> UIImage? {
        let name = key(for: page, night: night, even: even)
        let file = package.thumbURL(page.id, key: name)
        let key = file.path(percentEncoded: false), assets = package.assetsDirectory
        if !onDisk {
            if let hit = memory.value(key, create: { nil }) { return hit.image }
            // One drawn without a picture or voice note is kept apart in memory, so it isn't shown once the file is there.
            let lacking = itemFiles(of: page, in: assets).lacking
            if lacking > 0, let hit = memory.value("\(key)#\(lacking)", create: { nil }) { return hit.image }
        }
        let drawn = await Task.detached(priority: .utility) {
            await settled(page, in: assets) { again -> (image: UIImage, isNew: Bool) in
                if !again, let data = try? Data(contentsOf: file), let image = UIImage(data: data) { return (image.preparingForDisplay() ?? image, false) }
                let ink: PKDrawing
                switch await package.readInk(page.id) {
                case .ink(let drawing, _): ink = drawing
                case .empty, .quarantined, .cancelled: ink = PKDrawing()
                }
                return (render(page: page, ink: ink, assets: assets, night: night, even: even), true)
            } save: { made in
                if made.isNew, let png = made.image.pngData() { try? await package.writeThumbnail(png, pageID: page.id, key: name) }
            } unsave: {
                try? FileManager.default.removeItem(at: file)
            }
        }.value
        _ = memory.value(drawn.lacking > 0 ? "\(key)#\(drawn.lacking)" : key) { SharedUIImage(image: drawn.made.image) }
        return drawn.made.image
    }

    /// Lets go of the thumbnails held in memory after a sync changed notebooks: one read meanwhile may be from before.
    static func forget() { memory.removeAll() }

    /// How many pictures and voice notes `page` names, and how many of them aren't in `assets`.
    static func itemFiles(of page: NotebookPage, in assets: URL) -> (named: Int, lacking: Int) {
        guard page.hasItems else { return (0, 0) }
        let files = page.items.flatMap(\.files)
        return (files.count, files.count { !FileManager.default.fileExists(atPath: assets.appending(path: $0).path(percentEncoded: false)) })
    }

    /// What `make` gives once no picture or voice note of the page came or went while it was made, and how many the page
    /// is without. Only that is saved, and taken back if one came during the saving. Made `again`, it mustn't read the
    /// saved thumbnail, which may be from before.
    nonisolated(nonsending) static func settled<Made>(_ page: NotebookPage, in assets: URL, make: (_ again: Bool) async -> Made,
                                                     save: (Made) async -> Void, unsave: () -> Void) async -> (made: Made, lacking: Int) {
        var lacking = itemFiles(of: page, in: assets).lacking, again = false
        while true {
            let made = await make(again)
            var now = itemFiles(of: page, in: assets).lacking
            if now == lacking {
                await save(made)
                now = itemFiles(of: page, in: assets).lacking
                if now == lacking { return (made, lacking) }
                unsave()
            }
            (lacking, again) = (now, true)
        }
    }

    /// What the index keeps of a first page: its thumbnail's key and, when the page names pictures or voice notes, how
    /// many of them are on the device. A cover drawn from the page without one is drawn again once it is there.
    static func firstPageKey(for page: NotebookPage, assets: URL) -> String {
        let files = itemFiles(of: page, in: assets)
        return files.named == 0 ? page.thumbnailKey : "\(page.thumbnailKey)\(filesMark)\(files.named - files.lacking)"
    }

    /// The thumbnail's key in what the index keeps of a first page.
    static func thumbnailKey(inFirstPageKey key: String) -> String {
        key.split(separator: filesMark, maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? key
    }

    static let filesMark: Character = "+"

    static func render(page: NotebookPage, ink: PKDrawing, assets: URL, night: Bool = false, even: Bool = EvenHighlights.isOn) -> UIImage {
        let interval = signposter.beginInterval("Thumbnail")
        defer { signposter.endInterval("Thumbnail", interval) }
        return PageRenderer.image(of: page, ink: ink, assets: assets, width: pixelWidth, scale: 1, night: night, evenHighlights: even)
    }

    /// Makes sure the first page's thumbnail exists on disk, for first-page covers.
    static func ensureFirstPage(root: StorageRoot, notebookID: UUID, even: Bool = EvenHighlights.isOn) async {
        let package = NotebookPackage(root: root, id: notebookID)
        guard let page = try? await package.readManifest().manifest.pages.first else { return }
        let file = package.thumbURL(page.id, key: key(for: page, night: false, even: even))
        if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) { return }
        _ = await thumbnail(package: package, page: page, even: even, onDisk: true)
    }

    /// Draws the page a first-page cover shows when its thumbnail isn't on disk, or the cover would come out blank.
    static func ensureFirstPage(for request: CoverRequest, root: StorageRoot) async {
        guard request.spec.style == .firstPage, let file = request.firstPage,
              !FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { return }
        // Even Colour as the cover asks for it, whatever the setting is by now.
        await ensureFirstPage(root: root, notebookID: request.notebookID, even: file.deletingPathExtension().lastPathComponent.hasSuffix(evenSuffix))
    }
}
