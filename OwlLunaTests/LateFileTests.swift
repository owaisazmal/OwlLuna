import XCTest
import SwiftData
import CoreSpotlight
@testable import OwlLuna

/// A picture whose file reaches the device after its page was drawn: the page's thumbnail, a cover that shows the page
/// and the widget's cover are drawn again with it.
@MainActor
final class LateFileTests: XCTestCase {
    private let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
    private var container: ModelContainer?

    private func makeStore() throws -> LibraryStore {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        self.container = container
        return LibraryStore(root: temporaryRoot(self), context: container.mainContext)
    }

    /// A notebook whose cover shows its first page, which has a red picture in its middle.
    private func makeNotebook(on root: StorageRoot) async throws -> (package: NotebookPackage, page: NotebookPage, picture: URL) {
        let package = NotebookPackage(root: root, id: UUID())
        let red = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        }
        let file = try await package.writeAsset(XCTUnwrap(red.pngData()), ext: "png")
        var page = paper.newPage()
        page.items = [PageItem(content: .image(file: file), center: CGPoint(x: 306, y: 396), size: CGSize(width: 200, height: 200))]
        var cover = CoverSpec.defaultCloth(for: package.id)
        cover.style = .firstPage
        try await package.create(NotebookManifest(id: package.id, title: "Trip", cover: cover, defaults: paper, pages: [page]))
        return (package, page, package.assetsDirectory.appending(path: file))
    }

    private func thumbnail(_ package: NotebookPackage, _ page: NotebookPage) async throws -> UIImage {
        let image = await PageThumbnailer.thumbnail(package: package, page: page, night: false, even: false)
        return try XCTUnwrap(image)
    }

    /// Whether the middle of a picture of the page is the red of the page's picture.
    private func showsThePicture(_ image: UIImage, at point: CGPoint? = nil) throws -> Bool {
        let image = try XCTUnwrap(image.cgImage)
        let point = point ?? CGPoint(x: image.width / 2, y: image.height / 2)
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: -point.x.rounded(.down), y: point.y.rounded(.down) - CGFloat(image.height) + 1)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return bytes[0] > 200 && bytes[1] < 60 && bytes[2] < 60
    }

    /// The page's middle on a cover: a little right of the cover's, past the spine.
    private func pageMiddle(of cover: UIImage) throws -> CGPoint {
        let image = try XCTUnwrap(cover.cgImage)
        return CGPoint(x: CGFloat(image.width) * 0.6, y: CGFloat(image.height) * 0.5)
    }

    private func widgetCover(of record: NotebookRecord, in store: LibraryStore) async throws -> UIImage {
        let directory = temporaryRoot(self).url
        let changed = await WidgetBridge.writeCover(of: record, root: store.root, to: directory)
        XCTAssertTrue(changed)
        return try XCTUnwrap(UIImage(contentsOfFile: directory.appending(path: WidgetSnapshot.coverFile).path(percentEncoded: false)))
    }

    func testAThumbnailDrawnWithoutItsPictureIsDrawnAgainOnceThePictureIsThere() async throws {
        let (package, page, picture) = try await makeNotebook(on: temporaryRoot(self))
        let held = try Data(contentsOf: picture)
        // The notebook was taken before its picture had come.
        try FileManager.default.removeItem(at: picture)
        let without = try await thumbnail(package, page)
        XCTAssertFalse(try showsThePicture(without))

        // A sync brings the file, and takes away the thumbnails drawn so far.
        try held.write(to: picture)
        try FileManager.default.removeItem(at: package.thumbsDirectory)
        let with = try await thumbnail(package, page)
        XCTAssertTrue(try showsThePicture(with), "the page isn't shown as it was drawn before")
        let again = try await thumbnail(package, page)
        XCTAssertTrue(again === with, "and is drawn once")
    }

    func testAThumbnailIsMadeAgainWhenItsPictureComesWhileItIsMade() async throws {
        let (package, page, picture) = try await makeNotebook(on: temporaryRoot(self))
        let held = try Data(contentsOf: picture), assets = package.assetsDirectory
        try FileManager.default.removeItem(at: picture)
        XCTAssertEqual(PageThumbnailer.itemFiles(of: page, in: assets).lacking, 1)
        // What happens, in order, with the picture's file coming at `arrival`.
        func steps(arrival: String?) async -> (steps: [String], made: Int, lacking: Int) {
            try? FileManager.default.removeItem(at: picture)
            var steps: [String] = [], made = 0
            func note(_ step: String) {
                steps.append(step)
                if step == arrival { try? held.write(to: picture) }
            }
            let settled = await PageThumbnailer.settled(page, in: assets) { again in
                note(again ? "made again" : "made")
                made += 1
                return made
            } save: { _ in
                note("saved")
            } unsave: {
                note("taken back")
            }
            return (steps, settled.made, settled.lacking)
        }
        let steady = await steps(arrival: nil)
        XCTAssertEqual(steady.steps, ["made", "saved"])
        XCTAssertEqual(steady.lacking, 1)

        let whileMade = await steps(arrival: "made")
        XCTAssertEqual(whileMade.steps, ["made", "made again", "saved"], "what was made before the picture came is neither saved nor read back")
        XCTAssertEqual(whileMade.made, 2)
        XCTAssertEqual(whileMade.lacking, 0)

        let whileSaved = await steps(arrival: "saved")
        XCTAssertEqual(whileSaved.steps, ["made", "saved", "taken back", "made again", "saved"], "one saved as the picture came doesn't stay")
        XCTAssertEqual(whileSaved.made, 2)
        XCTAssertEqual(whileSaved.lacking, 0)
    }

    func testACoverThatShowsThePageIsDrawnAgainOnceThePictureIsThere() async throws {
        let store = try makeStore()
        let (package, page, picture) = try await makeNotebook(on: store.root)
        let held = try Data(contentsOf: picture)
        try FileManager.default.removeItem(at: picture)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let record = try XCTUnwrap(store.record(package.id))
        func request() -> CoverRequest {
            record.coverRequest(width: CoverWidth.shelf, scale: 2, colorScheme: .light, contrast: .standard, root: store.root, even: false)
        }
        // As a cover in the library, the widget's and Spotlight's are drawn.
        func cover(_ request: CoverRequest) async throws -> UIImage {
            await PageThumbnailer.ensureFirstPage(for: request, root: store.root)
            let image = await CoverCache.shared.image(for: request)
            return try XCTUnwrap(image)
        }
        let before = request()
        XCTAssertEqual(before.firstPage, package.thumbURL(page.id, key: page.thumbnailKey), "the page's thumbnail is where it was")
        let without = try await cover(before)
        XCTAssertFalse(try showsThePicture(without, at: pageMiddle(of: without)))

        // A sync brings the file, takes away what was drawn without it and has the library read the notebook again.
        try held.write(to: picture)
        try FileManager.default.removeItem(at: package.thumbsDirectory)
        await store.reloadFromDisk(after: SyncReport(pulled: [package.id]))
        XCTAssertNotEqual(request().key, before.key, "a cover drawn without the picture isn't the one shown now")
        XCTAssertEqual(request().firstPage, before.firstPage)
        let with = try await cover(request())
        XCTAssertTrue(try showsThePicture(with, at: pageMiddle(of: with)), "and the one drawn now has the picture")

        // Saving the notebook here keeps what reading it found.
        let read = record.firstPageThumbKey
        store.index(try await package.readManifest().manifest)
        XCTAssertEqual(record.firstPageThumbKey, read)
        XCTAssertGreaterThanOrEqual(LibraryIndex.schemaNumber, 9, "so the launch after the update reads every notebook again, for what 1.0.0 kept of a first page")
    }

    func testAFirstPageWithoutPicturesIsKeyedAsItWas() async throws {
        let store = try makeStore()
        let page = paper.newPage()
        let manifest = NotebookManifest(title: "Plain", defaults: paper, pages: [page])
        try await NotebookPackage(root: store.root, id: manifest.id).create(manifest)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        XCTAssertEqual(store.record(manifest.id)?.firstPageThumbKey, page.thumbnailKey)
        store.index(manifest)
        XCTAssertEqual(store.record(manifest.id)?.firstPageThumbKey, page.thumbnailKey)
    }

    func testTheWidgetsCoverShowsAFirstPageWhoseThumbnailIsNotThereYet() async throws {
        let store = try makeStore()
        let (package, page, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let record = try XCTUnwrap(store.record(package.id))
        // As after a sync, which takes a notebook's thumbnails away.
        XCTAssertFalse(FileManager.default.fileExists(atPath: package.thumbURL(page.id, key: page.thumbnailKey).path(percentEncoded: false)))
        let cover = try await widgetCover(of: record, in: store)
        XCTAssertTrue(try showsThePicture(cover, at: pageMiddle(of: cover)), "the cover isn't a blank page")
    }

    func testACoverShowsAPageDrawnBeforeASyncTookItsThumbnailAway() async throws {
        let store = try makeStore()
        let (package, page, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let record = try XCTUnwrap(store.record(package.id))
        // Still held in memory, and no longer on disk for the cover to read.
        _ = await PageThumbnailer.thumbnail(package: package, page: page)
        try FileManager.default.removeItem(at: package.thumbsDirectory)
        let cover = try await widgetCover(of: record, in: store)
        XCTAssertTrue(try showsThePicture(cover, at: pageMiddle(of: cover)), "the cover isn't a blank page")
    }

    func testTheWidgetsCoverIsWrittenAgainAfterItsPageCouldNotBeRead() async throws {
        let store = try makeStore()
        let (package, page, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let record = try XCTUnwrap(store.record(package.id))
        // What the index keeps of the first page is from before the page changed: the cover asks for a thumbnail nobody makes.
        record.firstPageThumbKey = "before"
        let blank = try await widgetCover(of: record, in: store)
        XCTAssertFalse(try showsThePicture(blank, at: pageMiddle(of: blank)))

        let asked = record.coverRequest(width: 176, scale: 2, colorScheme: .light, contrast: .standard, root: store.root).firstPage
        let drawn = try await thumbnail(package, page)
        try XCTUnwrap(drawn.pngData()).write(to: XCTUnwrap(asked))
        let cover = try await widgetCover(of: record, in: store)
        XCTAssertTrue(try showsThePicture(cover, at: pageMiddle(of: cover)), "the blank page wasn't taken for the notebook's cover")
    }

    func testACoverDrawnWithoutItsPageIsNotKept() async throws {
        let store = try makeStore()
        let (package, page, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let request = try XCTUnwrap(store.record(package.id)).coverRequest(width: CoverWidth.shelf, scale: 2, colorScheme: .light, contrast: .standard,
                                                                         root: store.root, even: false)
        // Nothing drew the page first.
        let drawn = await CoverCache.shared.image(for: request)
        let blank = try XCTUnwrap(drawn)
        XCTAssertFalse(try showsThePicture(blank, at: pageMiddle(of: blank)))
        XCTAssertNil(CoverCache.shared.cached(request.key), "a blank page isn't kept as the notebook's cover")

        _ = try await thumbnail(package, page)
        let next = await CoverCache.shared.image(for: request)
        let cover = try XCTUnwrap(next)
        XCTAssertTrue(try showsThePicture(cover, at: pageMiddle(of: cover)), "nor saved, so the page is read the next time")
        XCTAssertNotNil(CoverCache.shared.cached(request.key))
        XCTAssertGreaterThanOrEqual(CoverRenderer.version, 6, "so a cover an earlier build kept blank is drawn again")
    }

    func testACoversPageIsDrawnWithEvenColourAsTheCoverAsksForIt() async throws {
        let store = try makeStore()
        let (package, _, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        // The setting changed between the cover being asked for and its page being drawn.
        let request = try XCTUnwrap(store.record(package.id)).coverRequest(width: 176, scale: 2, colorScheme: .light, contrast: .standard,
                                                                         root: store.root, even: !EvenHighlights.isOn)
        let file = try XCTUnwrap(request.firstPage).path(percentEncoded: false)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file))
        await PageThumbnailer.ensureFirstPage(for: request, root: store.root)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file), "the thumbnail the cover reads is the one that is made")
    }

    func testAThumbnailReadWhileASyncBroughtItsPictureIsNotKept() async throws {
        let store = try makeStore()
        let (package, page, picture) = try await makeNotebook(on: store.root)
        let held = try Data(contentsOf: picture)
        try FileManager.default.removeItem(at: picture)
        _ = try await thumbnail(package, page)
        // The file is in and what was drawn without it isn't taken away yet: the thumbnail read now is the old one.
        try held.write(to: picture)
        _ = try await thumbnail(package, page)
        try FileManager.default.removeItem(at: package.thumbsDirectory)
        await store.reloadFromDisk(after: SyncReport(pulled: [package.id]))
        let with = try await thumbnail(package, page)
        XCTAssertTrue(try showsThePicture(with), "once the library has read the notebook again, the page is drawn with its picture")
    }

    func testSpotlightIsGivenNoPictureRatherThanABlankPage() async throws {
        let store = try makeStore()
        let (package, _, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let record = try XCTUnwrap(store.record(package.id))
        let whole = await SpotlightIndexer.picture(of: record, root: store.root)
        XCTAssertNotNil(whole, "a cover whose page was read is handed over")
        // What the index keeps of the first page is from before the page changed: the cover asks for a thumbnail nobody makes.
        record.firstPageThumbKey = "before"
        let blank = await SpotlightIndexer.picture(of: record, root: store.root)
        XCTAssertNil(blank, "and a blank page isn't")
    }

    func testASpotlightUpdateCancelledForALaterOneLeavesItsNotebooksToIt() async throws {
        let store = try makeStore()
        let (package, _, _) = try await makeNotebook(on: store.root)
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let records = store.notebooks(), root = store.root
        let entries = SpotlightIndexer.entries(records)
        // A cover asked for by a cancelled update can come back empty.
        let cancelled = await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            let made = await SpotlightIndexer.items(for: entries, texts: [:], known: [:], records: records, root: root)
            return (items: made.items.count, signatures: made.signatures.count, left: made.left)
        }.value
        XCTAssertEqual(cancelled.items, 0, "a notebook isn't handed over without its picture")
        XCTAssertEqual(cancelled.signatures, 0, "nor remembered as handed over")
        XCTAssertEqual(cancelled.left, [package.id], "and is left to the update that follows")

        let made = await SpotlightIndexer.items(for: entries, texts: [:], known: [:], records: records, root: root)
        XCTAssertNotNil(made.items.first?.attributeSet.thumbnailData)
        XCTAssertEqual(Array(made.signatures.keys), [package.id.uuidString])
        XCTAssertTrue(made.left.isEmpty)
    }

    func testSpotlightIsGivenACoverThatShowsThePageOnceMore() async throws {
        let store = try makeStore()
        var cover = CoverSpec.defaultCloth(for: UUID())
        let cloth = NotebookManifest(title: "Cloth", cover: cover, defaults: paper, pages: [paper.newPage()])
        cover.style = .firstPage
        let scan = NotebookManifest(title: "Scan", cover: cover, defaults: paper, pages: [paper.newPage()])
        for manifest in [cloth, scan] { try await NotebookPackage(root: store.root, id: manifest.id).create(manifest) }
        await LibraryIndex.refresh(root: store.root, context: store.context)
        let entries = SpotlightIndexer.entries(store.notebooks())
        // What 1.0.0 told Spotlight of a cover.
        func was(_ id: UUID) throws -> String {
            let record = try XCTUnwrap(store.record(id))
            return "\(record.coverStyleRaw)-\(record.clothRaw)-\(record.inksRaw)-\(record.coverSeed)-\(record.firstPageThumbKey ?? "")"
        }
        XCTAssertNotEqual(entries.first { $0.id == scan.id }?.coverKey, try was(scan.id), "1.0.0 could hand Spotlight a blank page for this cover")
        XCTAssertEqual(entries.first { $0.id == cloth.id }?.coverKey, try was(cloth.id), "a cover of cloth isn't handed over again")
    }
}
