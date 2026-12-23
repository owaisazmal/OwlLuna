import PencilKit
import XCTest
@testable import OwlLuna

/// Core Graphics can finish one thread's drawing in the see-through colour of another's, and a thumbnail saved like that
/// stays wrong. Half floats keep pages out of its way.
final class HalfFloatsTests: XCTestCase {
    /// Slides as a presentation exports them: a dozen shapes on each, every one in a see-through colour of its own.
    private func slides(_ count: Int, in assets: URL) throws -> [NotebookPage] {
        var box = CGRect(x: 0, y: 0, width: 720, height: 540)
        let ctx = try XCTUnwrap(CGContext(assets.appending(path: "slides.pdf") as CFURL, mediaBox: &box, nil))
        for slide in 0..<count {
            ctx.beginPDFPage(nil)
            for shape in 0..<12 {
                ctx.setFillColor(UIColor(hue: CGFloat(shape * 5 + slide) / 60, saturation: 0.8, brightness: 0.8, alpha: 0.5).cgColor)
                ctx.fillEllipse(in: CGRect(x: shape % 4 * 160 + 20, y: shape / 4 * 160 + 20, width: 190, height: 170))
            }
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return (0..<count).map { NotebookPage(background: .pdf(file: "slides.pdf", index: $0), paperColor: .white, size: box.size) }
    }

    func testPagesDrawnTogetherComeOutAsTheyDoAlone() async throws {
        let assets = temporaryRoot(self).url
        var pages = try slides(6, in: assets) + [PaperColor.white, .kraft, .sage, .blush, .charcoal].map { .template(.wideRuled, color: $0, size: .letter) }
        for index in pages.indices.suffix(2) {
            pages[index].items = Sticker.allCases.prefix(12).enumerated().map { place, sticker in
                PageItem(content: .sticker(sticker.rawValue), center: CGPoint(x: 120 + place % 3 * 180, y: 120 + place / 3 * 180), size: CGSize(width: 150, height: 150))
            }
        }
        let ways: [(name: String, draw: @Sendable (NotebookPage) -> Data?)] = [
            ("thumbnail", { PageThumbnailer.render(page: $0, ink: PKDrawing(), assets: assets, even: false).cgImage?.dataProvider?.data as Data? }),
            ("paper", { PagePaperView.image(of: $0, assets: assets, unit: 1.3, density: 2, pixels: CGRect(x: 0, y: 0, width: 512, height: 512))?.dataProvider?.data as Data? })
        ]
        let jobs = pages.enumerated().flatMap { page in ways.map { (name: "\($0.name) of page \(page.offset + 1)", page: page.element, draw: $0.draw) } }
        let alone = jobs.map { $0.draw($0.page) }
        var wrong: Set<String> = []
        for _ in 0..<20 {
            await withTaskGroup(of: String?.self) { group in
                for (job, expected) in zip(jobs, alone) { group.addTask { job.draw(job.page) == expected ? nil : job.name } }
                for await name in group { if let name { wrong.insert(name) } }
            }
        }
        XCTAssertFalse(alone.contains(nil))
        XCTAssertEqual(wrong.sorted(), [])
    }

    /// What is said of a PDF page with these resources. Any more objects are numbered from 4.
    private func isSeeThrough(_ resources: String, parent: String = "", _ objects: String...) throws -> Bool {
        let own = resources.isEmpty ? "" : "/Resources << \(resources) >>"
        let all = ["<< /Type /Catalog /Pages 2 0 R >>", "<< /Type /Pages /Kids [3 0 R] /Count 1 \(parent) >>",
                   "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 100 100] \(own) >>"] + objects
        var file = "%PDF-1.7\n", places: [Int] = []
        for (index, object) in all.enumerated() {
            places.append(file.utf8.count)
            file += "\(index + 1) 0 obj\n\(object)\nendobj\n"
        }
        let start = file.utf8.count
        file += "xref\n0 \(all.count + 1)\n0000000000 65535 f \n" + places.map { String(format: "%010d 00000 n \n", $0) }.joined()
        file += "trailer\n<< /Size \(all.count + 1) /Root 1 0 R >>\nstartxref\n\(start)\n%%EOF\n"
        let document = try XCTUnwrap(CGDataProvider(data: Data(file.utf8) as CFData).flatMap(CGPDFDocument.init))
        return try withExtendedLifetime(document) { try XCTUnwrap(document.page(at: 1)).isSeeThrough }
    }

    func testWhichPDFPagesAreSeeThrough() throws {
        func state(_ entries: String) -> String { "/ExtGState << /G << \(entries) >> >>" }
        func stream(_ entries: String) -> String { "<< \(entries) /Length 0 >>\nstream\n\nendstream" }
        let form = "/Type /XObject /Subtype /Form /BBox [0 0 9 9]"

        XCTAssertFalse(try isSeeThrough(""))
        XCTAssertFalse(try isSeeThrough(state("/ca 1 /CA 1.0 /BM /Normal /SMask /None")), "said to be solid")
        XCTAssertFalse(try isSeeThrough("/XObject << /X 4 0 R >>", stream("\(form) /Resources << /XObject << /X 4 0 R >> >>")), "a form in itself")

        for entries in ["/ca 0.5", "/CA 0.25", "/BM /Multiply", "/BM [/Overlay /Normal]"] {
            XCTAssertTrue(try isSeeThrough(state(entries)), entries)
        }
        XCTAssertTrue(try isSeeThrough("", parent: "/Resources << \(state("/ca 0.5")) >>"), "from the page tree")
        XCTAssertTrue(try isSeeThrough("/XObject << /X 4 0 R >>", stream("\(form) /Resources << /XObject << /Y 5 0 R >> >>"),
                                       stream("\(form) /Resources << \(state("/ca 0.5")) >>")), "a form in a form")
        XCTAssertTrue(try isSeeThrough("/Pattern << /P 4 0 R >>", stream("/PatternType 1 /PaintType 1 /TilingType 1 /BBox [0 0 9 9] /XStep 9 /YStep 9 "
                                       + "/Resources << \(state("/CA 0.5")) >>")), "a pattern")
    }

    func testPicturesAreInEightBitsUnlessColoursGoPastSRGB() throws {
        let assets = temporaryRoot(self).url
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.displayP3)), format = CGImageAlphaInfo.noneSkipLast.rawValue
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 60, height: 80, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: format))
        ctx.setFillColor(UIColor(displayP3Red: 1, green: 0, blue: 0, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: 60, height: 80))
        try XCTUnwrap(ctx.makeImage().flatMap { UIImage(cgImage: $0).pngData() }).write(to: assets.appending(path: "red.png"))
        let lined = NotebookPage.template(.wideRuled, color: .ivory, size: .letter)
        let photo = NotebookPage(background: .image(file: "red.png"), paperColor: .white, size: CGSize(width: 600, height: 800))

        func bits(_ page: NotebookPage) -> Int? { PageThumbnailer.render(page: page, ink: PKDrawing(), assets: assets).cgImage?.bitsPerComponent }
        XCTAssertEqual(bits(lined), 8)
        XCTAssertEqual(bits(photo), 16, "a photo's colours are kept")
        for page in [lined, photo] {
            let piece = PagePaperView.image(of: page, assets: assets, unit: 1, density: 1, pixels: CGRect(x: 0, y: 0, width: 512, height: 512))
            XCTAssertEqual(piece?.bitsPerComponent, 8, "the editor's paper is never held at twice the size")
        }
    }
}
