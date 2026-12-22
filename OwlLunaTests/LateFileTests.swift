import XCTest
import SwiftData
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
        var readings: [Bool] = []
        let steady = await PageThumbnailer.settled(page, in: assets, lacking: 1) { reading in
            readings.append(reading)
            return readings.count
        }
        XCTAssertEqual(steady.made, 1)
        XCTAssertEqual(steady.lacking, 1)
        XCTAssertEqual(readings, [true], "the saved thumbnail will do")

        readings = []
        let late = await PageThumbnailer.settled(page, in: assets, lacking: 1) { reading in
            readings.append(reading)
            if readings.count == 1 { try? held.write(to: picture) }
            return readings.count
        }
        XCTAssertEqual(late.made, 2, "what was made before the picture came isn't kept")
        XCTAssertEqual(late.lacking, 0)
        XCTAssertEqual(readings, [true, false], "nor is the saved thumbnail read again, which may be that one")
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
        let before = request()
        XCTAssertEqual(before.firstPage, package.thumbURL(page.id, key: page.thumbnailKey), "the page's thumbnail is where it was")

        try held.write(to: picture)
        await store.reloadFromDisk(after: SyncReport(pulled: [package.id]))
        XCTAssertNotEqual(request().key, before.key, "a cover drawn without the picture isn't the one shown now")
        XCTAssertEqual(request().firstPage, before.firstPage)

        // Saving the notebook here keeps what reading it found.
        let read = record.firstPageThumbKey
        store.index(try await package.readManifest().manifest)
        XCTAssertEqual(record.firstPageThumbKey, read)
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
        let directory = temporaryRoot(self).url
        // As after a sync, which takes a notebook's thumbnails away.
        XCTAssertFalse(FileManager.default.fileExists(atPath: package.thumbURL(page.id, key: page.thumbnailKey).path(percentEncoded: false)))
        let changed = await WidgetBridge.writeCover(of: record, root: store.root, to: directory)
        XCTAssertTrue(changed)
        let cover = try XCTUnwrap(UIImage(contentsOfFile: directory.appending(path: WidgetSnapshot.coverFile).path(percentEncoded: false)))
        // The page's middle is a little right of the cover's, past the spine.
        let middle = CGPoint(x: CGFloat(try XCTUnwrap(cover.cgImage).width) * 0.6, y: CGFloat(try XCTUnwrap(cover.cgImage).height) * 0.5)
        XCTAssertTrue(try showsThePicture(cover, at: middle), "the cover isn't a blank page")
    }
}
