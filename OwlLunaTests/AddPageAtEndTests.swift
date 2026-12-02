import XCTest
@testable import OwlLuna

@MainActor
final class AddPageAtEndTests: XCTestCase {
    private func makeDocument(_ pages: (NotebookPage) -> [NotebookPage] = { _ in [] }, _ ruled: [NotebookPage] = []) async throws -> NotebookDocument {
        let root = temporaryRoot(self), id = UUID()
        let package = NotebookPackage(root: root, id: id)
        let sheet = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: PageSize.a5.points)).pdfData { $0.beginPage() }
        let file = try await package.writeAsset(sheet, ext: "pdf")
        let pdf = NotebookPage(background: .pdf(file: file, index: 0), paperColor: .white, size: PageSize.a5.points)
        let manifest = NotebookManifest(id: id, title: "End", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter),
                                        pages: ruled + pages(pdf))
        try await package.create(manifest)
        let document = try await NotebookDocument.open(id, root: root)
        document.saveDelay = .milliseconds(20)
        document.undoManager.groupsByEvent = false
        return document
    }

    private func step(_ document: NotebookDocument, _ action: () -> Void) {
        document.undoManager.beginUndoGrouping()
        action()
        document.undoManager.endUndoGrouping()
    }

    func testAddsAPageLikeTheLastOneAndMakesItCurrent() async throws {
        let document = try await makeDocument({ _ in [] }, [.template(.narrowRuled, color: .white, size: .letter),
                                                            .template(.grid, color: .kraft, size: .a5)])
        let session = EditorSession(document: document)
        step(document) { session.addPageAtEnd() }
        XCTAssertEqual(document.pages.count, 3)
        XCTAssertEqual(document.pages[2].template, .grid)
        XCTAssertEqual(document.pages[2].paperColor, .kraft)
        XCTAssertEqual(document.pages[2].size, PageSize.a5.points)
        XCTAssertNotEqual(document.pages[2].id, document.pages[1].id)
        XCTAssertEqual(session.currentPage, 2)
        XCTAssertEqual(document.undoManager.undoActionName, "Add Page")

        document.undoManager.undo()
        XCTAssertEqual(document.pages.count, 2, "one Undo takes the page away")
    }

    func testCopiesTheLastPageWithPaperPastPDFPagesAndBoards() async throws {
        let ruled = NotebookPage.template(.dotted, color: .sage, size: .a4)
        let board = NotebookPage.board(template: .grid, color: .chalkboard)
        let document = try await makeDocument({ [$0, board] }, [ruled])
        let session = EditorSession(document: document)
        step(document) { session.addPageAtEnd() }
        let added = try XCTUnwrap(document.pages.last)
        XCTAssertEqual(document.pages.count, 4)
        XCTAssertFalse(added.isBoard)
        XCTAssertEqual(added.template, .dotted)
        XCTAssertEqual(added.paperColor, .sage)
        XCTAssertEqual(added.size, PageSize.a4.points)
    }

    func testFallsBackToTheNotebooksPaperWhenNoPageHasAny() async throws {
        let document = try await makeDocument { [$0] }
        let session = EditorSession(document: document)
        step(document) { session.addPageAtEnd() }
        XCTAssertEqual(document.pages.count, 2)
        XCTAssertEqual(document.pages[1].template, .narrowRuled)
        XCTAssertEqual(document.pages[1].size, PageSize.letter.points)
    }
}
