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
    static func thumbnail(package: NotebookPackage, page: NotebookPage, night: Bool = false, even: Bool = EvenHighlights.isOn) async -> UIImage? {
        let name = key(for: page, night: night, even: even)
        let file = package.thumbURL(page.id, key: name)
        let key = file.path(percentEncoded: false)
        if let hit = memory.value(key, create: { nil }) { return hit.image }
        let assets = package.assetsDirectory
        // One drawn without a picture or voice note is kept apart in memory, so it isn't shown once the file is there.
        let lacking = itemFiles(of: page, in: assets).lacking
        if lacking > 0, let hit = memory.value("\(key)#\(lacking)", create: { nil }) { return hit.image }
        let drawn = await Task.detached(priority: .utility) {
            await settled(page, in: assets, lacking: lacking) { reading -> UIImage in
                if reading, let data = try? Data(contentsOf: file), let image = UIImage(data: data) { return image.preparingForDisplay() ?? image }
                let ink: PKDrawing
                switch await package.readInk(page.id) {
                case .ink(let drawing, _): ink = drawing
                case .empty, .quarantined, .cancelled: ink = PKDrawing()
                }
                let image = render(page: page, ink: ink, assets: assets, night: night, even: even)
                if let png = image.pngData() { try? await package.writeThumbnail(png, pageID: page.id, key: name) }
                return image
            }
        }.value
        _ = memory.value(drawn.lacking > 0 ? "\(key)#\(drawn.lacking)" : key) { SharedUIImage(image: drawn.made) }
        return drawn.made
    }

    /// How many pictures and voice notes `page` names, and how many of them aren't in `assets`.
    static func itemFiles(of page: NotebookPage, in assets: URL) -> (named: Int, lacking: Int) {
        guard page.hasItems else { return (0, 0) }
        let files = page.items.flatMap(\.files)
        return (files.count, files.count { !FileManager.default.fileExists(atPath: assets.appending(path: $0).path(percentEncoded: false)) })
    }

    /// What `make` gives, made once more without the saved thumbnail if one of the page's pictures or voice notes came
    /// or went meanwhile, and how many the page is then without.
    nonisolated(nonsending) static func settled<Made>(_ page: NotebookPage, in assets: URL, lacking: Int,
                                                     make: (_ reading: Bool) async -> Made) async -> (made: Made, lacking: Int) {
        let made = await make(true), now = itemFiles(of: page, in: assets).lacking
        guard now != lacking else { return (made, lacking) }
        return (await make(false), now)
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
        _ = await thumbnail(package: package, page: page, even: even)
    }

    /// Draws the page a first-page cover shows when its thumbnail isn't on disk, or the cover would come out blank.
    static func ensureFirstPage(for request: CoverRequest, root: StorageRoot) async {
        guard request.spec.style == .firstPage, let file = request.firstPage,
              !FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { return }
        await ensureFirstPage(root: root, notebookID: request.notebookID)
    }
}
